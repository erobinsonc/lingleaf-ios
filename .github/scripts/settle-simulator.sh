#!/usr/bin/env bash
# Waits until a booted simulator opens apps quickly. `simctl bootstatus` ends before that: for about a minute a launch takes
# 20 s or more, and XCTest gives up on the first tests ("Timed out while acquiring background assertion").
# It opens Apple's Settings, never Lingleaf: a slow or broken launch of our app must fail its own test.
# If the simulator never settles it only warns: the tests run anyway and decide.
# Usage: settle-simulator.sh <simulator id>
set -uo pipefail
udid="${1:?simulator id}"
app=com.apple.Preferences
quick="${QUICK_SECONDS:-5}"      # a launch this fast, twice in a row, is a settled simulator
limit="${LIMIT_SECONDS:-300}"
one="${LAUNCH_SECONDS:-60}"      # a launch that hangs is stopped
start=$SECONDS
settled=0
while [ "$settled" -lt 2 ]; do
  if [ $((SECONDS - start)) -ge "$limit" ]; then
    echo "::warning::The simulator still opens apps slowly after $((SECONDS - start)) s"
    exit 0
  fi
  before=$SECONDS
  if said="$(perl -e 'alarm shift; exec @ARGV or exit 127' "$one" xcrun simctl launch --terminate-running-process "$udid" "$app" 2>&1)"; then
    took=$((SECONDS - before))
    echo "Settings opened in $took s"
    if [ "$took" -le "$quick" ]; then settled=$((settled + 1)); else settled=0; fi
  else
    # Why, as plain text: one short line that can't be a workflow command.
    why="$(tail -n 1 <<< "$said" | LC_ALL=C tr -cd '[:alnum:] .,_()=-' | cut -c1-200)"
    echo "Settings did not open ($((SECONDS - before)) s): $why"
    settled=0
  fi
  sleep "${PAUSE_SECONDS:-2}"
done
perl -e 'alarm shift; exec @ARGV or exit 127' "$one" xcrun simctl terminate "$udid" "$app" >/dev/null 2>&1
echo "The simulator settled after $((SECONDS - start)) s"
