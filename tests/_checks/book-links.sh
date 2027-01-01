#!/usr/bin/env bash
# The links of a Word document are not in word/document.xml, so read them with Pandoc.
set -euo pipefail
# shellcheck source=tests/_extensions/mcanouil/extension-test/checks/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/../_extensions/mcanouil/extension-test/checks/lib.sh"

links="$(quarto pandoc "${output}" --to gfm --wrap=none)"
site="https://example.com/book"
for link in \
	"[from the preface]($site/part/chapter.html)" \
	"[a sibling]($site/part/sibling.html)" \
	"[the parent]($site/index.html)" \
	"[in the include]($site/part/included.html)" \
	"[in a callout]($site/part/callout.html)" \
	"[in a table]($site/part/table.html)" \
	"[from the root again]($site/final.html)"; do
	expect "book link ${link%%]*}]" "$link" grep -qF -- "$link" <<<"$links"
done
tap_done
