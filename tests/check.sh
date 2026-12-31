#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

fail() {
	echo "FAIL: $1" >&2
	exit 1
}

for dir in . book; do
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
grep -qF "($site/my%20notes/other.html)" "my notes/page.md" || fail "folder with a space not encoded"
[ "$(grep -c 'leaves the project' "$log")" -eq 1 ] || fail "expected one warning for the links that leave the project"

# A book merges its chapters into one document, so each link must still
# resolve from the folder of its own chapter.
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

echo "OK"
