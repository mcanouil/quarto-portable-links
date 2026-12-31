--- Portable Links - Filter
--- @module "portable-links"
--- @license MIT License
--- @copyright 2026 Mickaël Canouil
--- @author Mickaël Canouil
--- @brief Rewrite relative cross-page links to absolute site-url links.
--- @description In non-HTML output formats, relative links to other pages
--- in a Quarto website or book project are broken because the target pages
--- do not exist alongside the rendered output. This filter rewrites those
--- links to absolute URLs built from the project's site-url, so readers can
--- follow them to the live HTML site. HTML slide formats (revealjs, slidy,
--- s5, dzslides, slideous) are self-contained decks where cross-page links
--- do not resolve either, so they are rewritten too. Plain HTML and format
--- extensions built on the html base format are left untouched because their
--- relative cross-page links already resolve. In an EPUB book, a link to a
--- chapter of the book stays inside the EPUB.

--- Extension name constant
local EXTENSION_NAME = 'portable-links'

local log = require(quarto.utils.resolve_path('_vendor/quarto-lua-modules/logging.lua'):gsub('%.lua$', ''))
local engine = require(quarto.utils.resolve_path('_vendor/quarto-lua-modules/engine.lua'):gsub('%.lua$', ''))
local slide_formats = require(quarto.utils.resolve_path('_modules/slide-formats.lua'):gsub('%.lua$', ''))
local schema = require(quarto.utils.resolve_path('_vendor/quarto-wizard/schema.lua'):gsub('%.lua$', ''))
local check = require(quarto.utils.resolve_path('_vendor/quarto-lua-modules/schema-check.lua'):gsub('%.lua$', ''))

--- The schema check, built once for the document. It reads `_schema.yml` on
--- the way in and checks the document configuration once.
--- Quarto gives each document its own Lua state, so nothing built here
--- carries into the next document of a project render.
---
--- The validator is injected rather than required by the check module, so the
--- two vendored sources stay independent of where the other was placed.
---
--- The extension contributes a filter and no shortcode, so `check.guard` reads
--- the options from the `Meta` handler, which is the first place the document
--- configuration is available, and skips every handler when `enabled` is false.
---
--- A schema that cannot be read is reported by the module as an error and the
--- render carries on: a configuration file must not stop a document.
local checker = check.new(schema, EXTENSION_NAME)

-- ============================================================================
-- MODULE-LEVEL VARIABLES
-- ============================================================================

--- @type string|nil The resolved site URL from project metadata
local site_url = nil

--- @type string|nil The folder of the current book chapter, from the project root
local chapter_folder = nil

--- @type string|nil The folder of the document, from the project root
local document_folder = nil

--- @type table<string, string> For an EPUB book, the first heading id of each chapter page
local chapters = {}

--- @type table<string, string|false> For an EPUB book, the chapter page of each id, false when two hold it
local id_page = {}

--- @type boolean Whether a target that leaves the project was already reported
local warned_outside = false

-- ============================================================================
-- HELPER FUNCTIONS (PRIVATE)
-- ============================================================================

--- Check whether the current output is an HTML-based slide format.
--- These decks are single self-contained outputs, so relative cross-page
--- links do not resolve and must be rewritten like other non-HTML formats.
--- @return boolean True for any built-in slide format
local function is_html_slides()
  for name in pairs(slide_formats.formats) do
    if quarto.doc.is_format(name) then return true end
  end
  return false
end

--- Read site-url from document metadata as a fallback.
--- Tries website.site-url, then book.site-url.
--- @param meta table The document metadata table
--- @return string|nil The site-url value, or nil if not found
local function get_site_url_from_meta(meta)
  local website = meta['website']
  if website and website['site-url'] then
    return pandoc.utils.stringify(website['site-url'])
  end

  local book = meta['book']
  if book and book['site-url'] then
    return pandoc.utils.stringify(book['site-url'])
  end

  return nil
end

--- Check whether a link target is a relative cross-page link.
--- Returns true for targets that point to .html or .qmd files
--- without an absolute URI scheme.
--- The `.qmd`/`.html` match is anchored to end-of-path (just before an
--- optional `#fragment` or `?query`, or at end-of-string) so a target such
--- as `foo.qmd.backup` is not mistaken for a `.qmd` cross-page link.
--- @param target string The link target URL
--- @return boolean True if the target is a relative page link
local function is_relative_page_link(target)
  if not target or target == '' then return false end
  if target:match('^#') then return false end
  if target:match('^%a[%a%d+%-%.]*:') then return false end
  if target:match('^//') then return false end
  -- A path segment ending in `.qmd` or `.html`, optionally followed by `#`
  -- or `?`, and otherwise at end-of-string. The trailing alternation guards
  -- against suffixes such as `.qmd.backup` matching mid-path.
  if target:match('%.html$') or target:match('%.html[#?]') then return true end
  if target:match('%.qmd$') or target:match('%.qmd[#?]') then return true end
  return false
end

--- Get the folder of the document, from the project root.
--- Outside a project, or when Quarto gives no input file, this is the root.
--- @return string folder The folder, or `.` for the root
local function find_document_folder()
  local root = quarto.project and quarto.project.directory
  if not root then return '.' end
  local dir, reason = engine.document_dir()
  if not dir then
    if reason then
      log.log_warning(
        EXTENSION_NAME,
        "Could not find the folder of the page (" .. reason ..
          "); links in a page in a subfolder can point at the wrong address."
      )
    end
    return '.'
  end
  return pandoc.path.make_relative(dir, root)
end

--- Get the folder of the page, from the project root.
--- A book is one merged document, so the folder of the chapter comes first.
--- `engine.document_dir` can list directories, so its result is kept.
--- @return string folder The folder, or `.` for the root
local function page_folder()
  if chapter_folder then return chapter_folder end
  document_folder = document_folder or find_document_folder()
  return document_folder
end

--- Percent-encode a folder path for a URL (RFC 3986, section 3.3).
--- Every byte that a path segment cannot hold is encoded.
--- @param folder string The folder, with `/` between its segments
--- @return string
local function encode_folder(folder)
  return (folder:gsub("[^A-Za-z0-9%-._~!$&'()*+,;=:@/]", function(c)
    return string.format('%%%02X', c:byte())
  end))
end

--- Resolve a path against a folder, segment by segment.
--- A path that starts with `/` is read from the project root, as Quarto does.
--- The folder is encoded for a URL. The path is kept as the author wrote it,
--- because it can already hold percent-encoded characters.
--- @param path string The path part of a link target
--- @param folder string The folder of the page, from the project root
--- @return string|nil resolved The path from the root, or nil when it leaves the root
local function resolve_path(path, folder)
  if path:sub(1, 1) ~= '/' then
    path = encode_folder((folder:gsub('\\', '/'))) .. '/' .. path
  end
  local segments = {}
  for segment in path:gmatch('[^/]+') do
    if segment == '..' then
      if not table.remove(segments) then return nil end
    elseif segment ~= '.' then
      table.insert(segments, segment)
    end
  end
  return table.concat(segments, '/')
end

--- Get the target that stays inside an EPUB book.
--- @param page string The path of the linked page, from the project root
--- @param suffix string The `?query` and `#fragment` of the link
--- @return string|nil target `#id`, or nil when no id is certain to lead there
local function chapter_target(page, suffix)
  local decoded = page:gsub('%%(%x%x)', function(hex) return string.char(tonumber(hex, 16)) end)
  local first = chapters[decoded]
  local id = first and (suffix:match('#(.+)$') or first)
  return id and id_page[id] == decoded and '#' .. id or nil
end

--- Rewrite a relative page link target to an absolute URL.
--- Resolves the path from the folder of the page, normalises a .qmd
--- extension to .html, and prepends the site-url.
--- @param target string The original relative link target
--- @param base_url string The site-url to prepend
--- @return string|nil url The new target, or nil when the target leaves the project
local function rewrite_target(target, base_url)
  local path, suffix = target:match('^([^#?]*)(.*)$')
  local resolved = resolve_path(path:gsub('%.qmd$', '.html'), page_folder())
  if not resolved then return nil end
  local internal = chapter_target(resolved, suffix)
  if internal then return internal end
  local separator = base_url:match('/$') and '' or '/'
  return base_url .. separator .. resolved .. suffix
end

--- Rewrite relative cross-page links to absolute URLs.
--- @param el pandoc.Link The link element
--- @return pandoc.Link|nil The rewritten link, or nil to leave unchanged
local function rewrite_link(el)
  if not site_url then return nil end
  if not is_relative_page_link(el.target) then return nil end

  local url = rewrite_target(el.target, site_url)
  if not url then
    if not warned_outside then
      warned_outside = true
      log.log_warning(
        EXTENSION_NAME,
        "'" .. el.target .. "' leaves the project, so it is not a page of this site; " ..
          "links like this are left as written."
      )
    end
    return nil
  end

  el.target = url
  return el
end

--- Record the folder of the book chapter that the walk has reached.
--- A marker for an included file carries no folder, so it changes nothing.
--- @return nil
local function track_chapter()
  local state = quarto.doc.file_metadata()
  if state and state.file and state.file.resourceDir then
    chapter_folder = state.file.resourceDir
  end
  return nil
end

--- Whether Quarto gives the folder of each chapter of a book.
--- Quarto 1.11.9 does; some Quarto 2 builds do not.
local has_chapter_folders = quarto.utils ~= nil
  and quarto.utils.file_metadata_filter ~= nil
  and quarto.utils.combineFilters ~= nil
  and quarto.doc.file_metadata ~= nil

--- Record the chapters of an EPUB book and the chapter that holds each id.
--- Pandoc finds the chapter file only for the id of a heading, a div or a span.
--- Quarto merges the chapters and gives each heading its id before this runs.
--- @param doc pandoc.Pandoc
--- @return nil
local function index_chapters(doc)
  if not (site_url and has_chapter_folders and quarto.doc.is_format('epub')) then return nil end
  local page = nil
  local function count(el)
    local id = el.identifier
    if id ~= '' then id_page[id] = id_page[id] == nil and page or false end
  end
  doc:walk(quarto.utils.combineFilters({
    quarto.utils.file_metadata_filter(),
    {
      -- A span must be read after the block marker of its chapter.
      traverse = 'topdown',
      RawBlock = function()
        local file = quarto.doc.file_metadata().file
        if file and file.bookItemType then
          page = file.bookItemFile and file.bookItemFile:gsub('%.%w+$', '.html')
          if page then chapters[page] = chapters[page] or '' end
        end
      end,
      Header = function(el)
        count(el)
        if page and el.level == 1 and #el.content > 0 and chapters[page] == '' then
          chapters[page] = el.identifier
        end
      end,
      Div = count,
      Span = count
    }
  }))
  return nil
end

--- Build the pass that rewrites links.
--- In a book it also reads the chapter markers, in the same walk as the links.
--- @return table filter
local function link_filter()
  if not has_chapter_folders then return { Link = rewrite_link } end
  return quarto.utils.combineFilters({
    quarto.utils.file_metadata_filter(),
    { RawInline = track_chapter, Link = rewrite_link }
  })
end

-- ============================================================================
-- FILTER EXPORT
-- ============================================================================

return check.guard(checker, {
  {
    --- Resolve site-url from project metadata.
    --- Skips entirely for plain HTML and html-based format extensions, where
    --- cross-page links already work.
    --- EPUB and HTML slide formats are processed like other non-HTML formats.
    --- @param meta table The document metadata table
    --- @return nil
    Meta = function(meta)
      -- Reset per-document state so a previous render in the same process
      -- does not leak its site-url into this one.
      site_url = nil
      chapter_folder = nil
      document_folder = nil
      warned_outside = false
      chapters, id_page = {}, {}

      if quarto.doc.is_format('html') and not (is_html_slides() or quarto.doc.is_format('epub')) then return nil end

      -- engine reads site-url on Quarto 1 (QUARTO_EXECUTE_INFO) and Quarto 2
      -- (document metadata) alike.
      local project_url, reason = engine.project_site_url(meta)
      local parse_error = (reason == 'file is unreadable' or reason == 'invalid JSON') and reason or nil
      if parse_error then
        log.log_warning(
          EXTENSION_NAME,
          "Could not parse QUARTO_EXECUTE_INFO (" .. parse_error ..
            "); falling back to document metadata for site-url."
        )
      end
      site_url = project_url or get_site_url_from_meta(meta)

      if not site_url then
        log.log_warning(
          EXTENSION_NAME,
          "site-url not found in project metadata; links left unchanged. " ..
            "Set 'site-url' under 'website' or 'book' in '_quarto.yml'. " ..
            "For a single file, set 'website: site-url:' in the front matter."
        )
      elseif not has_chapter_folders and engine.project_kind(meta) == 'book' then
        log.log_warning(
          EXTENSION_NAME,
          "This version of Quarto does not give the folder of a book chapter; " ..
            "links in a chapter in a subfolder can point at the wrong address."
        )
      end

      return nil
    end
  },
  { Pandoc = index_chapters },
  link_filter()
})
