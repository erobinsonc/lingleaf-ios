#!/usr/bin/env python3
"""The UI test shards that never got a macOS runner, as the matrix of the next try.

Usage: SHARDS='<matrix JSON of the try>' TRY=<1 to 4> missing-shards.py <jobs.json>
  SHARDS    : the matrix that try ran ({"include":[{name, args, count}]})
  jobs.json : GET /repos/{repo}/actions/runs/{id}/jobs?filter=latest&per_page=100
Prints {"include":[...]} with the shards whose job was cancelled before its first step. It fails, so nothing is retried and the App
gate stays red, unless every shard of that try is listed exactly once and either passed or never started: a shard whose tests
failed, timed out or were cancelled while running is never run again here.
"""
import json
import os
import sys


def job_name(shard, attempt):
    """The `name:` of the app-tests jobs in ios.yml (test-ci-scripts.sh checks that they agree)."""
    return f"Tests {shard} (macOS)" if attempt == 1 else f"Tests {shard} (macOS, try {attempt})"


def missing(shards, attempt, listing):
    jobs = listing["jobs"]
    if listing["total_count"] != len(jobs):
        sys.exit("::error::The job list is incomplete")
    left = []
    for shard in shards["include"]:
        found = [j for j in jobs if j["name"] == job_name(shard["name"], attempt)]
        if len(found) != 1:
            sys.exit(f"::error::Shard {shard['name']} is listed {len(found)} times, expected once")
        result, steps = found[0]["conclusion"], found[0].get("steps")
        if result == "success":
            continue
        if result != "cancelled" or steps != []:
            sys.exit(f"::error::Shard {shard['name']} ran and ended as {result}: that is a result, not a missing runner")
        left.append(shard)
    if not left:
        sys.exit("::error::No shard is missing")
    return {"include": left}


if __name__ == "__main__":
    with open(sys.argv[1], encoding="utf-8") as handle:
        listing = json.load(handle)
    print(json.dumps(missing(json.loads(os.environ["SHARDS"]), int(os.environ["TRY"]), listing), separators=(",", ":")))
