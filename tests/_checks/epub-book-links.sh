#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=tests/_checks/epub.sh
source "$(dirname "${BASH_SOURCE[0]}")/epub.sh"

site="https://example\.com/epub"
chapter='ch[0-9]+\.xhtml'
has_link "$chapter#chapter" "later"
has_link "$chapter#chapter" "from the root"
has_link "$chapter#chapter" "as html"
has_link "$chapter#inside" "anchor"
has_link "$chapter#my-own-id" "custom id"
has_link "$site/part/chapter\.html#my-own-id" "anchor of another chapter"
has_link "$chapter#spot" "span"
# Pandoc does not find the chapter file for these ids, so they must not stay
# as a bare `#id`.
has_link "$site/part/chapter\.html#lst-code" "listing"
has_link "$site/part/chapter\.html#tbl-numbers" "table"
has_link "$site/part/chapter\.html#fig-dot" "figure"
has_link "$chapter#preface" "earlier"
has_link "$site/part/chapter\.html#nowhere" "no such anchor"
has_link "$site/untitled\.html" "no title"
has_link "$chapter#bare-spot" "span without title"
has_link "$site/second-twin\.html" "twin"
has_link "$site/part/other\.html" "outside"
has_link "$site/part/other\.html#inside" "outside anchor"
has_link "https://quarto\.org/docs/x\.html" "external"

# Each internal link leads to an id that the chapter file holds.
internal="$(grep -oE 'ch[0-9]+\.xhtml#[^"]+' <<<"$links" || true)"
[ -n "$internal" ] || {
	echo "not ok - no link stays inside the EPUB"
	bad=1
}
while IFS='#' read -r file id; do
	[ -n "$file" ] || continue
	grep -qF "id=\"$id\"" <<<"$(unzip -p "$output" "EPUB/text/$file")" || {
		echo "not ok - $file holds no id $id"
		bad=1
	}
done <<<"$internal"
exit "$bad"
