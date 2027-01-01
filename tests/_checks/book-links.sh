#!/usr/bin/env bash
# The links of a Word document are not in word/document.xml, so read them with Pandoc.
set -euo pipefail

links="$(quarto pandoc "${EXTENSION_TEST_OUTPUT:?}" --to gfm --wrap=none)"
site="https://example.com/book"
bad=0
for link in \
	"[from the preface]($site/part/chapter.html)" \
	"[a sibling]($site/part/sibling.html)" \
	"[the parent]($site/index.html)" \
	"[in the include]($site/part/included.html)" \
	"[in a callout]($site/part/callout.html)" \
	"[in a table]($site/part/table.html)" \
	"[from the root again]($site/final.html)"; do
	grep -qF -- "$link" <<<"$links" || {
		echo "not ok - the book lacks $link"
		bad=1
	}
done
exit "$bad"
