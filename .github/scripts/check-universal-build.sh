#!/usr/bin/env bash
# Checks that every app and test bundle of a build runs on Apple Silicon and on Intel, and that its arm64 part is signed
# (Apple Silicon refuses unsigned code). Usage: check-universal-build.sh <products directory>
set -euo pipefail
runs_on_both() { # <file>
  local name arch archs
  name="$(basename "$1")"
  archs=" $(lipo -archs "$1") "
  for arch in arm64 x86_64; do
    [[ "$archs" == *" $arch "* ]] || { echo "::error::$name is not built for $arch:$archs"; exit 1; }
  done
  codesign --display --architecture arm64 "$1" || { echo "::error::$name is not signed for arm64"; exit 1; }
}
found=0
while IFS= read -r -d '' bundle; do
  name="$(basename "$bundle")"
  program="$bundle/${name%.*}"
  [ -f "$program" ] || { echo "::error::$name has no program"; exit 1; }
  runs_on_both "$program"
  # A debug build keeps the app's code in Lingleaf.debug.dylib; the program only loads it.
  while IFS= read -r -d '' library; do runs_on_both "$library"; done < <(find "$bundle" -maxdepth 1 -type f -name '*.dylib' -print0)
  found=$((found + 1))
done < <(find "$1" -type d \( -name '*.app' -o -name '*.xctest' \) -print0)
[ "$found" -gt 0 ] || { echo "::error::No app in $1"; exit 1; }
echo "$found bundles run on both kinds of machine"
