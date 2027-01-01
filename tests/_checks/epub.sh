# shellcheck shell=bash
# Shared by the EPUB checks: source it, then call has_link for each link.
output="${EXTENSION_TEST_OUTPUT:?}"
links="$(unzip -p "$output" 'EPUB/text/*.xhtml' | grep -oE '<a href="[^"]*"[^>]*>[^<]*</a>')"
bad=0

# has_link <pattern of the href> <link text>
has_link() {
	grep -qE "<a href=\"$1\"[^>]*>$2</a>" <<<"$links" || {
		echo "not ok - the link '$2' is not $1"
		# shellcheck disable=SC2034 # read by the script that sources this file
		bad=1
	}
}
