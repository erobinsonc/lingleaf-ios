#!/usr/bin/env python3
"""The UI test shards of the App job: one source of truth for the workflow and for its check.

  test-shards.py --matrix   prints the GitHub matrix JSON ({"include":[{name, args, count}]}); `count` is
                            the number of tests the shard must execute (the workflow compares it)
  test-shards.py --check    checks the shards against LingleafUITests/*.swift: every name exists,
                            no test is listed twice and every test runs in exactly one shard.

A shard runs `xcodebuild test-without-building` with its -only-testing/-skip-testing arguments.
The shard marked `rest` runs the whole UI test target minus everything the other shards name, so a
test added later is never left out: it lands there until someone rebalances.
"""
import json
import re
import sys
from pathlib import Path

T = "LingleafUITests"  # the UI test target
# Balanced from measured times (minutes of tests, macos-15, 2026-12-28): the four tours of `tours` 37; the accessibility audit 32
# and the Spanish light tour 7; the Grammar classes 28; the rest 41, of which testAuditedScreensScaleWithDynamicType is 27. The
# old split had 69 minutes in one shard. Four shards on purpose: every shard needs a macOS runner of its own. `only` takes a test
# (Class/test) or a whole class (Class).
SHARDS = [
    {"name": "tours", "only": [
        "ScreenTour/testTourEnglishDark",
        "ScreenTour/testTourSpanishLargestText",
        "ScreenTour/testTourEnglishLight",
        "ScreenTour/testTourEnglishLargestText",
    ]},
    {"name": "tour-3-audit", "only": [
        "ScreenTour/testTourSpanishLight",
        "LingleafUITests/testAccessibilityAudit",
        "LingleafUITests/testListenReadsTheWordTheSentenceAndTheParagraph",
    ]},
    {"name": "ui-grammar", "only": [
        "GrammarUITests",
        "GrammarVerbsUITests",
        "GrammarBottomClearanceTests",
        "GrammarPracticeUITests",
        "GrammarTranslationUITests",
    ]},
    {"name": "ui-rest", "rest": True},
]


# Attributes (@MainActor, @available(...)) and modifiers (private final, override...) before a declaration.
MODIFIERS = (r"\s*(?:@\w+(?:\([^)]*\))?\s+)*"
             r"(?:(?:public|internal|private|fileprivate|open|final|override|nonisolated)\s+)*")


def explicit():
    return [f"{T}/{n}" for s in SHARDS for n in s.get("only", [])]


def selectors(shard):
    if shard.get("rest"):
        return [T], explicit()
    return [f"{T}/{n}" for n in shard["only"]], []


def matrix(root):
    tests = tests_in_sources(root)
    include = []
    for s in SHARDS:
        only, skip = selectors(s)
        args = [f"-only-testing:{x}" for x in only] + [f"-skip-testing:{x}" for x in skip]
        include.append({"name": s["name"], "args": " ".join(args),
                        "count": sum(1 for t in tests if selected(s, t))})
    return {"include": include}


def tests_in_sources(root):
    found = []
    for path in sorted(Path(root, T).glob("*.swift")):
        current = None
        for line in path.read_text().splitlines():
            m = re.match(MODIFIERS + r"(?:class|extension)\s+(\w+)", line)
            if m:
                current = m.group(1)
            m = re.match(MODIFIERS + r"func\s+(test\w*)\s*\(", line)
            if m and current:
                found.append(f"{T}/{current}/{m.group(1)}")
    return found


def selected(shard, test):
    only, skip = selectors(shard)
    hit = lambda ids: any(test == i or test.startswith(i + "/") for i in ids)  # noqa: E731
    return hit(only) and not hit(skip)


def check(root):
    tests = tests_in_sources(root)
    problems = []
    if not tests:
        problems.append("no tests found in the sources")
    names = explicit()
    for dup in {n for n in names if names.count(n) > 1}:
        problems.append(f"listed in more than one shard: {dup}")
    for n in names:
        if not any(t == n or t.startswith(n + "/") for t in tests):
            problems.append(f"does not exist in the sources: {n}")
    if sum(1 for s in SHARDS if s.get("rest")) != 1:
        problems.append("exactly one shard must be the `rest` shard")
    for t in tests:
        where = [s["name"] for s in SHARDS if selected(s, t)]
        if len(where) != 1:
            problems.append(f"{t} runs in {len(where)} shards: {where}")
    for p in problems:
        print(f"::error::{p}")
    print(f"{len(tests)} tests in {len(SHARDS)} shards" + (": problems found" if problems else ": OK"))
    return 1 if problems else 0


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[2]
    if "--matrix" in sys.argv:
        print(json.dumps(matrix(root), separators=(",", ":")))
    elif "--check" in sys.argv:
        sys.exit(check(root))
    else:
        sys.exit(__doc__)
