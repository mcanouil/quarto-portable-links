#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

fail() {
	echo "FAIL: $1" >&2
	exit 1
}

for dir in . book epub; do
	rm -rf "$dir/_extensions"
	mkdir "$dir/_extensions"
	cp -R ../_extensions/portable-links "$dir/_extensions/portable-links"
done

log="$(mktemp)"
trap 'rm -f "$log"' EXIT
quarto render >"$log" 2>&1 || {
	cat "$log" >&2
	fail "render"
}

grep -q '(https://example.com/site/methods.html)' enabled.md || fail "enabled page not rewritten"
for f in disabled disabled-string; do
	grep -q '(methods.qmd)' "$f.md" || fail "$f page was rewritten"
done

site="https://example.com/site"
for link in \
	"[sibling]($site/guide/other.html)" \
	"[parent]($site/enabled.html)" \
	"[from the root]($site/guide/other.html)" \
	"[deeper]($site/guide/deep/d.html#sec)" \
	"[outside](../../x.qmd)" \
	"[outside again](../../y.qmd)"; do
	grep -qF -- "$link" guide/page.md || fail "guide/page.md lacks $link"
done
grep -qF "($site/guide/page.html?view=a/../b)" guide/other.md || fail "a query was resolved as a path"
for link in "($site/my%20%C3%A9tude/other.html)" "($site/my%20%C3%A9tude/other%20page.html)"; do
	grep -qF -- "$link" "my étude/page.md" || fail "my étude/page.md lacks $link"
done
[ "$(grep -c 'leaves the project' "$log")" -eq 1 ] || fail "expected one warning for the links that leave the project"

(cd book && quarto render --to docx >"$log" 2>&1) || {
	cat "$log" >&2
	fail "book render"
}
links="$(quarto pandoc book/_book/Book.docx --to gfm --wrap=none)"
site="https://example.com/book"
for link in \
	"[from the preface]($site/part/chapter.html)" \
	"[a sibling]($site/part/sibling.html)" \
	"[the parent]($site/index.html)" \
	"[in the include]($site/part/included.html)" \
	"[in a callout]($site/part/callout.html)" \
	"[in a table]($site/part/table.html)" \
	"[from the root again]($site/final.html)"; do
	grep -qF -- "$link" <<<"$links" || fail "book lacks $link"
done

# The links of every page in an EPUB, one anchor for each line.
epub_links() {
	unzip -p "$1" 'EPUB/text/*.xhtml' | grep -oE '<a href="[^"]*"[^>]*>[^<]*</a>'
}

has_link() {
	grep -qE "<a href=\"$1\"[^>]*>$2</a>" <<<"$links" || fail "EPUB link '$2' is not $1"
}

links="$(epub_links guide/epub.epub)"
site="https://example.com/site/guide"
has_link "$site/deep/d.html" "subfolder"
has_link "$site/other.html#sec" "with an anchor"
has_link "$site/other.html\?q=term" "with a query"
has_link "https://quarto.org/docs/x.html" "elsewhere"

(cd epub && quarto render --to epub >"$log" 2>&1) || {
	cat "$log" >&2
	fail "EPUB book render"
}
book=epub/_book/Book.epub
links="$(epub_links "$book")"
site="https://example.com/epub"
chapter='ch[0-9]+\.xhtml'
has_link "$chapter#chapter" "later"
has_link "$chapter#chapter" "from the root"
has_link "$chapter#chapter" "as html"
has_link "$chapter#inside" "anchor"
has_link "$chapter#my-own-id" "custom id"
has_link "$chapter#spot" "span"
# Pandoc does not find the chapter file for these ids, so they must not stay
# as a bare `#id`.
has_link "$site/part/chapter.html#lst-code" "listing"
has_link "$site/part/chapter.html#tbl-numbers" "table"
has_link "$site/part/chapter.html#fig-dot" "figure"
has_link "$chapter#preface" "earlier"
has_link "$site/part/chapter.html#nowhere" "no such anchor"
has_link "$site/untitled.html" "no title"
has_link "$site/second-twin.html" "twin"
has_link "$site/part/other.html" "outside"
has_link "$site/part/other.html#inside" "outside anchor"
has_link "https://quarto.org/docs/x.html" "external"

# Each internal link must point at an id that the EPUB holds.
internal="$(grep -oE 'ch[0-9]+\.xhtml#[^"]+' <<<"$links")"
while IFS='#' read -r file id; do
	unzip -p "$book" "EPUB/text/$file" | grep -qF "id=\"$id\"" || fail "$file holds no id $id"
done <<<"$internal"

echo "OK"
