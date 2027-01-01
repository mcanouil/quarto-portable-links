# shellcheck shell=bash
# Shared by the EPUB checks: source it, call has_link for each link, then tap_done.
# shellcheck source=tests/_extensions/mcanouil/extension-test/checks/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/../_extensions/mcanouil/extension-test/checks/lib.sh"

links="$(unzip -p "${output}" 'EPUB/text/*.xhtml' | grep -oE '<a href="[^"]*"[^>]*>[^<]*</a>')"

# has_link <pattern of the href> <link text>
has_link() {
	expect "the link '$2'" "the target $1" grep -qE "<a href=\"$1\"[^>]*>$2</a>" <<<"${links}"
}
