#!/usr/bin/env bash
# Checks the downloaded screenshots before the job that holds a write token sees them.
# Only flat, regular, real PNG files within sane limits pass; anything else fails the
# job. Writes ready=true|false to $GITHUB_OUTPUT (false: nothing to publish).
# Usage: verify-screenshots.sh <dir>
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
dir="${1:?directory}"
out="${GITHUB_OUTPUT:-/dev/null}"
# The tours and the audit of 0.5.1 make about 200 files and 52 MiB: room for a few screens more, no further.
max_files=240
max_bytes=$((5 * 1024 * 1024))
max_total=$((64 * 1024 * 1024))
total=0

if [ ! -d "$dir" ] || [ -z "$(ls -A "$dir")" ]; then
  echo "No screenshots to publish"
  echo "ready=false" >> "$out"
  exit 0
fi

count=0
while IFS= read -r -d '' entry; do
  name="${entry##*/}"
  # A file name is attacker data: show only a safe, short form in workflow commands.
  shown="$(printf '%s' "$name" | LC_ALL=C tr -c 'A-Za-z0-9._-' '?' | head -c 60)"
  [ -f "$entry" ] && [ ! -L "$entry" ] || { echo "::error::Not a regular file: $shown"; exit 1; }
  [[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*\.png$ ]] || { echo "::error::Unexpected file name: $shown"; exit 1; }
  size="$(wc -c < "$entry")"
  [ "$size" -le "$max_bytes" ] || { echo "::error::Too large: $shown"; exit 1; }
  total=$((total + size))
  [ "$total" -le "$max_total" ] || { echo "::error::Total size over the limit"; exit 1; }
  # Every chunk, CRC, IHDR first, IEND last with nothing after it, and a size within budget (verify-png.py).
  python3 -I -B "$here/verify-png.py" "$entry" 2>/dev/null || { echo "::error::Not an acceptable PNG: $shown"; exit 1; }
  count=$((count + 1))
done < <(find "$dir" -mindepth 1 -print0)
[ "$count" -le "$max_files" ] || { echo "::error::Too many files: $count"; exit 1; }
echo "Verified $count screenshots"
echo "ready=true" >> "$out"
