# Changelog

## Unreleased

- fix: A wrong option no longer makes Quarto 2 end with an error. Both versions of Quarto now show a warning and write the page. (#44)
- fix: Resolve a link from the folder of its page or book chapter, so a link from a subfolder points at the right address. A link that goes above the project root is now left as written, with a warning. (#42)
- fix: Correct the warning for a missing `site-url`, which now names `website: site-url:` in the front matter as the way for a single file. (#42)
- fix: Rewrite links to other pages in EPUB to the website, where they did not work before. In an EPUB book, a link to a chapter of the book stays inside the EPUB. (#43)

## 0.4.0 (2026-12-02)

- feat: Add the guard for the `enabled` switch, so a page with `enabled: false` is left untouched.

## 0.3.3 (2026-11-28)

- build: Update the vendored Lua modules to 2.14.0 and the schema module to 2.4.0.

## 0.3.2 (2026-11-17)

### Refactoring

- build: Update the vendored Lua modules to 2.7.0 and read the project metadata through their shared helper. Nothing changes for users. (#28)
- build: Update the vendored schema validator to `schema-v2.3.0`, which adds checks for cell options. Nothing changes for users. (#29)

### Build

- build: Require Quarto 1.11.9 or later.

## 0.3.1 (2026-09-23)

### Bug Fixes

- fix: Read the `enabled` option through the schema, so a value that is not a boolean is reported rather than ignored. Comparing the document text meant `enabled: no` left the filter rewriting links and said nothing; it is now named as a type error. (#25)
- fix: Gate the options check on the acting format union so plain HTML and epub stay silent. (#25)
- fix: Report a key nested inside an option as a warning rather than an error, so one nested typo does not invalidate the whole configuration. This matches how the extension already reports an unknown key at the top of its own block. (#25)

### Documentation

- docs: Serve the extension's social card as the Open Graph image, so a shared link shows the card rather than the first image on the page. (#21)

### Refactoring

- build: Update the vendored Lua modules to 2.3.0, which includes the `schema-check` fix for an extension whose entry points are in a subdirectory. A module no longer carries a version line in its header, so its checksum changes only when its code changes. (#22)
- build: Fetch the schema validator from a Quarto Wizard release asset rather than a raw path inside its repository, which a refactor could move without notice. The vendored file is unchanged. (#24)
- build: Update the vendored Lua modules to 2.5.0, which adds the accessor that reads what the schema resolves an option to. The schema validator moves to its own release train and is pinned at `schema-v2.2.0`, which accepts only `true` and `false` as a boolean. (#25)

## 0.3.0 (2026-09-07)

### New Features

- feat: Check the document configuration against the extension schema and report what it does not accept. (#17)

## 0.2.1 (2026-08-01)

### Documentation

- docs: Add a documentation website under `docs/`, built on the `atelier` project type and published to <https://m.canouil.dev/quarto-portable-links/>, including a Typst rendering of the site whose links the filter rewrites back to it.
- docs: Trim `README.md` to a landing page pointing at the website, and `example.qmd` to a short starting point to copy.
- docs: Add the Pages workflow, which renders `docs/` on pull requests and deploys it from the release tag.
- docs: Add the Quarto Extensions Updates workflow, scanning `docs` for the website's own dependencies.

### Bug Fixes

- fix: Anchor the `index.qmd` rule in `.gitignore` to the repository root. Unanchored, it also matched `docs/index.qmd`, the documentation website's home page.

## 0.2.0 (2026-05-31)

### Bug Fixes

- fix: Warn when `QUARTO_EXECUTE_INFO` exists but cannot be parsed (unreadable file or invalid JSON), before falling back to document metadata; previously the fallback was silent and misconfiguration was hard to diagnose.
- fix: Anchor the `.qmd`/`.html` match to end-of-path (`.ext` at end-of-string, or before `#`/`?`) so targets such as `methods.qmd.backup` are no longer treated as cross-page links.

### Documentation

- docs: Clarify that `site-url` belongs in `_quarto.yml` or `_quarto.yaml` (project config) and never in document front matter; the missing-`site-url` warning now restates this.
- docs: Add nested-path, root-relative, current-directory, query-string, and non-match cases to the example, and extend the before/after table accordingly.

### Refactoring

- refactor: Extract the HTML slide-format set into the shared `_modules/slide-formats.lua` module so prism and portable-links agree on what counts as a slide format; the canonical source lives in `mcanouil-skills/skills/creating-quarto-extension/assets/modules` and is copied into each extension on release.
- refactor: Reset `site_url` at the start of `Meta` so batch renders cannot leak state across documents.

## 0.1.2 (2026-05-24)

### Bug Fixes

- fix: Strip a leading `/` from root-relative targets so rewritten URLs do not contain a double slash.

## 0.1.0 (2026-05-22)

### New Features

- feat: Rewrite relative `.qmd`/`.html` cross-page links to absolute `site-url` links in non-HTML formats.
- feat: Treat HTML slide formats (`revealjs`, `slidy`, `s5`, `dzslides`, `slideous`) as non-HTML so their cross-page links are rewritten.
