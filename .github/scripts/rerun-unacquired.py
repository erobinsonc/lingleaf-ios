#!/usr/bin/env python3
"""Decide whether a failed iOS CI run only failed because macOS jobs never got a runner.

GitHub sometimes cancels a macOS job with no steps ("The job was not acquired by Runner of type hosted even after multiple
attempts": a capacity limit, not a test). The gates then fail and someone has to press "Re-run failed jobs" by hand. This script
says when pressing it is safe to automate. It decides; it calls no API and runs nothing from the run it reads.

Usage: REPO=<owner/name> CURRENT_HEAD=<sha> rerun-unacquired.py <run.json> <jobs.json>
  run.json : GET /repos/{repo}/actions/runs/{id}      jobs.json : GET /repos/{repo}/actions/runs/{id}/jobs?per_page=100
Exit 0 and "rerun": re-run the failed jobs. Exit 10 and "skip: <reason>": do nothing. Any other exit: an error, do nothing.
"""
import json
import os
import re
import sys

MAX_ATTEMPT = 4  # the run that failed may be attempt 1..4: at most 3 automatic re-runs
# The jobs that fail when a job they need was cancelled (.github/scripts/ci-gate.py). "Prepare screenshots" has steps of its own,
# but it is red whenever a tour shard was cancelled, which is the case this exists for. If it fails for real next to a job without a
# runner, the re-run fails again the same way (at most 3 times) and the last attempt is the one a person reads: nothing is hidden.
# A job cancelled by hand before its first step, on the same commit, is also re-run: accepted, and bounded by MAX_ATTEMPT.
GATES = {
    "Core logic (tests, coverage ≥90%)",
    "App (SwiftLint, build, UI + accessibility tests)",
    "Prepare screenshots",
}
SHA = re.compile(r"[0-9a-f]{40}")


def decide(run, jobs, repo, current_head):
    """Return (rerun, reason). Every check must pass; anything unexpected is a skip."""
    if run.get("conclusion") != "failure":
        return False, "the run did not end in failure"
    if run.get("event") not in ("pull_request", "push"):
        return False, "not a pull request or push run"
    if (run.get("head_repository") or {}).get("full_name") != repo:
        return False, "the run is from a fork"
    attempt = run.get("run_attempt")
    if type(attempt) is not int or not 1 <= attempt <= MAX_ATTEMPT:
        return False, "no automatic re-runs left"
    head = run.get("head_sha")
    if not isinstance(head, str) or not SHA.fullmatch(head) or head != current_head:
        return False, "a newer commit exists: that run is the one that counts"
    if jobs.get("total_count") != len(jobs.get("jobs", [])) or jobs["total_count"] > 100:
        return False, "the job list is incomplete"
    unacquired = 0
    for job in jobs["jobs"]:
        result, name = job.get("conclusion"), job.get("name")
        if result in ("success", "skipped"):
            continue
        if result == "cancelled" and job.get("steps") == []:
            unacquired += 1
        elif result == "failure" and name in GATES:
            continue
        else:
            return False, f"a job ended as {result}: a person reads it"
    if unacquired == 0:
        return False, "no job was left without a runner"
    return True, f"{unacquired} job(s) never got a runner"


def main():
    with open(sys.argv[1], encoding="utf-8") as handle:
        run = json.load(handle)
    with open(sys.argv[2], encoding="utf-8") as handle:
        jobs = json.load(handle)
    rerun, reason = decide(run, jobs, os.environ["REPO"], os.environ["CURRENT_HEAD"])
    print(("rerun: " if rerun else "skip: ") + reason)
    sys.exit(0 if rerun else 10)


if __name__ == "__main__":
    main()
