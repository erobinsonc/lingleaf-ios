"""Copies the screenshots attached by ScreenTour out of an .xcresult bundle
into ./screenshots, named <language>-<appearance>[-ax5]-<NN>-<screen>.png (ax5: the largest text size)."""

import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

result = sys.argv[1]
out = Path("screenshots")
out.mkdir(exist_ok=True)
raw = Path(tempfile.mkdtemp())
subprocess.run(
    ["xcrun", "xcresulttool", "export", "attachments", "--path", result, "--output-path", str(raw)],
    check=True,
)
manifest = json.loads((raw / "manifest.json").read_text())
count = 0
unrecognised = False  # a tour screenshot whose name no longer has the expected shape
for test in manifest:
    # A tour always takes numbered screenshots: if none is readable, the names changed, whatever they look like now.
    if any("ScreenTour" in value for value in test.values() if isinstance(value, str)):
        unrecognised = True
    for attachment in test.get("attachments", []):
        name = attachment.get("suggestedHumanReadableName", "")
        match = re.match(r"([a-z]{2}-(?:light|dark)(?:-ax5)?-\d\d[a-z]?-[a-z0-9-]+?)(?:_\d+)?(?:_[0-9A-F-]{36})?\.png$", name)
        if match:
            shutil.copy(raw / attachment["exportedFileName"], out / f"{match.group(1)}.png")
            count += 1
        elif not name or re.search(r"[a-z]{2}-(?:light|dark)(?:-ax5)?-\d\d", name):
            unrecognised = True
            shown = re.sub(r"[^A-Za-z0-9._ -]", "?", name)[:120]
            print(f"::warning::Tour screenshot not exported, its name has an unexpected shape: {shown or '(no name)'}")
print(f"Exported {count} screenshots")
if count == 0 and unrecognised:
    # Naming changed in this Xcode version: keep every image so nothing is lost. A shard that takes no tour screenshots
    # (ui-grammar) has only unnumbered ones and exports none.
    for test in manifest:
        for attachment in test.get("attachments", []):
            if attachment["exportedFileName"].endswith(".png"):
                shutil.copy(raw / attachment["exportedFileName"], out / attachment["exportedFileName"])
                count += 1
    print(f"Exported {count} screenshots with their raw names")
