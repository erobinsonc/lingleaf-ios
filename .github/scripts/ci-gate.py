#!/usr/bin/env python3
"""Final verdict of a required check that is only a gate (the heavy work runs in other jobs).

Usage: MODE=<plan mode> NEEDS='<toJSON(needs)>' ci-gate.py --heavy a,b --verify c
  heavy jobs : must succeed in `full`, must be skipped in `same-tree` and `release`.
               `a>a-2>a-3` is one job with its retries: a later try counts only if every try before it was `abandoned` (GitHub
               never gave it a runner, so nothing ran), and the tries after the one that ran must be skipped. A try that
               failed is final.
  verify jobs: must succeed in `release`, must be skipped otherwise
  required   : must have succeeded in every mode (the script tests)
  plan       : must have succeeded, so a missing or failed plan can never pass (--no-plan: a workflow without a plan job)
A failed, cancelled, or unexpectedly skipped job never passes: only the exact expected result does.
"""
import argparse
import json
import os
import sys

parser = argparse.ArgumentParser()
parser.add_argument("--heavy", default="")
parser.add_argument("--verify", default="")
parser.add_argument("--required", default="")
parser.add_argument("--no-plan", action="store_true")
args = parser.parse_args()
needs = json.loads(os.environ["NEEDS"])
mode = os.environ.get("MODE", "")
heavy = [j for j in args.heavy.split(",") if j]  # chains; a job without retries is a chain of one
every_heavy = [j for chain in heavy for j in chain.split(">")]
verify = [j for j in args.verify.split(",") if j]
required = [j for j in args.required.split(",") if j]


def settle(chain):
    """The job of the chain that decides, and the tries after it: the first one that was not abandoned (or the last)."""
    tries = chain.split(">")
    for i, job in enumerate(tries):
        if needs.get(job, {}).get("result") != "abandoned" or i == len(tries) - 1:
            return job, tries[i + 1:]


expect = {}
if mode == "full":
    for chain in heavy:
        decisive, later = settle(chain)
        expect[decisive] = "success"
        expect.update({j: "skipped" for j in later})
    expect.update({j: "skipped" for j in verify})
elif mode == "same-tree":
    expect.update({j: "skipped" for j in every_heavy + verify})
elif mode == "release":
    expect.update({j: "skipped" for j in every_heavy}); expect.update({j: "success" for j in verify})
else:
    sys.exit(f"::error::Unknown CI mode '{mode[:20]}': the plan job did not succeed.")

expect.update({j: "success" for j in required})
bad = []
if not args.no_plan and needs.get("plan", {}).get("result") != "success":
    bad.append("plan")
for job, want in expect.items():
    got = needs.get(job, {}).get("result", "missing")
    print(f"{job}: {got} (expected {want})")
    if got != want:
        bad.append(job)
if bad:
    sys.exit(f"::error::CI gate failed in mode '{mode}': {', '.join(bad)}")
print(f"CI gate passed in mode '{mode}'")
