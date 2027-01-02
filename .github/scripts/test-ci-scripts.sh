#!/usr/bin/env bash
# Local tests for ci-plan.sh, ci-gate.py, verify-prior-ci.py, test-shards.py and missing-shards.py.
# Usage: .github/scripts/test-ci-scripts.sh
set -uo pipefail
# Python runs as `python3 -I -B`: -I ignores PYTHON* variables, so the flag -B (not an env var) is what keeps
# bytecode from being written, and no repository module is imported (a swapped .pyc would run instead of its source).
here="$(cd "$(dirname "$0")" && pwd)"
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=1; }
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT

# --- no Python outside .github/scripts, no bytecode, no extension modules or .pth: stop before running any Python ---
root="$(cd "$here/../.." && pwd)"
if ! "$here/check-python-files.sh" "$root"; then echo "FAIL unexpected Python files in the repository, nothing was run"; exit 1; fi
tracked="$(git -C "$root" ls-files 2>/dev/null | grep -E '(^|/)__pycache__/|\.py[co]$' || true)"
[ -z "$tracked" ] && ok "no tracked bytecode" || { echo "FAIL bytecode is tracked: $tracked"; exit 1; }
ok "no Python files outside .github/scripts, no bytecode"
# The detector itself, on small trees.
mkdir -p "$t/py/.github/scripts" "$t/py/sub"
printf 'x = 1\n' > "$t/py/.github/scripts/ok.py"
"$here/check-python-files.sh" "$t/py" >/dev/null 2>&1 && ok "python check: only .github/scripts passes" || bad "python check: clean tree"
for name in json.py sitecustomize.py sub/x.py mod.so evil.pth sub/__pycache__/a.cpython-313.pyc; do
  rm -rf "$t/py2"; mkdir -p "$t/py2/.github/scripts" "$t/py2/sub" "$t/py2/sub/__pycache__"; printf 'x\n' > "$t/py2/$name"
  "$here/check-python-files.sh" "$t/py2" >/dev/null 2>&1 && bad "python check missed $name" || ok "python check fails on $name"
done
grep -qE '^(__pycache__/|\*\.pyc)$' "$root/.gitignore" && ok ".gitignore keeps bytecode out" || bad ".gitignore lacks __pycache__/ or *.pyc"

# --- the app may not override accessibility frames (the audit tests trust them) ---
"$here/check-accessibility-frames.sh" "$root" >/dev/null && ok "app: no accessibility frame overrides" || bad "app overrides an accessibility frame"
mkdir -p "$t/app/Lingleaf" "$t/clean/Lingleaf"
printf 'struct V { var x = 1 }\n' > "$t/clean/Lingleaf/V.swift"
"$here/check-accessibility-frames.sh" "$t/clean" >/dev/null && ok "frames check: clean tree passes" || bad "frames check: clean tree"
for needle in 'view.accessibilityFrame = .zero' 'view.accessibilityPath = UIBezierPath()' 'func f() { _ = accessibilityFrameInContainerSpace }'; do
  printf '%s\n' "$needle" > "$t/app/Lingleaf/V.swift"
  "$here/check-accessibility-frames.sh" "$t/app" >/dev/null 2>&1 && bad "frames check missed: $needle" || ok "frames check fails on: ${needle%% *}"
done

# --- shards: sources and shard lists agree ---
python3 -I -B "$here/test-shards.py" --check >/dev/null && ok "shards: every test runs in exactly one shard" || bad "shards: check"

# --- gate ---
needs() { # <plan> <heavy> <verify> [scripts]
  printf '{"plan":{"result":"%s"},"heavy":{"result":"%s"},"verify":{"result":"%s"},"scripts":{"result":"%s"}}' "$1" "$2" "$3" "${4:-success}"; }
gate() { # <want-rc> <mode> <plan> <heavy> <verify>
  local want="$1" mode="$2"; shift 2
  MODE="$mode" NEEDS="$(needs "$@")" python3 -I -B "$here/ci-gate.py" --heavy heavy --verify verify --required scripts >/dev/null 2>&1; local rc=$?
  if { [ "$want" = 0 ] && [ $rc -eq 0 ]; } || { [ "$want" != 0 ] && [ $rc -ne 0 ]; }; then ok "gate $mode $* -> $want"; else bad "gate $mode $* (rc=$rc)"; fi
}
gate 0 full success success skipped
gate 1 full success failure skipped
gate 1 full success cancelled skipped
gate 1 full success skipped skipped      # a skipped heavy job in full mode must not pass
gate 1 full failure success skipped      # plan failed
gate 1 full success success success
gate 0 same-tree success skipped skipped
gate 1 same-tree success success skipped
gate 1 same-tree success failure skipped
gate 0 release success skipped success
gate 1 release success skipped failure
gate 1 release success skipped skipped   # release without the prior-run check
gate 1 release success success success
gate 1 "" success success skipped        # unknown mode
gate 1 bogus success skipped skipped
for m in full same-tree; do   # the script tests must have succeeded in every mode
  r=skipped; [ "$m" = full ] && r=success
  MODE="$m" NEEDS="$(needs success $r skipped failure)" python3 -I -B "$here/ci-gate.py" --heavy heavy --verify verify --required scripts >/dev/null 2>&1 && bad "gate $m passed with failing script tests" || ok "gate $m fails when the script tests failed"
done
MODE=release NEEDS="$(needs success skipped success cancelled)" python3 -I -B "$here/ci-gate.py" --heavy heavy --verify verify --required scripts >/dev/null 2>&1 && bad "gate release passed with cancelled script tests" || ok "gate release fails when the script tests were cancelled"
NEEDS='{"plan":{"result":"success"}}' MODE=full python3 -I -B "$here/ci-gate.py" --heavy heavy >/dev/null 2>&1 && bad "gate: missing job passed" || ok "gate: a missing job fails"

# --- fake gh (canned API answers chosen by $FAKE_CASE; the commit comes from the query) ---
mkdir -p "$t/bin"
cat > "$t/bin/gh" <<'GH'
#!/bin/sh
sha=$(printf '%s' "$2" | sed -n 's/.*head_sha=\([0-9a-f]*\).*/\1/p')
case "$2" in
  *workflows/ios.yml/runs*)
    run() { echo '{"workflow_runs":[{"id":7,"run_number":3,"head_sha":"'$sha'","head_branch":"'$1'","event":"push","status":"'$2'","conclusion":'$3'}]}'; }
    case "$FAKE_CASE" in
      none) echo '{"workflow_runs":[]}' ;;
      pending) run develop in_progress null ;;
      failed|norunner*) run develop completed '"failure"' ;;
      otherbranch) run feat/x completed '"success"' ;;
      *) run "${FAKE_BRANCH:-develop}" completed '"success"' ;;
    esac ;;
  *runs/7/jobs*)
    ok='{"name":"CI script tests","conclusion":"success"},{"name":"Core logic (tests, coverage ≥90%)","conclusion":"success"}'
    app='{"name":"App (SwiftLint, build, UI + accessibility tests)","conclusion":"success"}'
    case "$FAKE_CASE" in
      missingjob) echo '{"jobs":['"$ok"']}' ;;
      skippedapp) echo '{"jobs":['"$ok"',{"name":"App (SwiftLint, build, UI + accessibility tests)","conclusion":"skipped"}]}' ;;
      norunner) echo '{"total_count":4,"jobs":['"$ok,$app"',{"name":"Tests ui-rest (macOS)","conclusion":"cancelled","steps":[]}]}' ;;
      norunner-stopped) echo '{"total_count":4,"jobs":['"$ok,$app"',{"name":"Tests ui-rest (macOS)","conclusion":"cancelled","steps":[{}]}]}' ;;
      norunner-failure) echo '{"total_count":5,"jobs":['"$ok,$app"',{"name":"x","conclusion":"cancelled","steps":[]},{"name":"y","conclusion":"failure","steps":[{}]}]}' ;;
      norunner-partial) echo '{"total_count":101,"jobs":['"$ok,$app"',{"name":"x","conclusion":"cancelled","steps":[]}]}' ;;
      norunner-redgate) echo '{"total_count":3,"jobs":['"$ok"',{"name":"x","conclusion":"cancelled","steps":[]}]}' ;;
      duplicate) echo '{"jobs":['"$ok,$app,$app"']}' ;;
      *) echo '{"jobs":['"$ok,$app"']}' ;;
    esac ;;
esac
GH
chmod +x "$t/bin/gh"
export GITHUB_REPOSITORY=o/r

# --- plan: real git repositories ---
git_() { git -c user.name=t -c user.email=t@t -c init.defaultBranch=main -c commit.gpgsign=false "$@"; }
o="$t/origin.git"; git_ init -q --bare "$o"
w="$t/w"; git_ clone -q "$o" "$w" 2>/dev/null; cd "$w" || exit 1
echo 1 > a; git_ add a; git_ commit -qm one; git_ push -q origin HEAD:main
git_ checkout -q -b develop; echo 2 > b; git_ add b; git_ commit -qm two; git_ push -q origin develop
dev_sha="$(git rev-parse HEAD)"
plan() { # <event> <base> <head_ref> <sha> <same_repo>  -> prints mode
  rm -f "$t/out"; PATH="$t/bin:$PATH" EVENT_NAME="$1" BASE_REF="$2" HEAD_REF="$3" HEAD_SHA="$4" SAME_REPO="$5" GITHUB_OUTPUT="$t/out" "$here/ci-plan.sh" >/dev/null 2>&1
  sed -n 's/^mode=//p' "$t/out"
}
want() { [ "$2" = "$3" ] && ok "plan $1 -> $3" || bad "plan $1: got '$2', want '$3'"; }
want "push" "$(plan push develop develop "$dev_sha" true)" full
want "release (main is an ancestor of develop)" "$(plan pull_request main develop "$dev_sha" true)" release
want "release from a fork named develop" "$(plan pull_request main develop "$dev_sha" false)" full
# main moves on: no longer an ancestor of develop -> full
git_ checkout -q main; echo 3 > c; git_ add c; git_ commit -qm hotfix; git_ push -q origin main
want "release, main not an ancestor" "$(plan pull_request main develop "$dev_sha" true)" full
# sync PR: a branch whose tree equals develop's tree (merge of main into develop-like branch)
git_ checkout -q -b sync "$dev_sha"; git_ merge -q --no-edit main; git_ checkout -q develop; git_ merge -q --no-edit sync; git_ push -q origin develop
sync_sha="$(git rev-parse HEAD)"   # develop tip now includes main
git_ checkout -q -b fix/sync-again "$sync_sha"; git_ commit -q --allow-empty -m empty
want "sync PR, identical tree, base tip CI green" "$(FAKE_CASE=good plan pull_request develop fix/sync-again "$(git rev-parse HEAD)" true)" same-tree
want "sync PR, identical tree, base tip CI failed" "$(FAKE_CASE=failed plan pull_request develop fix/sync-again "$(git rev-parse HEAD)" true)" full
want "sync PR, identical tree, base tip CI pending" "$(FAKE_CASE=pending plan pull_request develop fix/sync-again "$(git rev-parse HEAD)" true)" full
want "sync PR, identical tree, base tip has no push run" "$(FAKE_CASE=none plan pull_request develop fix/sync-again "$(git rev-parse HEAD)" true)" full
echo changed > c; git_ add c; git_ commit -qm "workflow-like change"
want "any difference in tree" "$(FAKE_CASE=good plan pull_request develop fix/sync-again "$(git rev-parse HEAD)" true)" full
want "garbage sha" "$(plan pull_request develop fix/x 'not-a-sha' true)" full
want "garbage base" "$(plan pull_request '--upload-pack=x' fix/x "$(git rev-parse HEAD)" true)" full
# The same decisions in a partial clone, which is what the workflow checks out.
git_ -C "$o" config uploadpack.allowFilter true; git_ push -q origin HEAD:refs/heads/fix/differs
differs_sha="$(git rev-parse HEAD)"
git_ clone -q --filter=blob:none "file://$o" "$t/partial" 2>/dev/null; cd "$t/partial" || exit 1
[ "$(git config remote.origin.promisor)" = true ] && ok "plan partial clone: file contents were left out" || bad "plan partial clone: not a partial clone"
want "partial clone, release" "$(plan pull_request main develop "$sync_sha" true)" release
want "partial clone, identical tree, base tip CI green" "$(FAKE_CASE=good plan pull_request develop fix/sync-again "$sync_sha" true)" same-tree
want "partial clone, identical tree, base tip CI failed" "$(FAKE_CASE=failed plan pull_request develop fix/sync-again "$sync_sha" true)" full
want "partial clone, different tree" "$(FAKE_CASE=good plan pull_request develop fix/differs "$differs_sha" true)" full
# A head that the origin has and the checkout does not: it would pass as a release if git fetched it on demand.
late_sha="$(git_ -C "$w" commit-tree "$sync_sha^{tree}" -p "$sync_sha" -m late)"
git_ -C "$w" push -q origin "$late_sha:refs/heads/late"
want "partial clone, head missing from the checkout" "$(plan pull_request main develop "$late_sha" true)" full
cd "$t" || exit 1

sha=0123456789abcdef0123456789abcdef01234567
verify() { FAKE_CASE="$1" PATH="$t/bin:$PATH" python3 -I -B "$here/verify-prior-ci.py" "$sha" "${@:2}" >/dev/null 2>&1; }
verify good && ok "verify: green develop push run passes" || bad "verify: good case"
verify norunner && ok "verify: a job without a runner that a later try covered passes" || bad "verify: norunner"
for c in none pending failed otherbranch missingjob skippedapp duplicate norunner-stopped norunner-failure norunner-partial norunner-redgate; do verify "$c" && bad "verify: $c passed" || ok "verify: $c fails"; done
FAKE_BRANCH=main verify good --branch main && ok "verify: --branch main passes for a main run" || bad "verify: --branch"
verify good --branch "--evil" && bad "verify: option-like branch accepted" || ok "verify: option-like branch refused"
# ancestry re-check at verify time (inside the sandbox repo: origin/main vs develop's tip)
cd "$w" || exit 1
git_ checkout -q main; git_ pull -q origin main 2>/dev/null
sha_main="$(git rev-parse HEAD)"
git_ checkout -q -b rel develop 2>/dev/null; git_ merge -q --no-edit main 2>/dev/null; sha_rel="$(git rev-parse HEAD)"
FAKE_CASE=good PATH="$t/bin:$PATH" python3 -I -B "$here/verify-prior-ci.py" "$sha_rel" --require-ancestor main >/dev/null 2>&1 && ok "verify: main is an ancestor -> passes" || bad "verify: ancestor case"
git_ checkout -q main; echo more > d; git_ add d; git_ commit -qm "main moved"; git_ push -q origin main 2>/dev/null
FAKE_CASE=good PATH="$t/bin:$PATH" python3 -I -B "$here/verify-prior-ci.py" "$sha_rel" --require-ancestor main >/dev/null 2>&1 && bad "verify: moved main accepted" || ok "verify: main moved since the plan -> fails"
cd "$t" || exit 1

# --- merge-screenshots ---
png() { printf '\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR\x00\x00\x00\x01\x00\x00\x00\x01xx' > "$1"; }
mk() { rm -rf "$t/parts" "$t/merged"; mkdir -p "$t/parts/a" "$t/parts/b"; png "$t/parts/a/en-light-01-x.png"; png "$t/parts/b/es-light-01-x.png"; }
mk; "$here/merge-screenshots.sh" "$t/parts" "$t/merged" >/dev/null 2>&1 && [ "$(ls "$t/merged" | wc -l)" = 2 ] && ok "merge: two shards flatten" || bad "merge: good"
mk; png "$t/parts/b/en-light-01-x.png"; "$here/merge-screenshots.sh" "$t/parts" "$t/merged" >/dev/null 2>&1 && bad "merge: duplicate accepted" || ok "merge: a name from two shards fails"
mk; ln -s /proc/self/environ "$t/parts/a/l.png"; "$here/merge-screenshots.sh" "$t/parts" "$t/merged" >/dev/null 2>&1 && bad "merge: symlink accepted" || ok "merge: symlink fails"
mk; mkdir "$t/parts/a/sub"; "$here/merge-screenshots.sh" "$t/parts" "$t/merged" >/dev/null 2>&1 && bad "merge: nested dir accepted" || ok "merge: nested directory fails"
mk; png "$t/parts/loose.png"; "$here/merge-screenshots.sh" "$t/parts" "$t/merged" >/dev/null 2>&1 && bad "merge: loose file accepted" || ok "merge: file outside artifact folders fails"
rm -rf "$t/parts"; "$here/merge-screenshots.sh" "$t/parts" "$t/merged" >/dev/null 2>&1 && ok "merge: nothing downloaded is fine" || bad "merge: empty"

# --- pick-simulator ---
sim='{"devices":{"com.apple.CoreSimulator.SimRuntime.iOS-18-6":[{"name":"iPhone 16","udid":"A"}],"com.apple.CoreSimulator.SimRuntime.iOS-26-0":[{"name":"iPad Air","udid":"B"},{"name":"iPhone 17","udid":"C"}],"com.apple.CoreSimulator.SimRuntime.watchOS-26-0":[{"name":"iPhone-like","udid":"D"}]}}'
[ "$(printf '%s' "$sim" | python3 -I -B "$here/pick-simulator.py")" = "C com.apple.CoreSimulator.SimRuntime.iOS-26-0" ] && ok "simulator: newest iOS runtime, first iPhone" || bad "simulator pick"
sim2='{"devices":{"com.apple.CoreSimulator.SimRuntime.iOS-9-3":[{"name":"iPhone 6","udid":"E"}],"com.apple.CoreSimulator.SimRuntime.iOS-26-0":[{"name":"iPhone 17","udid":"F"}],"com.apple.CoreSimulator.SimRuntime.iOS-100-0":[{"name":"iPhone 99","udid":"G"}],"com.apple.CoreSimulator.SimRuntime.iOS-26-4":[{"name":"iPhone 17e","udid":"H"}]}}'
[ "$(printf '%s' "$sim2" | python3 -I -B "$here/pick-simulator.py" | cut -d' ' -f1)" = G ] && ok "simulator: iOS-100-0 beats iOS-26-4 beats iOS-9-3 (numeric, not string order)" || bad "simulator: version order"
sim3='{"devices":{"com.apple.CoreSimulator.SimRuntime.iOS-26-0":[{"name":"iPhone 17","udid":"F"}],"com.apple.CoreSimulator.SimRuntime.iOS-26-4":[{"name":"iPhone 17e","udid":"H"}]}}'
[ "$(printf '%s' "$sim3" | python3 -I -B "$here/pick-simulator.py" | cut -d' ' -f1)" = H ] && ok "simulator: iOS-26-4 beats iOS-26-0" || bad "simulator: minor version"
printf '{"devices":{}}' | python3 -I -B "$here/pick-simulator.py" >/dev/null 2>&1 && bad "simulator: none accepted" || ok "simulator: none fails"
rt=com.apple.CoreSimulator.SimRuntime.iOS-26
[ "$(printf '%s' "$sim2" | python3 -I -B "$here/pick-simulator.py" $rt-0)" = "F $rt-0" ] && ok "simulator: the runtime of the build, though there are newer ones" || bad "simulator: runtime asked for"
printf '%s' "$sim2" | python3 -I -B "$here/pick-simulator.py" $rt-2 >/dev/null 2>&1 && bad "simulator: another runtime accepted" || ok "simulator: without the runtime of the build it fails"
printf '%s' "$sim2" | python3 -I -B "$here/pick-simulator.py" "" >/dev/null 2>&1 && bad "simulator: empty runtime accepted" || ok "simulator: an empty runtime fails"

# --- shards: modifiers and attributes on classes and tests, and the per-shard count ---
mkdir -p "$t/src/LingleafUITests"
cat > "$t/src/LingleafUITests/A.swift" <<'SW'
@MainActor
final class First: XCTestCase {
    func testOne() {}
    @available(iOS 18, *) func testTwo() {}
    private func helper() {}
}
private final class Second: XCTestCase {
    override func testThree() {}
}
@MainActor final class Third: XCTestCase {
    func testFour() {}
}
extension First {
    func testFive() throws {}
}
SW
n="$(python3 -I -B - "$here" "$t/src" <<'PY'
import sys
from pathlib import Path
# Compiled from the source text: no import machinery, so no cached bytecode can stand in for the source.
namespace = {"__name__": "test_shards", "__file__": sys.argv[1] + "/test-shards.py"}
exec(compile(Path(namespace["__file__"]).read_text(), namespace["__file__"], "exec"), namespace)
print(len(namespace["tests_in_sources"](sys.argv[2])))
PY
)"
[ "$n" = 5 ] && ok "shards: attributes and modifiers are understood (5 tests)" || bad "shards: parsed $n tests, want 5"
python3 -I -B "$here/test-shards.py" --matrix | python3 -I -B -c "import json,sys; m=json.load(sys.stdin)['include']; assert all(isinstance(x['count'],int) and x['count']>0 for x in m)" && ok "shards: every shard has a count" || bad "shards: counts"
# --- gate: retries of a job that never got a runner ---
chain() { # <want-rc> <mode> <a> <a-2> <a-3>
  local rc; MODE="$2" NEEDS="$(printf '{"a":{"result":"%s"},"a-2":{"result":"%s"},"a-3":{"result":"%s"}}' "$3" "$4" "$5")" \
    python3 -I -B "$here/ci-gate.py" --no-plan --heavy "a>a-2>a-3" >/dev/null 2>&1; rc=$?
  if { [ "$1" = 0 ] && [ $rc -eq 0 ]; } || { [ "$1" != 0 ] && [ $rc -ne 0 ]; }; then ok "gate chain ${*:2} -> $1"; else bad "gate chain ${*:2} (rc=$rc)"; fi
}
chain 0 full success skipped skipped
chain 0 full abandoned success skipped
chain 0 full abandoned abandoned success
chain 1 full abandoned abandoned abandoned
chain 1 full abandoned skipped skipped
chain 1 full abandoned failure success
chain 1 full abandoned success failure
for r in failure cancelled skipped missing; do chain 1 full "$r" success success; chain 1 full "$r" success skipped; done
chain 0 same-tree skipped skipped skipped
chain 1 same-tree abandoned success skipped
chain 1 release skipped success skipped
MODE=full NEEDS='{"a":{"result":"abandoned"}}' python3 -I -B "$here/ci-gate.py" --no-plan --heavy "a>a-2" >/dev/null 2>&1 && bad "gate chain: missing try passed" || ok "gate chain: a missing try fails"
MODE=full NEEDS='{"a":{"result":"success"}}' python3 -I -B "$here/ci-gate.py" --heavy a >/dev/null 2>&1 && bad "gate: no plan passed without --no-plan" || ok "gate: a missing plan still fails"

# --- missing-shards.py: only shards that never started are tried again ---
shards='{"include":[{"name":"one","args":"-x","count":2},{"name":"two","args":"-y","count":3}]}'
job() { printf '{"name":"%s","conclusion":%s,"steps":%s}' "$1" "$2" "$3"; }
missing() { # <want output, or "fail"> <label> <try> <total> <jobs>
  local out rc; printf '{"total_count":%s,"jobs":[%s]}' "$4" "$5" > "$t/jobs.json"
  out="$(SHARDS="$shards" TRY="$3" python3 -I -B "$here/missing-shards.py" "$t/jobs.json" 2>/dev/null)"; rc=$?
  if { [ "$1" = fail ] && [ $rc -ne 0 ] && [ -z "$out" ]; } || { [ $rc -eq 0 ] && [ "$out" = "$1" ]; }; then ok "missing shards: $2"; else bad "missing shards: $2 (rc=$rc: $out)"; fi
}
one="$(job 'Tests one (macOS)' '"success"' '[{}]')"; lost="$(job 'Tests two (macOS)' '"cancelled"' '[]')"
missing '{"include":[{"name":"two","args":"-y","count":3}]}' "the one without a runner, with its arguments and count" 1 2 "$one,$lost"
missing "$shards" "all of them" 1 2 "$(job 'Tests one (macOS)' '"cancelled"' '[]'),$lost"
missing '{"include":[{"name":"two","args":"-y","count":3}]}' "second try, by its own job names" 2 3 \
  "$(job 'Tests one (macOS, try 2)' '"success"' '[{}]'),$(job 'Tests two (macOS, try 2)' '"cancelled"' '[]'),$lost"
missing fail "a failed shard next to a missing one" 1 2 "$(job 'Tests one (macOS)' '"failure"' '[{}]'),$lost"
missing fail "a shard cancelled while it ran" 1 2 "$one,$(job 'Tests two (macOS)' '"cancelled"' '[{}]')"
missing fail "a cancelled shard without a list of steps" 1 2 "$one,{\"name\":\"Tests two (macOS)\",\"conclusion\":\"cancelled\"}"
missing fail "a shard still running" 1 2 "$(job 'Tests one (macOS)' null '[]'),$lost"
missing fail "a shard that is not listed" 1 1 "$lost"
missing fail "a shard listed twice" 1 3 "$one,$one,$lost"
missing fail "an incomplete job list" 1 120 "$one,$lost"
missing fail "nothing is missing" 1 2 "$one,$(job 'Tests two (macOS)' '"success"' '[{}]')"
for name in 'Tests ${{ matrix.name }} (macOS)' 'Tests ${{ matrix.name }} (macOS, try '{2..9}')'; do
  [ "$(grep -cxF "    name: $name" "$root/.github/workflows/ios.yml")" = 1 ] && ok "ios.yml has the job '$name'" || bad "missing-shards.py looks for '$name', not in ios.yml"
done
# Every retry waits for `abandoned` (or for missing-shards.py), and the gates always run.
retry_if() { # <workflow> <job> <condition>
  awk -v job="  $2:" '$0==job{on=1;next} on&&/^  [^ ]/{exit} on&&/^    if: /{print;exit}' "$root/.github/workflows/$1" | grep -qF "$3" \
    && ok "$1: $2 runs only if $3" || bad "$1: the condition of $2 is not $3"
}
# An even try (Intel, another pool) starts as soon as the odd one was `abandoned`. Before going back to the first pool, a pause that
# starts only if the even try was `abandoned`; the odd try starts only if the pause ended well.
tries() { # <workflow> <job>
  local odd even odds=("$2" "$2-3" "$2-5")
  for n in 2 4; do
    odd="${odds[$((n / 2 - 1))]}"; even="$2-$n"
    retry_if "$1" "$even" "{ !cancelled() && needs.$odd.result == 'abandoned' }"
    retry_if "$1" "$2-pause-$n" "{ !cancelled() && needs.$even.result == 'abandoned' }"
    retry_if "$1" "$2-$((n + 1))" "{ !cancelled() && needs.$2-pause-$n.result == 'success' }"
  done
}
tries ios.yml core-tests; tries ios.yml app-build; tries security.yml codeql
before=app-tests; list=missing-shards
for n in {2..9}; do
  retry_if ios.yml "$list" "{ !cancelled() && needs.$before.result == 'abandoned' }"
  retry_if ios.yml "app-tests-$n" "{ !cancelled() && needs.$list.result == 'success' }"
  grep -qxF "      TRY: \"$((n - 1))\"" "$root/.github/workflows/ios.yml" && ok "ios.yml: try $((n - 1)) lists its shards" || bad "ios.yml: no TRY $((n - 1))"
  before="app-tests-$n"; list="missing-shards-$n"
done
# The gates read every try: a try left out of the chain or of `needs` would leave a red check green, or a green one red.
grep -qF ",app-tests>app-tests-2>app-tests-3>app-tests-4>app-tests-5>app-tests-6>app-tests-7>app-tests-8>app-tests-9\"" "$root/.github/workflows/ios.yml" \
  && ok "ios.yml: the gate reads the nine tries of app-tests" || bad "ios.yml: gate chain of app-tests"
for job in core-tests app-build; do
  grep -qF "$job>$job-2>$job-3>$job-4>$job-5" "$root/.github/workflows/ios.yml" && ok "ios.yml: the gate reads the five tries of $job" || bad "ios.yml: gate chain of $job"
done
grep -qF "codeql>codeql-2>codeql-3>codeql-4>codeql-5" "$root/.github/workflows/security.yml" && ok "security.yml: the gate reads the five tries" || bad "security.yml: gate chain"
# Intel on the even tries, and only there; for the shards, macos-26.
for pair in ios.yml:core-tests ios.yml:app-build security.yml:codeql; do
  for n in "" -2 -3 -4 -5; do
    case "$n" in -2|-4) want=macos-15-intel ;; *) want=macos-15 ;; esac
    awk -v job="  ${pair#*:}$n:" '$0==job{on=1;next} on&&/^  [^ ]/{exit} on&&/^    runs-on: /{print;exit}' "$root/.github/workflows/${pair%%:*}" | grep -qxF "    runs-on: $want" \
      && ok "${pair%%:*}: ${pair#*:}$n runs on $want" || bad "${pair%%:*}: ${pair#*:}$n is not on $want"
  done
done
for n in "" -{2..9}; do
  case "$n" in -2|-4|-6|-8) want=macos-26 ;; *) want=macos-15 ;; esac
  awk -v job="  app-tests$n:" '$0==job{on=1;next} on&&/^  [^ ]/{exit} on&&/^    runs-on: /{print;exit}' "$root/.github/workflows/ios.yml" | grep -qxF "    runs-on: $want" \
    && ok "ios.yml: app-tests$n runs on $want" || bad "ios.yml: app-tests$n is not on $want"
done
# The hour's wait stands before a try on the first pool only (after the even tries).
grep -A1 -F "name: Wait an hour before going back to the first pool" "$root/.github/workflows/ios.yml" | grep -qxF "        if: contains(fromJSON('[\"2\",\"4\",\"6\",\"8\"]'), env.TRY)" \
  && ok "ios.yml: a try on the other pool starts at once" || bad "ios.yml: the wait between tries of the shards changed"
# check-universal-build.sh, with stand-ins for lipo and codesign (macOS only).
uni="$(mktemp -d)"; mkdir -p "$uni/bin" "$uni/p/Lingleaf.app" "$uni/p/UITests-Runner.app/PlugIns/UITests.xctest"
printf '#!/bin/sh\n[ "$1" = -archs ] && cat "$2"\n' > "$uni/bin/lipo"; printf '#!/bin/sh\n[ ! -e "$(eval echo \\${$#}).unsigned" ]\n' > "$uni/bin/codesign"; chmod +x "$uni/bin/"*
app="$uni/p/Lingleaf.app/Lingleaf"; xct="$uni/p/UITests-Runner.app/PlugIns/UITests.xctest/UITests"; run="$uni/p/UITests-Runner.app/UITests-Runner"
universal() { # <pass|fail> <name>
  if PATH="$uni/bin:$PATH" bash "$here/check-universal-build.sh" "$uni/p" >/dev/null 2>&1; then r=pass; else r=fail; fi
  [ "$r" = "$1" ] && ok "check-universal-build.sh: $2" || bad "check-universal-build.sh: $2 ($r)"
}
both() { for f in "$app" "$xct" "$run"; do echo "x86_64 arm64" > "$f"; done; rm -f "$app.unsigned"; }
both; universal pass "both architectures, signed"
echo "x86_64" > "$xct"; universal fail "a test bundle for Intel only"
both; echo "arm64" > "$app"; universal fail "an app for Apple Silicon only"
both; touch "$app.unsigned"; universal fail "an app without a signature"
both; echo "x86_64 arm64" > "$app.debug.dylib"; universal pass "the app's library for both"
echo "x86_64" > "$app.debug.dylib"; universal fail "the app's library for Intel only"; rm "$app.debug.dylib"
both; rm "$app"; universal fail "an app without its program"
rm -rf "$uni/p"/*; universal fail "no app at all"
rm -rf "$uni"
# settle-simulator.sh, with a stand-in for xcrun that takes as long (s) as each line of `times` says; "x" fails.
sim="$(mktemp -d)"; mkdir "$sim/bin"
cat > "$sim/bin/xcrun" <<'EOF'
#!/bin/sh
d="$(dirname "$0")/.."; echo "$*" >> "$d/calls"
[ "$2" = launch ] || exit 0
n="$(head -n 1 "$d/times")"; sed 1d "$d/times" > "$d/rest"; [ -s "$d/rest" ] && mv "$d/rest" "$d/times"
[ "$n" = x ] && { echo "::error::no $d"; exit 1; }
exec sleep "$n"
EOF
chmod +x "$sim/bin/xcrun"
settle() { # <launches wanted> <text wanted> <name> <times...>
  local want="$1" text="$2" name="$3" out rc n; shift 3; printf '%s\n' "$@" > "$sim/times"; : > "$sim/calls"
  out="$(PATH="$sim/bin:$PATH" QUICK_SECONDS=1 LIMIT_SECONDS=6 LAUNCH_SECONDS=3 PAUSE_SECONDS=0 bash "$here/settle-simulator.sh" ID 2>&1)"; rc=$?
  n="$(grep -c "simctl launch" "$sim/calls")"
  if grep "simctl launch" "$sim/calls" | grep -qv " com\.apple\.Preferences$"; then bad "settle-simulator.sh: $name: it opened another app"
  elif grep -qF "::error" <<< "$out"; then bad "settle-simulator.sh: $name: simctl's text reached the log as a command"
  elif [ $rc -eq 0 ] && grep -qF "$text" <<< "$out" && { [ "$want" = any ] || [ "$n" = "$want" ]; }; then ok "settle-simulator.sh: $name"
  else bad "settle-simulator.sh: $name (rc=$rc, $n launches: $out)"; fi
}
settle 2 "settled after" "two quick launches are enough" 0
settle 4 "settled after" "a slow launch starts the count again" 0 2.5 0 0
settle 3 "settled after" "a failed launch is not a quick one" x 0 0
settle 3 "s): error" "a failed launch says why" x 0 0
settle any "::warning::" "a launch that hangs is stopped, and it gives up with a warning" 30
rm -rf "$sim"
grep -A1 -F 'simctl bootstatus "$UDID" -b' "$root/.github/workflows/ios.yml" | grep -qF 'bash .github/scripts/settle-simulator.sh "$UDID"' \
  && ok "ios.yml: the tests wait for the simulator to settle" || bad "ios.yml: the tests start before the simulator settles"
retry_if ios.yml core "{ always() }"; retry_if ios.yml app "{ always() }"; retry_if security.yml codeql-gate "{ always() && "
# A full-history checkout without the filter downloads every old screenshot and runs into the job's time limit.
awk '/fetch-depth: 0/{n++; getline; if ($0 !~ /^ *filter: blob:none/) bad=1} END{exit !(n==2 && !bad)}' "$root/.github/workflows/ios.yml" \
  && ok "ios.yml: the full-history checkouts leave the file contents out" || bad "ios.yml: a full-history checkout downloads every file version"
exit $fail
