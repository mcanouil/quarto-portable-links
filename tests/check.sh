#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
rm -rf _extensions
mkdir _extensions
cp -R ../_extensions/portable-links _extensions/portable-links
quarto render >/dev/null
grep -q '(https://example.com/site/methods.html)' enabled.md || { echo "FAIL: enabled page not rewritten" >&2; exit 1; }
for f in disabled disabled-string; do
  grep -q '(methods.qmd)' "$f.md" || { echo "FAIL: $f page was rewritten" >&2; exit 1; }
done
echo "OK"
