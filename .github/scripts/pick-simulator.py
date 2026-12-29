#!/usr/bin/env python3
"""Picks the simulator the CI uses from `xcrun simctl list devices available -j` (stdin):
the first iPhone of the newest iOS runtime, or of the runtime given. Prints "<udid> <runtime id>".
Usage: xcrun simctl list devices available -j | pick-simulator.py [runtime id]"""
import json
import re
import sys


def version(runtime):
    """(26, 0) for com.apple.CoreSimulator.SimRuntime.iOS-26-0: numeric, so iOS-100-0 sorts after iOS-26-0."""
    return tuple(int(part) for part in re.findall(r"\d+", runtime.rsplit(".", 1)[-1]))


wanted = sys.argv[1] if len(sys.argv) > 1 else None
devices = json.load(sys.stdin)["devices"]
for runtime, found in sorted(devices.items(), key=lambda item: version(item[0]), reverse=True):
    if "iOS" not in runtime or (wanted is not None and runtime != wanted):
        continue
    for device in found:
        if device["name"].startswith("iPhone"):
            print(device["udid"], runtime)
            sys.exit(0)
sys.exit(f"::error::No iPhone simulator{f' of {wanted}' if wanted else ''} on this runner")
