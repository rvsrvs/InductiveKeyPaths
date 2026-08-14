# Bash Length Backlog Wave 2

> **Release:** patch
> **Landed:** 0.4.30
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

Wave 2 of the bash 300/50 repair: live-re-audit the 14 Wave-1 DEFER scripts, then
for each of the 12 non-runner in-scope scripts write or repair a dedicated green
command-complete basename-matched suite (production script frozen) and only then
apply the Wave-1 mechanical extract into a same-path driver plus sibling
`lib/<stem>-lib.sh`. Public CLIs, flags, exit codes, and stdout stay identical.
Test runners stay out for Wave 3.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| 300/50 gate | `check-bash-length.sh` + git-commit 7b + script-review + §5.11 | Unchanged |
| READY scripts from Wave 1 | Driver + `lib/<stem>-lib.sh` within 300/50; length bugs closed | Unchanged |
| 12 non-runner DEFER scripts | Over cap; weak/broken/missing suite | READY suite, then extract; length bug closed on success |
| Test-runner DEFER scripts | Over cap; `is-a-test-runner` | Unmodified; Wave 3 |
| `extract-unsafe` leftovers | n/a | Length bug stays open; Wave 3 |

### Unchanged behaviors

- All Swift public types, macros, and operators.
- Public bash entry-point paths, flags, exit codes, and stdout/stderr of every split script.
- `check-bash-length.sh` thresholds, git-commit Step 7b, script-review Step 1, coding-standards §5.11.
- `Package.swift` dependencies.
- Wave-1 READY bar (dedicated + green + command-complete from usage/header + suite not bug-filed).

---

## Non-Goals

- Meta-suites or splits for `.claude/workflows/tests/run-tests.sh` and
  `.claude/skills/project-create/scripts/integration-test.sh` (Wave 3).
- Absorbing new 300/50 offenders found in Phase 0 (inventory only).
- Changing the 300/50 caps, git-commit Step 7b, or §5.11.
- Cross-script family extracts.
- Splitting one public CLI into two user-facing commands.
- Swift / SwiftLint work.
- Softening READY (no documented-hole splits).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `plan-index.bats` rewrite is large (`465b197`) | High | Stay in the test phase until READY. Production `plan-index.sh` stays frozen until the split phase. |
| Extract breaks `BASH_SOURCE` / `SCRIPT_DIR` | Med | Revert the extract, record `extract-unsafe`, leave the length bug open. Do not fix-forward. |
| Header "documentation" used to shrink the CLI | Med | Header may only describe flags that already exist; no flag removal. |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated
- `-warnings-as-errors` on all targets — warnings are build failures
- No `Combine` — `async`/`await` only
- No force unwraps
- No `@escaping` closures outside macro targets (see `coding-standards`)
- Brew bash 5 only (`#!/opt/homebrew/bin/bash`); no Package.swift dependency changes
- No new public bash CLI; helpers sourced via `BASH_SOURCE` (not `git rev-parse` for own files)
- No grandfathering of 300/50
- Test phase: keep iterating until READY; production `.sh` frozen
- Split phase: fail-closed revert (`extract-unsafe`); do not rewrite tests to match a new contract

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Wave packaging | 14 DEFER leftovers; Wave-1 follow-on was test-then-split | Tests-only wave / easy-DEFER only / all 14 including runners / test-then-split for 12 | Test-then-split for 12 non-runners |
| D2 | READY bar | Coverage must match documented CLI | Soften for holes / Wave-1 D2 unchanged | Wave-1 D2 unchanged |
| D3 | Split style | Call sites name current paths | Family extract / new CLIs / `lib/<basename>/` | Flat sibling `lib/<stem>-lib.sh` |
| D4 | Phase order | 12 scripts, test then extract | All tests then all splits / one phase per script / size-descending pairs | Two phases per script, size-descending |
| D5 | Fail-closed | Missing suite vs unsafe extract | Skip tests / keep iterating both / asymmetric | Test: keep iterating. Split: revert `extract-unsafe` |
| D6 | Runners | Meta-suite vs weaken D2 | Meta-suite this wave / exempt from READY / leave out | `runner-out` → Wave 3 |
| D7 | Phase 0 | Suites may have been patched since Wave 1 | Frozen Wave-1 list / live re-audit + absorb new / live re-audit no absorb | Live re-audit; `now-READY` skips test phase only; new hits not absorbed |

### D1 — Wave packaging

A tests-only wave would leave the gate blocking the same 12 files. Including
the two test runners would force a meta-suite design this plan does not have.
Test-then-split for the 12 non-runners matches the Wave-1 follow-on.

### D2 — READY bar

Command-complete is taken from the script usage/header, not from reading the
implementation. A sibling `.bats` that exists but fails or is bug-filed is not
a harness.

### D3 — Split style

Call sites in skills and hooks name the current paths. Extracting functions
into a flat sibling `lib/<stem>-lib.sh` keeps those paths and the CLI
contract. Do not create `lib/<basename>/` directories. If one lib exceeds 300
lines, add another focused `*-lib.sh`.

### D4 — Phase order

Largest files are the worst gate-blockers. Two phases per script lets a red
suite and a split stay in separate commits. Phase 0 may re-order pairs by live
line count.

### D5 — Asymmetric fail-closed

A missing or red suite is solvable test debt; the test phase stays on it. An
extract that changes behavior is not solvable inside a length plan; revert and
leave the bug open.

### D6 — Runners

A basename-matched bats that drives a test runner is a meta-suite. That design
is deferred rather than weakening D2 for two files.

### D7 — Live re-audit

Suites may have been patched since 2026-08-13. Re-running the bar avoids a
wasted test phase. Absorbing new offenders would make the plan size unknown.

---

## Architectural Notes

Helpers live in the driver's sibling `lib/` directory as flat `*-lib.sh` files
(not `lib/<basename>/` subdirectories). Shared `.claude/scripts/foo.sh`
extracts to `.claude/scripts/lib/<stem>-lib.sh`. Skill-local
`.claude/skills/<skill>/scripts/foo.sh` extracts to
`.claude/skills/<skill>/scripts/lib/<stem>-lib.sh`. The driver remains the
only public entry point. Source with
`SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"` then
`source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Preserve `SCRIPT_DIR` across
`source`. Libraries are source-only: no `set -e`; include an
`_STEM_LIB_SOURCED` guard. Shared `.claude/scripts/` helpers must not locate
themselves with `git rev-parse --show-toplevel`. Tests that source or
fixture-copy libs must be updated to include every new `*-lib.sh`.

A test phase may not edit the production `.sh` except to document flags that
already exist in the header. Do not rename
`test-session-interrupt-audit.bats`; add `session-interrupt-audit.bats`.
Phase 0 inventory in `CHANGELOG.md` is the source of truth; never hand-edit
`plans/*.md` after import.

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Classify 14 Wave-1 DEFER rows | phase-0 | Live audit | Inventory table in CHANGELOG Phase 0 |
| READY suites | odd phases 1–23 | Write/repair bats | Dedicated bats exits 0; command-complete |
| Close `465b197` | phase-3 | Rewrite `plan-index.bats` | Suite green; suite-bug closed |
| Split in-scope scripts | even phases 2–24 | Driver + lib extract | Dedicated bats + `check-bash-length.sh` |
| Close length bugs | each successful split | `issue-review` close | Bug closed only after green split |
| Leave runners unmodified | phase-0, 25 | Inventory; final diff | Runners unchanged |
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

Produce a committed live re-audit of the 14 Wave-1 DEFER length bugs without
editing any production script or suite.

### Interfaces

- **Consumes:** `check-bash-length.sh` (no-args), the 14 open Wave-1 DEFER
  length bugs, each script's usage/header and dedicated `.bats` if any.
- **Produces:** inventory table in `CHANGELOG.md` (Phase 0 section): path,
  lines, worst function, suite, `@test` count, class
  (`in-scope` / `now-READY` / `runner-out` / `out-of-scope`), reason token.

### Prerequisites

Working tree clean enough to commit the inventory; Wave 1 land `0.4.28` is on
master.

> Judge: exempt — housekeeping / pre-flight.

### Steps

1. Run `/opt/homebrew/bin/bash .claude/scripts/check-bash-length.sh` (no args)
   and record every file- and function-length violation.
2. For each of the 14 Wave-1 DEFER paths, fill the inventory columns from the
   spec. Classify `runner-out` for the two test runners. Classify `now-READY`
   if the Wave-1 READY bar already holds. Classify `out-of-scope` for any
   _new_ 300/50 hit not in the 14 (list it; do not add a phase pair).
3. Command-complete: list public subcommands and documented flags from the
   usage/header; require each to appear in at least one `@test` for
   `now-READY`.
4. Write the inventory table into `CHANGELOG.md` under this plan's Phase 0
   heading. Do **not** Edit/Write `plans/*.md`. Do not edit any offender
   script or suite. Commit `CHANGELOG.md`.
5. If live line counts reorder the 12 in-scope scripts, record the new
   size-descending pair order in the CHANGELOG Phase 0 notes (phases stay
   numbered; the implementer follows the live order when choosing which
   script a numbered pair refers to only if Phase 0 explicitly remaps — otherwise
   use the phase list below).

### Checklist

- [x] Live audit recorded
- [x] All 14 Wave-1 DEFER bugs have a class and reason token in `CHANGELOG.md` Phase 0
- [x] `plans/*.md` was not hand-edited
- [x] No offender script or suite modified
- [x] Working tree clean after the inventory commit
- [x] No annotated release tag created in this phase

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

### Goal

Bring `.claude/scripts/tests/session-context-growth.bats` to the Wave-1 READY
bar without editing `.claude/scripts/session-context-growth.sh`, or record a
`now-READY` skip.

### Interfaces

- **Consumes:** Phase 0 row for `.claude/scripts/session-context-growth.sh`;
  existing `.claude/scripts/tests/session-context-growth.bats`.
- **Produces:** READY dedicated suite (or skip note). Production script unchanged.

### Prerequisites

Phase 0 checklist all `[x]`.

### Judge

- If Phase 0 class is `now-READY`: skip — no RED/GREEN.
- Else: dedicated suite exits 0 and is command-complete after this phase.
  Production `.sh` is byte-identical to Phase 0 except an allowed header
  that only documents flags that already exist.

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on an explicit `now-READY` skip. Keep iterating until READY.

### Steps

1. Read the Phase 0 row. If `now-READY`, write a skip note and stop.
2. If `runner-out` or `out-of-scope`, stop — this pair is not for that class.
3. Apply the class work (`coverage-hole`: add `@test`s for missing usage-line
   flags). Do not edit the production `.sh` except to document existing flags.
4. Keep iterating until the READY bar holds.
5. CHANGELOG entry for this phase.

### Checklist

- [x] `now-READY` skip recorded, or suite meets the READY bar
- [x] Production `.sh` not behavior-changed
- [x] Verified by — `.claude/scripts/tests/session-context-growth.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`, or N/A if none

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

### Goal

Extract oversized functions from `.claude/scripts/session-context-growth.sh`
into sibling `lib/<stem>-lib.sh` helpers so driver and helpers are within
300/50, or revert as `extract-unsafe`.

### Interfaces

- **Consumes:** Phase 1 READY suite; `.claude/scripts/session-context-growth.sh`.
- **Produces:** same public path (unchanged CLI); optional
  `.claude/scripts/lib/session-context-growth-lib.sh`; closed length-bug only
  on a successful split.

### Prerequisites

Phase 1 checklist all `[x]`.

### Judge

- Dedicated bats exits 0 before and after.
- `check-bash-length.sh` on the driver fails before the extract (RED) and
  exits 0 on the driver plus every new helper after (GREEN), unless the
  extract is reverted as `extract-unsafe`.

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on `extract-unsafe`.

### Steps

1. Re-apply the READY bar. If it failed, return to Phase 1 work — do not split.
2. Confirm the dedicated bats exits 0 and `check-bash-length.sh` on the driver
   is non-zero.
3. Move oversized functions into a flat sibling `lib/<stem>-lib.sh`. Source
   with `SCRIPT_DIR` from `BASH_SOURCE`. Libs: no `set -e`; `_STEM_LIB_SOURCED`
   guard; do not clobber `SCRIPT_DIR`. Update tests that source or
   fixture-copy libs. Do not change flags, exit codes, or stdout.
4. Re-run the dedicated bats. If red, revert the extract, record
   `extract-unsafe`, leave the length bug open, and stop.
5. Run `check-bash-length.sh` on the driver and every new helper. Must exit 0.
6. Close the driver's bash-length `kind:bug`.
7. CHANGELOG entry for this phase.

### Checklist

- [x] Split completed, or `extract-unsafe` recorded and extract reverted
- [x] On success: dedicated bats still exits 0
- [x] On success: `check-bash-length.sh` clean on driver and helpers
- [x] On success: length bug closed; on `extract-unsafe`: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/session-context-growth.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

### Goal

Rewrite or repair `.claude/skills/plan-archive/tests/plan-index.bats` until it
is parsable, green, and command-complete, without editing
`.claude/skills/plan-archive/scripts/plan-index.sh`. Close suite-bug `465b197`
when the suite is green.

### Interfaces

- **Consumes:** Phase 0 row; existing `.claude/skills/plan-archive/tests/plan-index.bats`;
  suite-bug `465b197`.
- **Produces:** READY dedicated suite; `465b197` closed when green. Production
  script unchanged.

### Prerequisites

Phase 2 checklist all `[x]`.

### Judge

- If Phase 0 class is `now-READY`: skip — no RED/GREEN.
- Else: `plan-index.bats` parses and exits 0 and is command-complete.
  Keep iterating until READY.

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on an explicit `now-READY` skip.

### Steps

1. Read the Phase 0 row. If `now-READY`, write a skip note and stop.
2. Repair or rewrite `plan-index.bats` (including the 86 missing-quote parse
   failures tracked by `465b197`) until the READY bar holds. Do not edit
   `plan-index.sh` except to document existing flags.
3. Close `465b197` when the suite is green.
4. CHANGELOG entry for this phase.

### Checklist

- [x] `now-READY` skip recorded, or suite meets the READY bar
- [x] On success: suite-bug `465b197` closed
- [x] Production `.sh` not behavior-changed
- [x] Verified by — `.claude/skills/plan-archive/tests/plan-index.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`, or N/A if none

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

### Goal

Extract oversized functions from
`.claude/skills/plan-archive/scripts/plan-index.sh` into sibling
`lib/<stem>-lib.sh` helpers, or revert as `extract-unsafe`.

### Interfaces

- **Consumes:** Phase 3 READY suite;
  `.claude/skills/plan-archive/scripts/plan-index.sh`.
- **Produces:** same public path; optional
  `.claude/skills/plan-archive/scripts/lib/plan-index-lib.sh`; closed
  length-bug only on success.

### Prerequisites

Phase 3 checklist all `[x]`.

### Judge

- Dedicated bats exits 0 before and after.
- `check-bash-length.sh` on the driver fails before and is clean on driver
  plus helpers after, unless `extract-unsafe`.

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on `extract-unsafe`.

### Steps

1. Re-apply the READY bar. If it failed, return to Phase 3 work — do not split.
2. Confirm bats exits 0 and `check-bash-length.sh` on the driver is non-zero.
3. Extract into `.claude/skills/plan-archive/scripts/lib/<stem>-lib.sh` using
   the Architectural Notes rules. Update tests that source or fixture-copy libs.
4. Re-run bats. If red, revert, record `extract-unsafe`, leave the length bug
   open, and stop.
5. `check-bash-length.sh` clean on driver and helpers.
6. Close the length `kind:bug`.
7. CHANGELOG entry for this phase.

### Checklist

- [x] Split completed, or `extract-unsafe` recorded and extract reverted
- [x] On success: `.claude/skills/plan-archive/tests/plan-index.bats` still exits 0
- [x] On success: `check-bash-length.sh` clean on driver and helpers
- [x] On success: length bug closed; on `extract-unsafe`: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/skills/plan-archive/tests/plan-index.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

### Goal

Bring `.claude/scripts/tests/plan-tag-on-merge.bats` to the READY bar without
editing `.claude/scripts/plan-tag-on-merge.sh`, or record a `now-READY` skip.

### Interfaces

- **Consumes:** Phase 0 row; existing `.claude/scripts/tests/plan-tag-on-merge.bats`.
- **Produces:** READY dedicated suite (or skip note). Production script unchanged.

### Prerequisites

Phase 4 checklist all `[x]`.

### Judge

- If `now-READY`: skip. Else keep iterating until the dedicated suite exits 0
  and is command-complete.

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on an explicit `now-READY` skip.

### Steps

1. Read the Phase 0 row. If `now-READY`, skip.
2. Add `@test`s for missing usage-line flags (`coverage-hole`). Do not change
   production behavior.
3. Keep iterating until READY.
4. CHANGELOG entry for this phase.

### Checklist

- [x] `now-READY` skip recorded, or suite meets the READY bar
- [x] Production `.sh` not behavior-changed
- [x] Verified by — `.claude/scripts/tests/plan-tag-on-merge.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`, or N/A if none

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

### Goal

Extract oversized functions from `.claude/scripts/plan-tag-on-merge.sh` into
sibling `lib/<stem>-lib.sh` helpers, or revert as `extract-unsafe`.

### Interfaces

- **Consumes:** Phase 5 READY suite; `.claude/scripts/plan-tag-on-merge.sh`.
- **Produces:** same public path; optional
  `.claude/scripts/lib/plan-tag-on-merge-lib.sh`; closed length-bug only on
  success.

### Prerequisites

Phase 5 checklist all `[x]`.

### Judge

- Dedicated bats exits 0 before and after.
- `check-bash-length.sh` RED before / GREEN after on driver plus helpers,
  unless `extract-unsafe`.

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on `extract-unsafe`.

### Steps

1. Re-apply the READY bar. If it failed, do not split.
2. Extract per Architectural Notes. Revert and record `extract-unsafe` if
   bats go red or behavior would change.
3. `check-bash-length.sh` clean; close the length bug on success.
4. CHANGELOG entry for this phase.

### Checklist

- [x] Split completed, or `extract-unsafe` recorded and extract reverted
- [x] On success: `.claude/scripts/tests/plan-tag-on-merge.bats` still exits 0
- [x] On success: `check-bash-length.sh` clean on driver and helpers
- [x] On success: length bug closed; on `extract-unsafe`: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/plan-tag-on-merge.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-7` — [x]

> **Depends on:** phase-6

### Goal

Repair `.claude/scripts/tests/plan-import.bats` until it exits 0 and is
command-complete, without editing `.claude/scripts/plan-import.sh`, or record
a `now-READY` skip.

### Interfaces

- **Consumes:** Phase 0 row; existing `.claude/scripts/tests/plan-import.bats`.
- **Produces:** READY dedicated suite (or skip note). Production script unchanged.

### Prerequisites

Phase 6 checklist all `[x]`.

### Judge

- If `now-READY`: skip. Else keep iterating until the suite is green and
  command-complete (`suite-red`).

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on an explicit `now-READY` skip.

### Steps

1. Read the Phase 0 row. If `now-READY`, skip.
2. Fix the existing `.bats` and fixtures (Wave-1 note: tests 32–33 duplicated
   `## Phase` heading) until READY. Do not change production behavior.
3. CHANGELOG entry for this phase.

### Checklist

- [x] `now-READY` skip recorded, or suite meets the READY bar
- [x] Production `.sh` not behavior-changed
- [x] Verified by — `.claude/scripts/tests/plan-import.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`, or N/A if none

---

## Phase `phase-8` — [x]

> **Depends on:** phase-7

### Goal

Extract oversized functions from `.claude/scripts/plan-import.sh` into sibling
`lib/<stem>-lib.sh` helpers, or revert as `extract-unsafe`.

### Interfaces

- **Consumes:** Phase 7 READY suite; `.claude/scripts/plan-import.sh`.
- **Produces:** same public path; optional
  `.claude/scripts/lib/plan-import-lib.sh`; closed length-bug only on success.

### Prerequisites

Phase 7 checklist all `[x]`.

### Judge

- Dedicated bats exits 0 before and after.
- `check-bash-length.sh` RED before / GREEN after, unless `extract-unsafe`.

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on `extract-unsafe`.

### Steps

1. Re-apply the READY bar. If it failed, do not split.
2. Extract per Architectural Notes. Revert and record `extract-unsafe` if
   bats go red or behavior would change.
3. `check-bash-length.sh` clean; close the length bug on success.
4. CHANGELOG entry for this phase.

### Checklist

- [x] Split completed, or `extract-unsafe` recorded and extract reverted
- [x] On success: `.claude/scripts/tests/plan-import.bats` still exits 0
- [x] On success: `check-bash-length.sh` clean on driver and helpers
- [x] On success: length bug closed; on `extract-unsafe`: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/plan-import.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-9` — [x]

> **Depends on:** phase-8

### Goal

Add basename-matched
`.claude/skills/session-audit/tests/session-interrupt-audit.bats` that meets
the READY bar, without renaming
`test-session-interrupt-audit.bats` and without editing
`.claude/skills/session-audit/scripts/session-interrupt-audit.sh`, or record a
`now-READY` skip.

### Interfaces

- **Consumes:** Phase 0 row; existing
  `.claude/skills/session-audit/tests/test-session-interrupt-audit.bats`.
- **Produces:** `.claude/skills/session-audit/tests/session-interrupt-audit.bats`
  (READY). Production script unchanged.

### Prerequisites

Phase 8 checklist all `[x]`.

### Judge

- If `now-READY`: skip. Else keep iterating until
  `session-interrupt-audit.bats` exists, exits 0, and is command-complete.

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on an explicit `now-READY` skip.

### Steps

1. Read the Phase 0 row. If `now-READY`, skip.
2. Create `session-interrupt-audit.bats`. Do **not** rename
   `test-session-interrupt-audit.bats`. Share helpers if needed.
3. Keep iterating until READY. Do not change production behavior.
4. CHANGELOG entry for this phase.

### Checklist

- [x] `now-READY` skip recorded, or `session-interrupt-audit.bats` meets the READY bar
- [x] `test-session-interrupt-audit.bats` was not renamed
- [x] Production `.sh` not behavior-changed
- [x] Verified by — `.claude/skills/session-audit/tests/session-interrupt-audit.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`, or N/A if none

---

## Phase `phase-10` — [x]

> **Depends on:** phase-9

### Goal

Extract oversized functions from
`.claude/skills/session-audit/scripts/session-interrupt-audit.sh` into sibling
`lib/<stem>-lib.sh` helpers, or revert as `extract-unsafe`.

### Interfaces

- **Consumes:** Phase 9 READY suite;
  `.claude/skills/session-audit/scripts/session-interrupt-audit.sh`.
- **Produces:** same public path; optional
  `.claude/skills/session-audit/scripts/lib/session-interrupt-audit-lib.sh`;
  closed length-bug only on success.

### Prerequisites

Phase 9 checklist all `[x]`.

### Judge

- Dedicated bats exits 0 before and after.
- `check-bash-length.sh` RED before / GREEN after, unless `extract-unsafe`.

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on `extract-unsafe`.

### Steps

1. Re-apply the READY bar. If it failed, do not split.
2. Extract per Architectural Notes. Revert and record `extract-unsafe` if
   bats go red or behavior would change.
3. `check-bash-length.sh` clean; close the length bug on success.
4. CHANGELOG entry for this phase.

### Checklist

- [x] Split completed, or `extract-unsafe` recorded and extract reverted
- [x] On success: `.claude/skills/session-audit/tests/session-interrupt-audit.bats` still exits 0
- [x] On success: `check-bash-length.sh` clean on driver and helpers
- [x] On success: length bug closed; on `extract-unsafe`: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/skills/session-audit/tests/session-interrupt-audit.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-11` — [x]

> **Depends on:** phase-10

### Goal

Bring `.claude/scripts/tests/bench-gitbug-cs.bats` to the READY bar without
editing `.claude/scripts/bench-gitbug-cs.sh`, or record a `now-READY` skip.

### Interfaces

- **Consumes:** Phase 0 row; existing `.claude/scripts/tests/bench-gitbug-cs.bats`.
- **Produces:** READY dedicated suite (or skip note). Production script unchanged.

### Prerequisites

Phase 10 checklist all `[x]`.

### Judge

- If `now-READY`: skip. Else keep iterating until the suite is green and
  command-complete (`coverage-hole`).

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on an explicit `now-READY` skip.

### Steps

1. Read the Phase 0 row. If `now-READY`, skip.
2. Add `@test`s for missing usage-line flags. Do not change production behavior.
3. Keep iterating until READY.
4. CHANGELOG entry for this phase.

### Checklist

- [x] `now-READY` skip recorded, or suite meets the READY bar
- [x] Production `.sh` not behavior-changed
- [x] Verified by — `.claude/scripts/tests/bench-gitbug-cs.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`, or N/A if none

---

## Phase `phase-12` — [x]

> **Depends on:** phase-11

### Goal

Extract oversized functions from `.claude/scripts/bench-gitbug-cs.sh` into
sibling `lib/<stem>-lib.sh` helpers, or revert as `extract-unsafe`.

### Interfaces

- **Consumes:** Phase 11 READY suite; `.claude/scripts/bench-gitbug-cs.sh`.
- **Produces:** same public path; optional
  `.claude/scripts/lib/bench-gitbug-cs-lib.sh`; closed length-bug only on
  success.

### Prerequisites

Phase 11 checklist all `[x]`.

### Judge

- Dedicated bats exits 0 before and after.
- `check-bash-length.sh` RED before / GREEN after, unless `extract-unsafe`.

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on `extract-unsafe`.

### Steps

1. Re-apply the READY bar. If it failed, do not split.
2. Extract per Architectural Notes. Revert and record `extract-unsafe` if
   bats go red or behavior would change.
3. `check-bash-length.sh` clean; close the length bug on success.
4. CHANGELOG entry for this phase.

### Checklist

- [x] Split completed, or `extract-unsafe` recorded and extract reverted
- [x] On success: `.claude/scripts/tests/bench-gitbug-cs.bats` still exits 0
- [x] On success: `check-bash-length.sh` clean on driver and helpers
- [x] On success: length bug closed; on `extract-unsafe`: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/bench-gitbug-cs.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-13` — [x]

> **Depends on:** phase-12

### Goal

Create `.claude/skills/skill-optimize/tests/score.bats` that meets the READY
bar, without editing `.claude/skills/skill-optimize/scripts/score.sh`, or
record a `now-READY` skip.

### Interfaces

- **Consumes:** Phase 0 row; `.claude/skills/skill-optimize/scripts/score.sh`
  usage/header.
- **Produces:** `.claude/skills/skill-optimize/tests/score.bats` (READY).
  Production script unchanged.

### Prerequisites

Phase 12 checklist all `[x]`.

### Judge

- If `now-READY`: skip. Else keep iterating until `score.bats` exists, exits
  0, and is command-complete (`no-suite`).

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on an explicit `now-READY` skip.

### Steps

1. Read the Phase 0 row. If `now-READY`, skip.
2. Create the basename-matched suite. Do not change production behavior.
3. Keep iterating until READY.
4. CHANGELOG entry for this phase.

### Checklist

- [x] `now-READY` skip recorded, or `score.bats` meets the READY bar
- [x] Production `.sh` not behavior-changed
- [x] Verified by — `.claude/skills/skill-optimize/tests/score.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`, or N/A if none

---

## Phase `phase-14` — [x]

> **Depends on:** phase-13

### Goal

Extract oversized functions from
`.claude/skills/skill-optimize/scripts/score.sh` into sibling
`lib/<stem>-lib.sh` helpers, or revert as `extract-unsafe`.

### Interfaces

- **Consumes:** Phase 13 READY suite;
  `.claude/skills/skill-optimize/scripts/score.sh`.
- **Produces:** same public path; optional
  `.claude/skills/skill-optimize/scripts/lib/score-lib.sh`; closed length-bug
  only on success.

### Prerequisites

Phase 13 checklist all `[x]`.

### Judge

- Dedicated bats exits 0 before and after.
- `check-bash-length.sh` RED before / GREEN after, unless `extract-unsafe`.

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on `extract-unsafe`.

### Steps

1. Re-apply the READY bar. If it failed, do not split.
2. Extract per Architectural Notes. Revert and record `extract-unsafe` if
   bats go red or behavior would change.
3. `check-bash-length.sh` clean; close the length bug on success.
4. CHANGELOG entry for this phase.

### Checklist

- [x] Split completed, or `extract-unsafe` recorded and extract reverted
- [x] On success: `.claude/skills/skill-optimize/tests/score.bats` still exits 0
- [x] On success: `check-bash-length.sh` clean on driver and helpers
- [x] On success: length bug closed; on `extract-unsafe`: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/skills/skill-optimize/tests/score.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-15` — [x]

> **Depends on:** phase-14

### Goal

Bring `.claude/scripts/tests/plan-cutover.bats` to the READY bar without
editing `.claude/scripts/plan-cutover.sh`, or record a `now-READY` skip.

### Interfaces

- **Consumes:** Phase 0 row; existing `.claude/scripts/tests/plan-cutover.bats`.
- **Produces:** READY dedicated suite (or skip note). Production script unchanged.

### Prerequisites

Phase 14 checklist all `[x]`.

### Judge

- If `now-READY`: skip. Else keep iterating until the suite is green and
  command-complete (`coverage-hole`).

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on an explicit `now-READY` skip.

### Steps

1. Read the Phase 0 row. If `now-READY`, skip.
2. Add `@test`s for missing usage-line flags. Do not change production behavior.
3. Keep iterating until READY.
4. CHANGELOG entry for this phase.

### Checklist

- [x] `now-READY` skip recorded, or suite meets the READY bar
- [x] Production `.sh` not behavior-changed
- [x] Verified by — `.claude/scripts/tests/plan-cutover.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`, or N/A if none

---

## Phase `phase-16` — [x]

> **Depends on:** phase-15

### Goal

Extract oversized functions from `.claude/scripts/plan-cutover.sh` into
sibling `lib/<stem>-lib.sh` helpers, or revert as `extract-unsafe`.

### Interfaces

- **Consumes:** Phase 15 READY suite; `.claude/scripts/plan-cutover.sh`.
- **Produces:** same public path; optional
  `.claude/scripts/lib/plan-cutover-lib.sh`; closed length-bug only on success.

### Prerequisites

Phase 15 checklist all `[x]`.

### Judge

- Dedicated bats exits 0 before and after.
- `check-bash-length.sh` RED before / GREEN after, unless `extract-unsafe`.

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on `extract-unsafe`.

### Steps

1. Re-apply the READY bar. If it failed, do not split.
2. Extract per Architectural Notes. Revert and record `extract-unsafe` if
   bats go red or behavior would change.
3. `check-bash-length.sh` clean; close the length bug on success.
4. CHANGELOG entry for this phase.

### Checklist

- [x] Split completed, or `extract-unsafe` recorded and extract reverted
- [x] On success: `.claude/scripts/tests/plan-cutover.bats` still exits 0
- [x] On success: `check-bash-length.sh` clean on driver and helpers
- [x] On success: length bug closed; on `extract-unsafe`: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/plan-cutover.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-17` — [x]

> **Depends on:** phase-16

### Goal

Repair `.claude/skills/gh-pr-merge/tests/plan-final-tag.bats` until it parses,
exits 0, and is command-complete, without editing
`.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh`, or record a
`now-READY` skip.

### Interfaces

- **Consumes:** Phase 0 row; existing
  `.claude/skills/gh-pr-merge/tests/plan-final-tag.bats`.
- **Produces:** READY dedicated suite (or skip note). Production script unchanged.

### Prerequisites

Phase 16 checklist all `[x]`.

### Judge

- If `now-READY`: skip. Else keep iterating until the suite parses, exits 0,
  and is command-complete (`suite-red`).

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on an explicit `now-READY` skip.

### Steps

1. Read the Phase 0 row. If `now-READY`, skip.
2. Fix the existing `.bats` (Wave-1 note: syntax error at line 347) until
   READY. Do not change production behavior.
3. CHANGELOG entry for this phase.

### Checklist

- [x] `now-READY` skip recorded, or suite meets the READY bar
- [x] Production `.sh` not behavior-changed
- [x] Verified by — `.claude/skills/gh-pr-merge/tests/plan-final-tag.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`, or N/A if none

---

## Phase `phase-18` — [x]

> **Depends on:** phase-17

### Goal

Extract oversized functions from
`.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh` into sibling
`lib/<stem>-lib.sh` helpers, or revert as `extract-unsafe`.

### Interfaces

- **Consumes:** Phase 17 READY suite;
  `.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh`.
- **Produces:** same public path; optional
  `.claude/skills/gh-pr-merge/scripts/lib/plan-final-tag-lib.sh`; closed
  length-bug only on success.

### Prerequisites

Phase 17 checklist all `[x]`.

### Judge

- Dedicated bats exits 0 before and after.
- `check-bash-length.sh` RED before / GREEN after, unless `extract-unsafe`.

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on `extract-unsafe`.

### Steps

1. Re-apply the READY bar. If it failed, do not split.
2. Extract per Architectural Notes. Revert and record `extract-unsafe` if
   bats go red or behavior would change.
3. `check-bash-length.sh` clean; close the length bug on success.
4. CHANGELOG entry for this phase.

### Checklist

- [x] Split completed, or `extract-unsafe` recorded and extract reverted
- [x] On success: `.claude/skills/gh-pr-merge/tests/plan-final-tag.bats` still exits 0
- [x] On success: `check-bash-length.sh` clean on driver and helpers
- [x] On success: length bug closed; on `extract-unsafe`: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/skills/gh-pr-merge/tests/plan-final-tag.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-19` — [x]

> **Depends on:** phase-18

### Goal

Bring `.claude/skills/skill-review/tests/check-portability.bats` to the READY
bar without editing `.claude/skills/skill-review/scripts/check-portability.sh`,
or record a `now-READY` skip.

### Interfaces

- **Consumes:** Phase 0 row; existing
  `.claude/skills/skill-review/tests/check-portability.bats`.
- **Produces:** READY dedicated suite (or skip note). Production script unchanged.

### Prerequisites

Phase 18 checklist all `[x]`.

### Judge

- If `now-READY`: skip. Else keep iterating until the suite is green and
  command-complete (`coverage-hole`).

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on an explicit `now-READY` skip.

### Steps

1. Read the Phase 0 row. If `now-READY`, skip.
2. Add `@test`s for missing usage-line flags. Do not change production behavior.
3. Keep iterating until READY.
4. CHANGELOG entry for this phase.

### Checklist

- [x] `now-READY` skip recorded, or suite meets the READY bar
- [x] Production `.sh` not behavior-changed
- [x] Verified by — `.claude/skills/skill-review/tests/check-portability.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`, or N/A if none

---

## Phase `phase-20` — [x]

> **Depends on:** phase-19

### Goal

Extract oversized functions from
`.claude/skills/skill-review/scripts/check-portability.sh` into sibling
`lib/<stem>-lib.sh` helpers, or revert as `extract-unsafe`.

### Interfaces

- **Consumes:** Phase 19 READY suite;
  `.claude/skills/skill-review/scripts/check-portability.sh`.
- **Produces:** same public path; optional
  `.claude/skills/skill-review/scripts/lib/check-portability-lib.sh`; closed
  length-bug only on success.

### Prerequisites

Phase 19 checklist all `[x]`.

### Judge

- Dedicated bats exits 0 before and after.
- `check-bash-length.sh` RED before / GREEN after, unless `extract-unsafe`.

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on `extract-unsafe`.

### Steps

1. Re-apply the READY bar. If it failed, do not split.
2. Extract per Architectural Notes. Revert and record `extract-unsafe` if
   bats go red or behavior would change.
3. `check-bash-length.sh` clean; close the length bug on success.
4. CHANGELOG entry for this phase.

### Checklist

- [x] Split completed, or `extract-unsafe` recorded and extract reverted
- [x] On success: `.claude/skills/skill-review/tests/check-portability.bats` still exits 0
- [x] On success: `check-bash-length.sh` clean on driver and helpers
- [x] On success: length bug closed; on `extract-unsafe`: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/skills/skill-review/tests/check-portability.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-21` — [x]

> **Depends on:** phase-20

### Goal

Bring `.claude/scripts/tests/session-subagent-audit.bats` to the READY bar
without editing `.claude/scripts/session-subagent-audit.sh`, or record a
`now-READY` skip.

### Interfaces

- **Consumes:** Phase 0 row; existing
  `.claude/scripts/tests/session-subagent-audit.bats`.
- **Produces:** READY dedicated suite (or skip note). Production script unchanged.

### Prerequisites

Phase 20 checklist all `[x]`.

### Judge

- If `now-READY`: skip. Else keep iterating until the suite is green and
  command-complete (`coverage-hole`).

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on an explicit `now-READY` skip.

### Steps

1. Read the Phase 0 row. If `now-READY`, skip.
2. Add `@test`s for missing usage-line flags. Do not change production behavior.
3. Keep iterating until READY.
4. CHANGELOG entry for this phase.

### Checklist

- [x] `now-READY` skip recorded, or suite meets the READY bar
- [x] Production `.sh` not behavior-changed
- [x] Verified by — `.claude/scripts/tests/session-subagent-audit.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`, or N/A if none

---

## Phase `phase-22` — [x]

> **Depends on:** phase-21

### Goal

Extract oversized functions from `.claude/scripts/session-subagent-audit.sh`
into sibling `lib/<stem>-lib.sh` helpers, or revert as `extract-unsafe`.

### Interfaces

- **Consumes:** Phase 21 READY suite;
  `.claude/scripts/session-subagent-audit.sh`.
- **Produces:** same public path; optional
  `.claude/scripts/lib/session-subagent-audit-lib.sh`; closed length-bug only
  on success.

### Prerequisites

Phase 21 checklist all `[x]`.

### Judge

- Dedicated bats exits 0 before and after.
- `check-bash-length.sh` RED before / GREEN after, unless `extract-unsafe`.

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on `extract-unsafe`.

### Steps

1. Re-apply the READY bar. If it failed, do not split.
2. Extract per Architectural Notes. Revert and record `extract-unsafe` if
   bats go red or behavior would change.
3. `check-bash-length.sh` clean; close the length bug on success.
4. CHANGELOG entry for this phase.

### Checklist

- [x] Split completed, or `extract-unsafe` recorded and extract reverted
- [x] On success: `.claude/scripts/tests/session-subagent-audit.bats` still exits 0
- [x] On success: `check-bash-length.sh` clean on driver and helpers
- [x] On success: length bug closed; on `extract-unsafe`: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/scripts/tests/session-subagent-audit.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-23` — [x]

> **Depends on:** phase-22

### Goal

Create `.claude/skills/wiki-maintenance/tests/wiki-forest-sync.bats` that
meets the READY bar, without editing
`.claude/skills/wiki-maintenance/scripts/wiki-forest-sync.sh`, or record a
`now-READY` skip.

### Interfaces

- **Consumes:** Phase 0 row;
  `.claude/skills/wiki-maintenance/scripts/wiki-forest-sync.sh` usage/header.
- **Produces:** `.claude/skills/wiki-maintenance/tests/wiki-forest-sync.bats`
  (READY). Production script unchanged.

### Prerequisites

Phase 22 checklist all `[x]`.

### Judge

- If `now-READY`: skip. Else keep iterating until `wiki-forest-sync.bats`
  exists, exits 0, and is command-complete (`no-suite`).

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on an explicit `now-READY` skip.

### Steps

1. Read the Phase 0 row. If `now-READY`, skip.
2. Create the basename-matched suite. Do not change production behavior.
3. Keep iterating until READY.
4. CHANGELOG entry for this phase.

### Checklist

- [x] `now-READY` skip recorded, or `wiki-forest-sync.bats` meets the READY bar
- [x] Production `.sh` not behavior-changed
- [x] Verified by — `.claude/skills/wiki-maintenance/tests/wiki-forest-sync.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`, or N/A if none

---

## Phase `phase-24` — [x]

> **Depends on:** phase-23

### Goal

Extract oversized functions from
`.claude/skills/wiki-maintenance/scripts/wiki-forest-sync.sh` into sibling
`lib/<stem>-lib.sh` helpers, or revert as `extract-unsafe`.

### Interfaces

- **Consumes:** Phase 23 READY suite;
  `.claude/skills/wiki-maintenance/scripts/wiki-forest-sync.sh`.
- **Produces:** same public path; optional
  `.claude/skills/wiki-maintenance/scripts/lib/wiki-forest-sync-lib.sh`;
  closed length-bug only on success.

### Prerequisites

Phase 23 checklist all `[x]`.

### Judge

- Dedicated bats exits 0 before and after.
- `check-bash-length.sh` RED before / GREEN after, unless `extract-unsafe`.

> These must fail (RED) before the implementation steps begin and pass (GREEN)
> after, except on `extract-unsafe`.

### Steps

1. Re-apply the READY bar. If it failed, do not split.
2. Extract per Architectural Notes. Revert and record `extract-unsafe` if
   bats go red or behavior would change.
3. `check-bash-length.sh` clean; close the length bug on success.
4. CHANGELOG entry for this phase.

### Checklist

- [x] Split completed, or `extract-unsafe` recorded and extract reverted
- [x] On success: `.claude/skills/wiki-maintenance/tests/wiki-forest-sync.bats` still exits 0
- [x] On success: `check-bash-length.sh` clean on driver and helpers
- [x] On success: length bug closed; on `extract-unsafe`: bug left open
- [x] No new public CLI or flag/stdout change
- [x] Verified by — `.claude/skills/wiki-maintenance/tests/wiki-forest-sync.bats` and `check-bash-length.sh`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix violations fixed

---

## Phase `phase-25` — [x]

> **Depends on:** phase-24

### Goal

Confirm the Wave-2 contract in docs: CHANGELOG complete, runner scripts
unmodified vs Phase 0, no new public CLI.

### Prerequisites

Phase 24 checklist all `[x]`.

> Judge: exempt — documentation and export phase.

### Steps

1. Re-run `check-bash-length.sh` on every file this plan touched (drivers +
   new helpers). Must be clean (except `extract-unsafe` leftovers, which stay
   oversized).
2. Diff the two runner scripts against the Phase 0 tree — must be unmodified.
3. Confirm runner length bugs are still open; every successful split bug is
   closed; `extract-unsafe` bugs stay open.
4. Confirm no new public Swift symbols (DocC on new symbols is N/A). Do not
   edit Vision.md, skills, or CLAUDE.md unless a helper was mistakenly listed
   as a public entry.
5. If CLAUDE.md or any skill was touched, run `/context-review` and resolve
   every Must-fix; otherwise record N/A.
6. Ensure CHANGELOG has an entry for Phase 0, each test/split, and skips.
7. Update the Evolution series progress table if a tooling row applies;
   otherwise record N/A.

### Checklist

- [x] Touched-set `check-bash-length.sh` clean except recorded `extract-unsafe`
- [x] Runner scripts unmodified vs Phase 0
- [x] Runner and `extract-unsafe` bugs still open; successful-split bugs closed
- [x] All new public symbols have DocC comments — N/A: no new public Swift symbols
- [x] CLAUDE.md key-reference/overview update — N/A unless CLAUDE.md was edited
- [x] `/context-review` run; all Must-fix items resolved — or N/A if CLAUDE.md and skills were not touched
- [x] Stale skill references removed from CLAUDE.md — N/A unless CLAUDE.md was edited
- [x] Vision.md reflects current API — N/A: no optic API change
- [x] New skills created — N/A: no new skills
- [x] Evolution/progress table updated if applicable — or N/A
- [x] CHANGELOG entries complete
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on any remaining dirty `.sh`; Must-fix fixed
- [x] `code-review` skill (low effort) run; violations fixed — N/A: no Swift in this phase

---

## Phase `phase-26` — [x]

> **Depends on:** phase-25

### Goal

Create the plan-final commit on the feature branch. The annotated release tag
is not created here — it is computed at land from the header `Release:` kind
and origin's max tag.

### Prerequisites

Phase 25 checklist all `[x]`.

> Judge: exempt — commit-and-tag phase has no testable unit.

### Steps

1. `git status` — confirm working tree is clean (or only intentional final files).
2. Stage any files not yet committed.
3. Commit with message naming the plan label, not an invented version:

   ```text
   Plan 2026-08-13-bash-length-backlog-wave-2 · Phase 26 — Commit & Tag

   Wave 2 brought 12 non-runner DEFER scripts to READY suites then split them.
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
