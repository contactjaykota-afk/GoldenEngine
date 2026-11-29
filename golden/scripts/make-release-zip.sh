#!/usr/bin/env bash
# Golden Engine — build the Windows release ZIP reproducibly (same input -> same bytes -> same SHA-256):
# every file gets the commit's timestamp, files are added in a fixed (sorted) order, no extra attributes.
# Used by the release workflow and by the build workflow's ZIP check, so the checksum reported for a
# release candidate is the checksum the published ZIP will have when it is built from the same commit.
# Usage: make-release-zip.sh <folder named GoldenEngine> <output zip> [commit epoch seconds]
set -euo pipefail
DIR="${1:?folder}"; ZIP="${2:?zip}"; EPOCH="${3:-$(git log -1 --format=%ct)}"
[ "$(basename "$DIR")" = GoldenEngine ] || { echo "the folder must be called GoldenEngine"; exit 1; }
PARENT="$(cd "$(dirname "$DIR")" && pwd)"; OUT="$(cd "$(dirname "$ZIP")" && pwd)/$(basename "$ZIP")"
rm -f "$OUT"
find "$DIR" -exec touch -h -d "@$EPOCH" {} +
(cd "$PARENT" && find GoldenEngine -print | LC_ALL=C sort | TZ=UTC zip -X -q -9 -@ "$OUT")
echo "zip: $OUT"
echo "size: $(stat -c %s "$OUT") bytes ($(du -m "$OUT" | cut -f1) MB)"
echo "sha256: $(sha256sum "$OUT" | cut -d' ' -f1)"
