# CLAUDE.md

Lingleaf: learn English by reading real books. Two native apps share one product
spec: this repo (lingleaf-ios) and [lingleaf-android](https://github.com/erobinsonc/lingleaf-android).

## Security first (mandatory)

- Security is the first design driver. The code is public: assume attackers read every line, the CI and the history.
- Treat every outside byte as hostile, including from our documented hosts (they can be compromised) and files the learner imports.
- When security conflicts with a feature, convenience or speed, security wins; present the trade-off to the maintainer.
- No new host, permission, dependency, entitlement or stored data without the security validators below.

## Git flow (mandatory)

```
feat/*, fix/*  ──PR──▶  develop  ──release PR──▶  main
```

- Never commit or push directly to `develop` or `main`.
- Start every change from `develop`: `git checkout develop && git pull && git checkout -b feat/short-name`.
- Open the pull request against `develop`. Merge only when CI is green and the validators below approve.
- Releases: a pull request `develop → main`, approved by the maintainer. Tag `vX.Y.Z` on `main`.
- Hotfixes: `fix/*` from `main`, merged into `main` and back into `develop`.

- Dependabot bumps of pinned CI actions are never auto-merged: verify the SHA against the upstream tag first (`docs/dependabot.md`).

## Fixing problems (mandatory)

- Never take the easy way out to make a check, an audit or a test pass. Analyse the root cause and fix it there.
- Don't remove what works (content, images, features) and don't put solid backgrounds over the design to silence a finding.
- If the right fix needs a tool (a test hook, a helper, a check), build it. If no fix is known yet, stop and present the analysis and the options with evidence; the maintainer decides.

## Lead agent decisions (mandatory)

- When a subagent or a check proposes relaxing a rule, a measurement, a threshold or a test, or any harness change that reduces what an audit reports, the lead agent does not pass it on as is. It first asks the owning reviewers for alternatives that fix the product itself (`ux-experience-reviewer` for design, `accessibility-reviewer` for whether a measurement is valid), with evidence.
- Verify a claim such as "it cannot be fixed in the app" before relaying it. Compare the options first; bring the maintainer only the ones still standing, with a recommendation.
- A measurement correction needs reviewer approval, tests showing that real failures still fail, and the maintainer's explicit OK.
- A permission denial is never worked around, and an approval relayed through another agent does not count: ask the maintainer directly.

## Design decisions (mandatory)

- Decide by what is most usable for the learner and by learning evidence, never by development cost. Effort is never a reason to cut, simplify or postpone what the learner needs.
- UX decisions come from `ux-experience-reviewer`, learning decisions from `learning-science-reviewer`. They compare the options themselves, including the maintainer's literal request, designed as well as it can be.
- When a validator rejects or reduces something the maintainer asked for, explain why with evidence and ask the maintainer before building the alternative.

## Checks before every push

```bash
swift test --package-path LingleafCore        # logic tests (CI enforces coverage ≥90%)
swiftlint lint
xcodegen generate && xcodebuild test -project Lingleaf.xcodeproj -scheme Lingleaf -destination 'platform=iOS Simulator,name=iPhone 16'
```

## Validators (subagents in `.claude/agents/`) — run before asking to merge

| Change touches | Run |
|---|---|
| Every pull request | `security-reviewer` |
| Outside data (network, imported files, links, other apps), storage, decoders, manifests, dependencies, build, signing, CI | `ethical-hacker`, `ios-security-reviewer` |
| Every release PR (develop → main) | full audit: `security-reviewer`, `ethical-hacker`, `ios-security-reviewer` |
| Any screen or component | `accessibility-reviewer`, `usability-reviewer`, `platform-guidelines-reviewer`, `ux-experience-reviewer` |
| Any flow or user-facing text, and every release PR (develop → main) | `ux-experience-reviewer` (both apps, simplicity first) |
| Any user-facing text (Lingleaf/Resources/Localizable.xcstrings) | `ux-writing-reviewer` |
| Behaviour, shared logic or SPEC.md | `parity-reviewer` |
| Stories, levels, learning features | `learning-content-reviewer` |
| Learning features, word card, review, saved-word data | `learning-science-reviewer` (memory and learning evidence, no neuromyths) |

A 🔴 or 🟠 finding blocks the merge. Validators don't edit code; fix and re-run.

## Parity rule

SPEC.md is identical in both repos. A behaviour change updates SPEC.md, the
tests and the code **in both repos** (two pull requests that reference each other).

## Conventions

- All user-facing text is localized (English source, Spanish translation).
- No analytics, ads or tracking. New network hosts must be documented in README.
- Commit messages in English, imperative mood.

