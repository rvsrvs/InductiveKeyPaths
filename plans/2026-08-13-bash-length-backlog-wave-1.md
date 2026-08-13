# Bash Length Backlog Wave 1

> **Release:** patch
> **Landed:** 0.4.28
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

Wave 1 of the bash 300/50 repair: classify the 29 length-bug scripts as READY or DEFER, then mechanically split only READY scripts (dedicated green command-complete suite) into a same-path driver plus sibling `lib/<stem>-lib.sh` helpers. Public CLIs, flags, exit codes, and stdout stay identical. Scripts that fail the READY bar are listed and left untouched for a later test-first wave.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| 300/50 gate | `check-bash-length.sh` + git-commit 7b + script-review + §5.11 | Unchanged |
| Length-bug paper trail | 29 open P3 `kind:bug` entries | READY bugs closed after a green split; DEFER bugs stay open |
| Oversized READY scripts | Still over cap | Driver + sibling `lib/<stem>-lib.sh` within 300/50 |
| Oversized DEFER scripts | Over cap, weak/broken/missing suite | Unmodified; Wave 2 |

### Unchanged behaviors

- All Swift public types, macros, and operators.
- Public bash entry-point paths, flags, exit codes, and stdout/stderr of every split script.
- `check-bash-length.sh` thresholds, git-commit Step 7b, script-review Step 1, coding-standards §5.11.
- `Package.swift` dependencies.

---

## Non-Goals

- Writing new test suites, or repairing a broken existing suite (including `plan-index.bats`).
- Wave 2 (test-first then split for DEFER scripts).
- Cross-script family extracts that shrink several `plan-*` files at once.
- Splitting one public CLI into two user-facing commands.
- Swift / SwiftLint work.
- Changing the 300/50 caps or the commit-gate wiring.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Thin suite marked READY, extract changes untested behavior | Med | Command-complete check against usage/header; re-classify before each split; fail-closed if bats go red |
| Sourcing/`BASH_SOURCE` extract breaks the driver | Med | Revert the extract, DEFER, leave bug open — do not fix-forward |
| Known-broken `plan-index.bats` treated as READY | Low | Suite-bug clause in the READY bar; Phase 2 is a skip if Phase 0 says DEFER |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated
- `-warnings-as-errors` on all targets — warnings are build failures
- No `Combine` — `async`/`await` only
- No force unwraps
- No `@escaping` closures outside macro targets (see `coding-standards`)
- Brew bash 5 only (`#!/opt/homebrew/bin/bash`); no Package.swift dependency changes
- No new public bash CLI; helpers sourced via `BASH_SOURCE` (not `git rev-parse` for own files)
- No grandfathering of 300/50; fail-closed on suite red or behavior change

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Wave packaging | 29 offenders; cannot safely split untested scripts | One plan all scripts / one plan per script / wave READY-first | READY-first wave; DEFER wait |
| D2 | READY bar | "Has a .bats" is not a safety net | Green-only / allow documented holes / include test-repair | Dedicated + green + command-complete + suite not bug-filed |
| D3 | Split style | Need 300/50 without breaking callers | Family extract / new public CLIs / `lib/<basename>/` dir | Flat sibling `lib/<stem>-lib.sh`; same public path |
| D4 | Phase order | READY set unknown until Phase 0 | Smallest-first / one remainder phase | Size-descending skippable phases |
| D5 | Fail-closed | Must not break working scripts | Fix-forward / rewrite tests | Suite red or behavior change → DEFER |

### D1 — Wave packaging

A single plan that force-splits all 29 files would touch scripts with no (or red) suites. One plan per script is 29 land cycles. Wave 1 only splits scripts that already have a dedicated green command-complete suite.

### D2 — READY bar

A sibling `.bats` that exists but fails (`plan-index.bats`) is not a harness. Command-complete is taken from the script usage/header, not from reading the implementation, so coverage is judged against the documented public surface.

### D3 — Split style

Call sites in skills and hooks name the current paths. Extracting functions into a **flat sibling** `lib/<stem>-lib.sh` (AIPrompts Scripter/Linter pattern; same as existing `.claude/scripts/lib/gitbug-store-lock.sh`) keeps those paths and the CLI contract. Do not create `lib/<basename>/` directories. If one lib exceeds 300 lines, add another focused `*-lib.sh` file. Family extracts and new CLIs change more than length.

### D4 — Phase order

Largest READY files are the ones most likely to be edited later and blocked by the gate. Size-descending gets the worst READY files first. Phase 0 may mark any of them DEFER; that phase then skips.

### D5 — Fail-closed

If the extract would require a behavior change, or the dedicated suite goes red, stop and leave the bug open. Rewriting tests to match a new contract is out of scope.

---

## Architectural Notes

Helpers live in the driver's sibling `lib/` directory as **flat** `*-lib.sh` files (not `lib/<basename>/` subdirectories). Shared `.claude/scripts/foo.sh` extracts to `.claude/scripts/lib/<stem>-lib.sh`. Skill-local `.claude/skills/<skill>/scripts/foo.sh` extracts to `.claude/skills/<skill>/scripts/lib/<stem>-lib.sh`. The driver remains the only public entry point. Source with `SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Preserve `SCRIPT_DIR` across `source` (a lib must not clobber the driver's directory). Libraries are source-only: no `set -e`; include an `_STEM_LIB_SOURCED` guard. Shared `.claude/scripts/` helpers must not locate themselves with `git rev-parse --show-toplevel`. Tests that source or fixture-copy libs must be updated to include every new `*-lib.sh`. Phase 0 inventory is the source of truth for READY/DEFER (see Phase 0 write path); split phases re-check the bar immediately before editing.

Scripts with no dedicated named suite never get a split phase in this plan (`wiki-forest-sync.sh`, `integration-test.sh`, `.claude/workflows/tests/run-tests.sh`, `score.sh`, and `session-interrupt-audit.sh` whose suite is not basename-matched).

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Classify 29 length bugs | phase-0 | Live audit + READY bar | Inventory table in CHANGELOG Phase 0 |
| Split READY scripts | phase-1–24 | Driver + lib extract or skip | Dedicated bats + `check-bash-length.sh` |
| Close READY bugs | each split phase | `issue-review` close | Bug closed only after green split |
| Leave DEFER unmodified | phase-0, 25 | Inventory; final diff vs Phase 0 | DEFER files unchanged |
| Docs / land | phase-25, phase-26 | CHANGELOG; commit | Plan-final commit, no tag |

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-0 | [x] complete |
| phase-1 | [x] complete |
| phase-2 | [x] complete |
| phase-3 | [x] complete |
| phase-4 | [x] complete |
| phase-5 | [x] complete |
| phase-6 | [x] complete |
| phase-7 | [x] complete |
| phase-8 | [x] complete |
| phase-9 | [x] complete |
| phase-10 | [x] complete |
| phase-11 | [x] complete |
| phase-12 | [x] complete |
| phase-13 | [x] complete |
| phase-14 | [x] complete |
| phase-15 | [x] complete |
| phase-16 | [x] complete |
| phase-17 | [x] complete |
| phase-18 | [x] complete |
| phase-19 | [x] complete |
| phase-20 | [x] complete |
| phase-21 | [x] complete |
| phase-22 | [x] complete |
| phase-23 | [x] complete |
| phase-24 | [x] complete |
| phase-25 | [x] complete |
| phase-26 | [x] complete |

---

## Phase `phase-0` — [x]

> **Depends on:** _none (root)_

### Goal

Produce a committed READY/DEFER inventory for all 29 bash-length bugs without splitting any script.

### Interfaces

- **Consumes:** `check-bash-length.sh` (no-args), the 29 open length bugs, each script's usage/header and dedicated `.bats` if any.
- **Produces:** inventory table in `CHANGELOG.md` (Phase 0 section): path, lines, worst function, suite, `@test` count, READY/DEFER, reason. Optional mirror: same table in the phase-0 git-bug comment via `plan-reimport.sh` then `plan-project.sh plan <id> --force`. Never hand-edit `plans/*.md`.

### Prerequisites

Working tree clean enough to commit the inventory; prior land of `2026-08-12-bash-and-swift-size-limit-enforcement` is on master.

> Judge: exempt — housekeeping / pre-flight.

### Steps

1. Run `/opt/homebrew/bin/bash .claude/scripts/check-bash-length.sh` (no args) and record every file- and function-length violation.
2. For each of the 29 length-bug paths, fill the inventory columns from the spec (suite path, `@test` count, READY bar).
3. Command-complete: list public subcommands and documented flags from the usage/header; require each to appear in at least one `@test`.
4. Suite-bug: if an open `kind:bug` says the suite is broken, mark DEFER (`suite-bug`).
5. Write the inventory table into `CHANGELOG.md` under this plan's Phase 0 heading (ordinary file; not a git-bug projection). Do **not** Edit/Write `plans/*.md` (`block-plan-file-edit.sh` denies it). To also show the table in the plan projection, append it to the phase-0 comment via `plan-reimport.sh --file plans/2026-08-13-bash-length-backlog-wave-1.md` after a legal store write, then `plan-project.sh plan <id> --force`. Do not edit any offender script. Commit `CHANGELOG.md` (and the regenerated projection if reimport was used).

### Checklist

- [x] Live audit recorded
- [x] All 29 bugs have a READY or DEFER row with a reason token in `CHANGELOG.md` Phase 0
- [x] `plans/*.md` was not hand-edited (projection only via reimport + `plan-project.sh` if mirrored)
- [x] No offender script modified
- [x] Working tree clean after the inventory commit
- [x] No annotated release tag created in this phase

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

### Goal

Mechanically extract oversized functions from `.claude/scripts/session-context-growth.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/scripts/session-context-growth.sh`; existing `.claude/scripts/tests/session-context-growth.bats`.
- **Produces:** same public path `.claude/scripts/session-context-growth.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-0 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/scripts/tests/session-context-growth.bats` exits 0 before and after. `check-bash-length.sh .claude/scripts/session-context-growth.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/scripts/session-context-growth.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/scripts/tests/session-context-growth.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/scripts/session-context-growth.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/scripts/tests/session-context-growth.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/scripts/tests/session-context-growth.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/session-context-growth.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

### Goal

Mechanically extract oversized functions from `.claude/skills/plan-archive/scripts/plan-index.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/skills/plan-archive/scripts/plan-index.sh`; existing `.claude/skills/plan-archive/tests/plan-index.bats`.
- **Produces:** same public path `.claude/skills/plan-archive/scripts/plan-index.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-1 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/skills/plan-archive/tests/plan-index.bats` exits 0 before and after. `check-bash-length.sh .claude/skills/plan-archive/scripts/plan-index.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/skills/plan-archive/scripts/plan-index.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/skills/plan-archive/tests/plan-index.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/skills/plan-archive/scripts/plan-index.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/skills/plan-archive/tests/plan-index.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/skills/plan-archive/tests/plan-index.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/skills/plan-archive/tests/plan-index.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

### Goal

Mechanically extract oversized functions from `.claude/scripts/plan-bug.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/scripts/plan-bug.sh`; existing `.claude/scripts/tests/plan-bug.bats`.
- **Produces:** same public path `.claude/scripts/plan-bug.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-2 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/scripts/tests/plan-bug.bats` exits 0 before and after. `check-bash-length.sh .claude/scripts/plan-bug.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/scripts/plan-bug.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/scripts/tests/plan-bug.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/scripts/plan-bug.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/scripts/tests/plan-bug.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/scripts/tests/plan-bug.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/plan-bug.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

### Goal

Mechanically extract oversized functions from `.claude/scripts/plan-project.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/scripts/plan-project.sh`; existing `.claude/scripts/tests/plan-project.bats`.
- **Produces:** same public path `.claude/scripts/plan-project.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-3 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/scripts/tests/plan-project.bats` exits 0 before and after. `check-bash-length.sh .claude/scripts/plan-project.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/scripts/plan-project.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/scripts/tests/plan-project.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/scripts/plan-project.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/scripts/tests/plan-project.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/scripts/tests/plan-project.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/plan-project.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

### Goal

Mechanically extract oversized functions from `.claude/scripts/plan-tag-on-merge.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/scripts/plan-tag-on-merge.sh`; existing `.claude/scripts/tests/plan-tag-on-merge.bats`.
- **Produces:** same public path `.claude/scripts/plan-tag-on-merge.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-4 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/scripts/tests/plan-tag-on-merge.bats` exits 0 before and after. `check-bash-length.sh .claude/scripts/plan-tag-on-merge.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/scripts/plan-tag-on-merge.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/scripts/tests/plan-tag-on-merge.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/scripts/plan-tag-on-merge.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/scripts/tests/plan-tag-on-merge.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/scripts/tests/plan-tag-on-merge.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/plan-tag-on-merge.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

### Goal

Mechanically extract oversized functions from `.claude/scripts/plan-import.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/scripts/plan-import.sh`; existing `.claude/scripts/tests/plan-import.bats`.
- **Produces:** same public path `.claude/scripts/plan-import.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-5 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/scripts/tests/plan-import.bats` exits 0 before and after. `check-bash-length.sh .claude/scripts/plan-import.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/scripts/plan-import.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/scripts/tests/plan-import.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/scripts/plan-import.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/scripts/tests/plan-import.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/scripts/tests/plan-import.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/plan-import.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-7` — [x]

> **Depends on:** phase-6

### Goal

Mechanically extract oversized functions from `.claude/scripts/bench-gitbug-cs.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/scripts/bench-gitbug-cs.sh`; existing `.claude/scripts/tests/bench-gitbug-cs.bats`.
- **Produces:** same public path `.claude/scripts/bench-gitbug-cs.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-6 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/scripts/tests/bench-gitbug-cs.bats` exits 0 before and after. `check-bash-length.sh .claude/scripts/bench-gitbug-cs.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/scripts/bench-gitbug-cs.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/scripts/tests/bench-gitbug-cs.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/scripts/bench-gitbug-cs.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/scripts/tests/bench-gitbug-cs.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/scripts/tests/bench-gitbug-cs.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/bench-gitbug-cs.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-8` — [x]

> **Depends on:** phase-7

### Goal

Mechanically extract oversized functions from `.claude/scripts/plan-reimport.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/scripts/plan-reimport.sh`; existing `.claude/scripts/tests/plan-reimport.bats`.
- **Produces:** same public path `.claude/scripts/plan-reimport.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-7 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/scripts/tests/plan-reimport.bats` exits 0 before and after. `check-bash-length.sh .claude/scripts/plan-reimport.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/scripts/plan-reimport.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/scripts/tests/plan-reimport.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/scripts/plan-reimport.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/scripts/tests/plan-reimport.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/scripts/tests/plan-reimport.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/plan-reimport.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-9` — [x]

> **Depends on:** phase-8

### Goal

Mechanically extract oversized functions from `.claude/scripts/plan-cutover.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/scripts/plan-cutover.sh`; existing `.claude/scripts/tests/plan-cutover.bats`.
- **Produces:** same public path `.claude/scripts/plan-cutover.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-8 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/scripts/tests/plan-cutover.bats` exits 0 before and after. `check-bash-length.sh .claude/scripts/plan-cutover.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/scripts/plan-cutover.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/scripts/tests/plan-cutover.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/scripts/plan-cutover.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/scripts/tests/plan-cutover.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/scripts/tests/plan-cutover.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/plan-cutover.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-10` — [x]

> **Depends on:** phase-9

### Goal

Mechanically extract oversized functions from `.claude/scripts/plan-migrate.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/scripts/plan-migrate.sh`; existing `.claude/scripts/tests/plan-migrate.bats`.
- **Produces:** same public path `.claude/scripts/plan-migrate.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-9 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/scripts/tests/plan-migrate.bats` exits 0 before and after. `check-bash-length.sh .claude/scripts/plan-migrate.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/scripts/plan-migrate.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/scripts/tests/plan-migrate.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/scripts/plan-migrate.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/scripts/tests/plan-migrate.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/scripts/tests/plan-migrate.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/plan-migrate.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-11` — [x]

> **Depends on:** phase-10

### Goal

Mechanically extract oversized functions from `.claude/skills/skill-review/scripts/skill-signals.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/skills/skill-review/scripts/skill-signals.sh`; existing `.claude/skills/skill-review/tests/skill-signals.bats`.
- **Produces:** same public path `.claude/skills/skill-review/scripts/skill-signals.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-10 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/skills/skill-review/tests/skill-signals.bats` exits 0 before and after. `check-bash-length.sh .claude/skills/skill-review/scripts/skill-signals.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/skills/skill-review/scripts/skill-signals.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/skills/skill-review/tests/skill-signals.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/skills/skill-review/scripts/skill-signals.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/skills/skill-review/tests/skill-signals.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/skills/skill-review/tests/skill-signals.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/skills/skill-review/tests/skill-signals.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-12` — [x]

> **Depends on:** phase-11

### Goal

Mechanically extract oversized functions from `.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh`; existing `.claude/skills/gh-pr-merge/tests/plan-final-tag.bats`.
- **Produces:** same public path `.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-11 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/skills/gh-pr-merge/tests/plan-final-tag.bats` exits 0 before and after. `check-bash-length.sh .claude/skills/gh-pr-merge/scripts/plan-final-tag.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/skills/gh-pr-merge/tests/plan-final-tag.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/skills/gh-pr-merge/scripts/plan-final-tag.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/skills/gh-pr-merge/tests/plan-final-tag.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/skills/gh-pr-merge/tests/plan-final-tag.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/skills/gh-pr-merge/tests/plan-final-tag.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-13` — [x]

> **Depends on:** phase-12

### Goal

Mechanically extract oversized functions from `.claude/skills/portable-pack/scripts/deploy.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/skills/portable-pack/scripts/deploy.sh`; existing `.claude/skills/portable-pack/tests/deploy.bats`.
- **Produces:** same public path `.claude/skills/portable-pack/scripts/deploy.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-12 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/skills/portable-pack/tests/deploy.bats` exits 0 before and after. `check-bash-length.sh .claude/skills/portable-pack/scripts/deploy.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/skills/portable-pack/scripts/deploy.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/skills/portable-pack/tests/deploy.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/skills/portable-pack/scripts/deploy.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/skills/portable-pack/tests/deploy.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/skills/portable-pack/tests/deploy.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/skills/portable-pack/tests/deploy.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-14` — [x]

> **Depends on:** phase-13

### Goal

Mechanically extract oversized functions from `.claude/skills/skill-review/scripts/check-portability.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/skills/skill-review/scripts/check-portability.sh`; existing `.claude/skills/skill-review/tests/check-portability.bats`.
- **Produces:** same public path `.claude/skills/skill-review/scripts/check-portability.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-13 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/skills/skill-review/tests/check-portability.bats` exits 0 before and after. `check-bash-length.sh .claude/skills/skill-review/scripts/check-portability.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/skills/skill-review/scripts/check-portability.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/skills/skill-review/tests/check-portability.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/skills/skill-review/scripts/check-portability.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/skills/skill-review/tests/check-portability.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/skills/skill-review/tests/check-portability.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/skills/skill-review/tests/check-portability.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-15` — [x]

> **Depends on:** phase-14

### Goal

Mechanically extract oversized functions from `.claude/scripts/session-subagent-audit.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/scripts/session-subagent-audit.sh`; existing `.claude/scripts/tests/session-subagent-audit.bats`.
- **Produces:** same public path `.claude/scripts/session-subagent-audit.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-14 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/scripts/tests/session-subagent-audit.bats` exits 0 before and after. `check-bash-length.sh .claude/scripts/session-subagent-audit.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/scripts/session-subagent-audit.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/scripts/tests/session-subagent-audit.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/scripts/session-subagent-audit.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/scripts/tests/session-subagent-audit.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/scripts/tests/session-subagent-audit.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/session-subagent-audit.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-16` — [x]

> **Depends on:** phase-15

### Goal

Mechanically extract oversized functions from `.claude/scripts/plan-labels.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/scripts/plan-labels.sh`; existing `.claude/scripts/tests/plan-labels.bats`.
- **Produces:** same public path `.claude/scripts/plan-labels.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-15 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/scripts/tests/plan-labels.bats` exits 0 before and after. `check-bash-length.sh .claude/scripts/plan-labels.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/scripts/plan-labels.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/scripts/tests/plan-labels.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/scripts/plan-labels.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/scripts/tests/plan-labels.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/scripts/tests/plan-labels.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/plan-labels.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-17` — [x]

> **Depends on:** phase-16

### Goal

Mechanically extract oversized functions from `.claude/scripts/build-executable-index.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/scripts/build-executable-index.sh`; existing `.claude/scripts/tests/build-executable-index.bats`.
- **Produces:** same public path `.claude/scripts/build-executable-index.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-16 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/scripts/tests/build-executable-index.bats` exits 0 before and after. `check-bash-length.sh .claude/scripts/build-executable-index.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/scripts/build-executable-index.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/scripts/tests/build-executable-index.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/scripts/build-executable-index.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/scripts/tests/build-executable-index.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/scripts/tests/build-executable-index.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/build-executable-index.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-18` — [x]

> **Depends on:** phase-17

### Goal

Mechanically extract oversized functions from `.claude/scripts/plan-bug-backfill-close.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/scripts/plan-bug-backfill-close.sh`; existing `.claude/scripts/tests/plan-bug-backfill-close.bats`.
- **Produces:** same public path `.claude/scripts/plan-bug-backfill-close.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-17 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/scripts/tests/plan-bug-backfill-close.bats` exits 0 before and after. `check-bash-length.sh .claude/scripts/plan-bug-backfill-close.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/scripts/plan-bug-backfill-close.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/scripts/tests/plan-bug-backfill-close.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/scripts/plan-bug-backfill-close.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/scripts/tests/plan-bug-backfill-close.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/scripts/tests/plan-bug-backfill-close.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/plan-bug-backfill-close.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-19` — [x]

> **Depends on:** phase-18

### Goal

Mechanically extract oversized functions from `.claude/scripts/check-doc-links.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/scripts/check-doc-links.sh`; existing `.claude/scripts/tests/check-doc-links.bats`.
- **Produces:** same public path `.claude/scripts/check-doc-links.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-18 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/scripts/tests/check-doc-links.bats` exits 0 before and after. `check-bash-length.sh .claude/scripts/check-doc-links.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/scripts/check-doc-links.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/scripts/tests/check-doc-links.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/scripts/check-doc-links.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/scripts/tests/check-doc-links.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/scripts/tests/check-doc-links.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/check-doc-links.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-20` — [x]

> **Depends on:** phase-19

### Goal

Mechanically extract oversized functions from `.claude/scripts/plan-phase-comment-integrity-sweep.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/scripts/plan-phase-comment-integrity-sweep.sh`; existing `.claude/scripts/tests/plan-phase-comment-integrity-sweep.bats`.
- **Produces:** same public path `.claude/scripts/plan-phase-comment-integrity-sweep.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-19 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/scripts/tests/plan-phase-comment-integrity-sweep.bats` exits 0 before and after. `check-bash-length.sh .claude/scripts/plan-phase-comment-integrity-sweep.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/scripts/plan-phase-comment-integrity-sweep.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/scripts/tests/plan-phase-comment-integrity-sweep.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/scripts/plan-phase-comment-integrity-sweep.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/scripts/tests/plan-phase-comment-integrity-sweep.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/scripts/tests/plan-phase-comment-integrity-sweep.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/plan-phase-comment-integrity-sweep.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-21` — [x]

> **Depends on:** phase-20

### Goal

Mechanically extract oversized functions from `.claude/scripts/plan-bug-enumerate.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/scripts/plan-bug-enumerate.sh`; existing `.claude/scripts/tests/plan-bug-enumerate.bats`.
- **Produces:** same public path `.claude/scripts/plan-bug-enumerate.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-20 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/scripts/tests/plan-bug-enumerate.bats` exits 0 before and after. `check-bash-length.sh .claude/scripts/plan-bug-enumerate.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/scripts/plan-bug-enumerate.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/scripts/tests/plan-bug-enumerate.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/scripts/plan-bug-enumerate.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/scripts/tests/plan-bug-enumerate.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/scripts/tests/plan-bug-enumerate.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/plan-bug-enumerate.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-22` — [x]

> **Depends on:** phase-21

### Goal

Mechanically extract oversized functions from `.claude/skills/wiki-maintenance/scripts/dual-target-wikilinks.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/skills/wiki-maintenance/scripts/dual-target-wikilinks.sh`; existing `.claude/skills/wiki-maintenance/tests/dual-target-wikilinks.bats`.
- **Produces:** same public path `.claude/skills/wiki-maintenance/scripts/dual-target-wikilinks.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-21 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/skills/wiki-maintenance/tests/dual-target-wikilinks.bats` exits 0 before and after. `check-bash-length.sh .claude/skills/wiki-maintenance/scripts/dual-target-wikilinks.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/skills/wiki-maintenance/scripts/dual-target-wikilinks.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/skills/wiki-maintenance/tests/dual-target-wikilinks.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/skills/wiki-maintenance/scripts/dual-target-wikilinks.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/skills/wiki-maintenance/tests/dual-target-wikilinks.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/skills/wiki-maintenance/tests/dual-target-wikilinks.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/skills/wiki-maintenance/tests/dual-target-wikilinks.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-23` — [x]

> **Depends on:** phase-22

### Goal

Mechanically extract oversized functions from `.claude/skills/coding-standards/scripts/sweep-references-citations.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/skills/coding-standards/scripts/sweep-references-citations.sh`; existing `.claude/skills/coding-standards/tests/sweep-references-citations.bats`.
- **Produces:** same public path `.claude/skills/coding-standards/scripts/sweep-references-citations.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-22 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/skills/coding-standards/tests/sweep-references-citations.bats` exits 0 before and after. `check-bash-length.sh .claude/skills/coding-standards/scripts/sweep-references-citations.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/skills/coding-standards/scripts/sweep-references-citations.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/skills/coding-standards/tests/sweep-references-citations.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/skills/coding-standards/scripts/sweep-references-citations.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/skills/coding-standards/tests/sweep-references-citations.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/skills/coding-standards/tests/sweep-references-citations.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/skills/coding-standards/tests/sweep-references-citations.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-24` — [x]

> **Depends on:** phase-23

### Goal

Mechanically extract oversized functions from `.claude/scripts/check-agents-claude-sync.sh` into sibling `lib/<stem>-lib.sh` helpers so the driver and helpers are within the 300/50 caps, or skip if Phase 0 classified the driver DEFER.

### Interfaces

- **Consumes:** Phase 0 READY/DEFER row for `.claude/scripts/check-agents-claude-sync.sh`; existing `.claude/scripts/tests/check-agents-claude-sync.bats`.
- **Produces:** same public path `.claude/scripts/check-agents-claude-sync.sh` (unchanged CLI); optional sibling `lib/<stem>-lib.sh` helpers; closed length-bug only on a successful READY split.

### Prerequisites

Phase phase-23 checklist all `[x]`.

### Judge

- If Phase 0 row is DEFER: skip — no RED/GREEN. Record skip in the checklist.
- If READY: `.claude/scripts/tests/check-agents-claude-sync.bats` exits 0 before and after. `check-bash-length.sh .claude/scripts/check-agents-claude-sync.sh` fails before the extract (RED) and `check-bash-length.sh` on the driver plus every new helper exits 0 after (GREEN).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after, except on an explicit DEFER skip.

### Steps

1. Read the Phase 0 inventory row for `.claude/scripts/check-agents-claude-sync.sh`. If DEFER, write a skip note, mark the checklist skip items, and stop — do not edit the script.
2. Re-apply the READY bar (dedicated suite, green, command-complete, suite not bug-filed). If it now fails, reclassify DEFER and stop.
3. Confirm `.claude/scripts/tests/check-agents-claude-sync.bats` exits 0.
4. Confirm `check-bash-length.sh .claude/scripts/check-agents-claude-sync.sh` is non-zero (still oversized).
5. Move oversized functions into a flat sibling `lib/<stem>-lib.sh` (same `scripts/lib/` as existing helpers; not `lib/<basename>/`). Source with `SCRIPT_DIR` from `BASH_SOURCE` then `source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libs: no `set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Update every test that sources or fixture-copies libs. Do not change flags, exit codes, or stdout. Do not add a new public CLI.
6. Re-run `.claude/scripts/tests/check-agents-claude-sync.bats`. If red, revert the extract, reclassify DEFER, leave the bug open, and stop.
7. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
8. Close the driver's bash-length `kind:bug`.
9. CHANGELOG entry for this phase.

### Checklist

- [x] DEFER skip recorded, or READY split completed
- [x] On READY: `.claude/scripts/tests/check-agents-claude-sync.bats` still exits 0
- [x] On READY: `check-bash-length.sh` clean on driver and helpers
- [x] On READY: corresponding length bug closed; on DEFER/fail-closed: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/check-agents-claude-sync.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-25` — [x]

> **Depends on:** phase-24

**Title:** Exports, Docs, CHANGELOG

### Goal

Confirm the Wave-1 contract in docs: CHANGELOG complete, DEFER files unmodified vs Phase 0, no new public CLI.

### Prerequisites

Phase phase-24 checklist all `[x]`.

> Judge: exempt — documentation and export phase.

### Steps

1. Re-run `check-bash-length.sh` on every file this plan touched (drivers + new helpers). Must be clean.
2. Diff every Phase 0 DEFER script against the Phase 0 tree — must be unmodified.
3. Confirm every DEFER length bug is still open; every successful READY split bug is closed.
4. Confirm no new public Swift symbols (so DocC on new symbols is N/A). Do not edit Vision.md, skills, or CLAUDE.md unless a helper was mistakenly listed as a public entry (remove that listing).
5. If CLAUDE.md or any skill was touched, run `/context-review` and resolve every Must-fix; otherwise record N/A on the `/context-review` checklist line.
6. Ensure CHANGELOG has an entry for Phase 0, each executed split, and skips summarized.
7. Update the Evolution series progress table in CHANGELOG.md if a tooling row applies; otherwise record N/A.

### Checklist

- [x] Touched-set `check-bash-length.sh` clean
- [x] DEFER scripts unmodified vs Phase 0
- [x] DEFER bugs still open; READY-split bugs closed
- [x] All new public symbols have DocC comments — N/A: no new public Swift symbols
- [x] CLAUDE.md key-reference/overview update — N/A unless CLAUDE.md was edited
- [x] `/context-review` run; all Must-fix items resolved — or N/A if CLAUDE.md and skills were not touched
- [x] Stale skill references removed from CLAUDE.md — N/A unless CLAUDE.md was edited
- [x] Vision.md reflects current API — N/A: no optic API change (Vision.md unchanged)
- [x] New skills created — N/A: no new skills
- [x] Evolution/progress table updated if applicable — or N/A if no Evolution-series row applies
- [x] CHANGELOG entries complete
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on any remaining dirty `.sh`; Must-fix fixed
- [x] `code-review` skill (low effort) run; violations fixed — N/A: no Swift in this phase

---

## Phase `phase-26` — [x]

> **Depends on:** phase-25

**Title:** Commit & Tag

### Goal

Create the plan-final commit on the feature branch. The annotated release tag is not created here — it is computed at land from the header `Release:` kind and origin's max tag.

### Prerequisites

Phase phase-25 checklist all `[x]`.

> Judge: exempt — commit-and-tag phase has no testable unit.

### Steps

1. `git status` — confirm working tree is clean (or only intentional final files).
2. Stage any files not yet committed.
3. Commit with message naming the plan label, not an invented version:

   ```text
   Plan 2026-08-13-bash-length-backlog-wave-1 · Phase 26 — Commit & Tag

   Wave 1 classified the bash-length backlog and split READY scripts only.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on the feature branch for the release.

### Checklist

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---

## Open Questions

none
