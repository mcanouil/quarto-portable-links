#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=tests/_checks/epub.sh
source "$(dirname "${BASH_SOURCE[0]}")/epub.sh"

site="https://example\.com/site/guide"
has_link "$site/deep/d\.html" "subfolder"
has_link "$site/other\.html#sec" "with an anchor"
has_link "$site/other\.html\?q=term" "with a query"
has_link "https://quarto\.org/docs/x\.html" "elsewhere"
exit "$bad"
