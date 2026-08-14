# Bash Length Backlog Wave 3

> **Release:** patch
> **Landed:** 0.4.31
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

Wave 3 of the bash 300/50 repair. Wave 2 (`2026-08-13-bash-length-backlog-wave-2`,
landed `0.4.30`) split twelve non-runner DEFER scripts and left two test
runners out (`runner-out`, D6). This plan live-re-audits those leftovers,
writes CLI-contract dedicated bats that do not drive production child suites,
then applies the Wave-1 D3 extract. Length bugs `fc8a01c8` and `72402e65`
close only after a green extract. Gate thresholds stay unchanged.
Phase 1 writes `docs/specs/2026-08-14-bash-length-backlog-wave3-design.md`.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| 300/50 gate | `check-bash-length.sh` + git-commit 7b + script-review + §5.11 | Unchanged |
| 12 Wave-2 non-runners | Driver + `lib/<stem>-lib.sh` within 300/50; length bugs closed | Unchanged |
| `run-tests.sh` / `integration-test.sh` | Over cap; `runner-out`; no dedicated bats | CLI-contract READY suite, then extract; length bug closed on success |
| `extract-unsafe` leftovers | None at Wave-2 land | Phase 0 lists any; Phase 4 retries under READY-then-split |
| New 300/50 hits | Wave 2 listed, did not absorb | Phase 0 lists; Phase 4 absorbs under the same rule |

### Unchanged behaviors

- All Swift public types, macros, and operators.
- Public paths, flags, exit codes, and stdout/stderr of both runners.
- `check-bash-length.sh` thresholds, git-commit Step 7b, script-review Step 1,
  coding-standards §5.11. No grandfathering and no per-file allow-list.
- Wave-1 READY bar (dedicated + green + command-complete from usage/header +
  suite not bug-filed).
- Wave-1/2 `lib/<stem>-lib.sh` extracts and their dedicated bats.
- `Package.swift` dependencies.

---

## Non-Goals

- Re-doing Wave 1/2 or touching the twelve already-extracted non-runners.
- A meta-suite: bats that drive a runner that then drives production child
  bats.
- An `is-a-test-runner` length exemption, or any edit to
  `check-bash-length.sh` caps, git-commit 7b, or §5.11.
- Softening READY D2.
- Swift work or `Package.swift` dependency changes.
- Other open bugs (duplicate plan-bugs, GADT/design P3s, P2 projection race,
  `validate-workflow-meta.sh`, stale spec timeout).
- Staging `plans/INDEX.md` on the feature branch.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Usage/header has no fixture-friendly run path | Med | Stop that runner. Record a coverage hole. Do not soften READY. Do not invent a meta-suite. Leave its length bug open. Continue the other runner. |
| Extract changes stdout or exits (`run-tests.sh` is ~513 lines) | Med | Fail-closed revert. Classify `extract-unsafe`. Do not fix-forward. Phase 4 retries only that class. |
| Phase 0 inventory grows (new 300/50 or extract-unsafe) | Low | Phase 4 absorbs under READY-then-split. Do not expand into unrelated bugs. |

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
  except a header-only edit that documents flags that already exist
- Split phase: fail-closed revert (`extract-unsafe`); do not rewrite tests to match a new contract
- Feature branch never stages `plans/INDEX.md`

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Wave packaging | Wave-2 leftover is two runners plus any Phase 0 leftovers | Re-do Wave 2 / runners-only ignore leftovers / this wave | Runners + Phase 0 leftovers only |
| D2 | READY bar | Coverage must match documented CLI | Soften for runners / Wave-1 D2 unchanged | Wave-1 D2 unchanged |
| D3 | Runner disposition | Naive sibling bats is a meta-suite; Wave 2 D6 deferred the choice | (A) meta-suite / (B) exemption / (C) CLI-contract + fixture sandbox | **(C)** |
| D4 | Split style | Call sites name current paths | Family extract / new CLIs / `lib/<basename>/` | Wave-1 D3 flat `lib/<stem>-lib.sh` |
| D5 | Gate wiring | Exemption would require a checker allow-list | Change 300/50 or 7b / §5.11 / leave unchanged | Unchanged |
| D6 | Release | Tooling-only; no library surface | major / minor / patch | `patch` |

### D1 — Wave packaging

Wave 2 already landed the twelve non-runners. This wave exists because those
two runners are still over cap and their length bugs are still open. Phase 0
may add extract-unsafe leftovers or new 300/50 hits; it does not reopen
Wave 1/2 files that already pass.

### D2 — READY bar

Command-complete is taken from the script usage/header, not from reading the
implementation. A sibling `.bats` that exists but fails or is bug-filed is not
a harness. Do not mark READY because “it is a test runner.”

### D3 — Runner disposition (CLI-contract, not a meta-suite)

A basename-matched bats that invokes the runner against the repo’s production
child suites is a runner-of-runners. Wave 2 refused to invent that design.
This plan does not invent it and does not exempt the files.

The dedicated suite covers the runner **as a public CLI**: usage, flags, exit
codes, validation. The documented run command is exercised only against a
**fixture sandbox** (temp tree, dry-run, or a single filtered fixture the
usage/header already allows). That is command-complete without a meta-suite.

```bash
# Hypothetical — not a drop-in for run-tests.sh. Only valid when that
# runner's usage/header already documents a fixture-directory operand.
# run-tests.sh Usage is `./run-tests.sh` with no operands; do not invent $1.
@test "documented fixture operand executes a one-file tree" {
  fixture="$(mktemp -d)"
  printf '%s\n' '#!/usr/bin/env bats' '@test "ok" { true }' >"$fixture/ok.bats"
  run "$RUNNER" "$fixture"
  [ "$status" -eq 0 ]
}

# Forbidden: drive production child bats through the runner.
# run "$RUNNER"   # default = repo workflow suites
```

If the usage/header has no way to aim the run command at a fixture, Phase 2
records a coverage hole for that runner and stops. It does not add flags to
make the sandbox possible (that would be a new CLI). It does not invoke the
production default.

### D4 — Split style

Call sites name the current paths. Extract functions into a flat sibling
`lib/<stem>-lib.sh`. Do not create `lib/<basename>/` directories. If one lib
exceeds 300 lines, add another focused `*-lib.sh`.

```bash
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/run-tests-lib.sh
source "$SCRIPT_DIR/lib/run-tests-lib.sh"
```

### D5 — Gate wiring

Option (B) would add an allow-list or raise caps. Wave 1 made “no
grandfathering / no per-file exemption list” a hard rule. This plan keeps
that rule. Close the bugs by getting the files under 300/50, or leave them
open after a fail-closed revert.

### D6 — Release

No public Swift surface and no product story change. Land assigns the
concrete patch tag from origin’s max tag.

---

## Architectural Notes

Helpers live in the driver’s sibling `lib/` as flat `*-lib.sh` files.

| Driver | Lib | Dedicated bats |
|---|---|---|
| `.claude/workflows/tests/run-tests.sh` | `.claude/workflows/tests/lib/run-tests-lib.sh` | `.claude/workflows/tests/run-tests.bats` (same directory; do not nest `tests/tests/`) |
| `.claude/skills/project-create/scripts/integration-test.sh` | `.claude/skills/project-create/scripts/lib/integration-test-lib.sh` | `.claude/skills/project-create/tests/integration-test.bats` (Wave-2 skill-local `<skill>/tests/<basename>.bats`) |

The driver remains the only public entry point. Source with `BASH_SOURCE` as
in D4. Preserve `SCRIPT_DIR` across `source`. Libraries are source-only: no
`set -e`; include an `_STEM_LIB_SOURCED` guard. Do not locate own files with
`git rev-parse --show-toplevel`.

A test phase may not edit the production `.sh` except to document flags that
already exist in the header. Do not add a `--dry-run` or fixture flag to
satisfy READY.

`t_macro` and `t_linking` (68 lines each at Wave-2 audit) must be ≤50 after
the extract. Split them in the lib, not by shrinking the public CLI.

Walk order inside Phases 2–3: `run-tests.sh` first, then
`integration-test.sh`. One runner’s coverage hole does not block READY work
on the other. Phase 3 extracts only runners that Phase 2 marked READY.

Phase 0 inventory in `CHANGELOG.md` is the live source of truth after
implementation starts; do not hand-edit `plans/*.md` after import.

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Live classify leftovers | phase-0 | Recount; scan extract-unsafe and new 300/50 | Inventory table in CHANGELOG Phase 0 |
| Lock CLI-contract design | phase-1 | Write Wave-3 spec | Spec path exists; names (C), sandbox, D3 |
| READY suites | phase-2 | Write sibling bats; fixture sandbox | Dedicated bats exit 0; command-complete; no production child run |
| Split runners | phase-3 | Driver + `lib/<stem>-lib.sh` | Same bats still green; `check-bash-length.sh` clean |
| Absorb Phase 0 extras | phase-4 | READY-then-split leftovers | Inventory empty or each leftover processed |
| Close length bugs | phase-5 | `issue-review` close | `fc8a01c8` / `72402e65` closed only after green split |
| Docs / land | phase-6, phase-7 | CHANGELOG; Wave-2 follow-on pointer; commit | Plan-final commit, no tag |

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

---

## Phase `phase-0` — [x]

> **Depends on:** _none (root)_

### Goal

Produce a committed live re-audit of the two Wave-2 runner-out scripts, any
`extract-unsafe` leftovers, and any new 300/50 hits, without editing any
production script or suite.

### Interfaces

- **Consumes:** `check-bash-length.sh` (no-args); bugs `fc8a01c8`,
  `72402e65`; each script’s usage/header and dedicated `.bats` if any.
- **Produces:** inventory table in `CHANGELOG.md` (Phase 0 section): path,
  lines, worst function, suite, `@test` count, class
  (`in-scope` / `now-READY` / `coverage-hole` / `extract-unsafe` /
  `out-of-scope`), reason token.

### Prerequisites

Working tree clean enough to commit the inventory; Wave 2 land `0.4.30` is on
master.

> Judge: exempt — housekeeping / pre-flight.

### Steps

1. Run `/opt/homebrew/bin/bash .claude/scripts/check-bash-length.sh` (no args)
   and record every file- and function-length violation.
2. Fill a row for `.claude/workflows/tests/run-tests.sh` and
   `.claude/skills/project-create/scripts/integration-test.sh`. Do not assume
   Wave-2 line counts (513 / 384) are still current.
3. List every `extract-unsafe` leftover and every _new_ 300/50 hit not in
   those two paths. Those rows are in-scope for Phase 4.
4. Command-complete preview: list public subcommands and documented flags
   from each usage/header. Note whether the run command can target a fixture
   without adding flags.
5. Write the inventory into `CHANGELOG.md` under this plan’s Phase 0 heading.
   Do not Edit/Write `plans/*.md`. Do not edit any offender script or suite.
   Commit `CHANGELOG.md` only.

### Checklist

- [x] Live audit recorded
- [x] Both leftover runners have a class and reason token in `CHANGELOG.md` Phase 0
- [x] extract-unsafe leftovers and new 300/50 hits listed (or explicit none)
- [x] `plans/*.md` was not hand-edited
- [x] No offender script or suite modified
- [x] Working tree clean after the inventory commit
- [x] No annotated release tag created in this phase

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

### Goal

Write the Wave-3 design spec that locks CLI-contract bats, fixture-sandbox
rules, D3 extract, and unchanged 300/50 wiring.

### Interfaces

- **Consumes:** Phase 0 inventory; Wave-2 spec follow-on; this plan’s D2–D5.
- **Produces:** `docs/specs/2026-08-14-bash-length-backlog-wave3-design.md`.

### Prerequisites

Phase 0 checklist all `[x]`.

> Judge: exempt — predicates tested by Phase 2's dedicated bats and Phase 3's `check-bash-length.sh`.

### Steps

1. Write `docs/specs/2026-08-14-bash-length-backlog-wave3-design.md`. Required headings: READY bar
   (Wave-1 D2 verbatim), CLI-contract vs meta-suite, fixture-sandbox rules,
   extract layout (Architectural Notes table), fail-closed `extract-unsafe`,
   explicit “thresholds unchanged.”
2. Point the Wave-2 spec follow-on at this plan label and the new spec path.
   Do not rewrite Wave 2 decisions.
3. CHANGELOG entry for this phase.

### Checklist

- [x] Spec file exists at `docs/specs/2026-08-14-bash-length-backlog-wave3-design.md`
- [x] Spec forbids production-child invocation and forbids adding CLI flags for READY
- [x] Wave-2 spec follow-on points at this plan and spec
- [x] `/markdown-review` on the new spec and the Wave-2 follow-on edit; Must-fix fixed
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` — N/A: no `.sh` in this phase
- [x] `code-review` skill (low effort) run; violations fixed — N/A: no Swift in this phase

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

### Goal

Bring dedicated basename-matched bats for both in-scope runners to the
Wave-1 READY bar without editing production runners, using a fixture sandbox
for the documented run command.

### Interfaces

- **Consumes:** Phase 0 rows; Phase 1 spec; each runner’s usage/header.
- **Produces:** `.claude/workflows/tests/run-tests.bats` and
  `.claude/skills/project-create/tests/integration-test.bats` (or a recorded
  coverage-hole stop per runner). Production scripts unchanged.

### Prerequisites

Phase 1 checklist all `[x]`.

### Judge

- Dedicated suite exits 0 and is command-complete from that runner’s
  usage/header.
- No `@test` invokes the runner against the repo’s production child bats or
  the `project-create` live integration matrix as the subject under test.
- Production `.sh` is byte-identical to Phase 0 except an allowed header that
  only documents flags that already exist.
- Coverage-hole stop is allowed only when the usage/header cannot aim the
  run command at a fixture; that runner is not READY.

> These must fail (RED) before the implementation steps begin and pass
> (GREEN) after, except on an explicit coverage-hole stop. Keep iterating
> until READY or the stop condition.

### Steps

1. Work `run-tests.sh` first, then `integration-test.sh`.
2. If Phase 0 class is `now-READY`, write a skip note for that runner.
3. Write the sibling bats named in Architectural Notes. Derive the `@test`
   list from usage/header only. Exercise the run command only in a fixture
   sandbox.
4. Do not edit the production `.sh` except to document existing flags.
5. Keep iterating until the READY bar holds or the coverage-hole stop
   applies. A stop on one runner does not block the other.
6. CHANGELOG entry for this phase.

### Checklist

- [x] Each in-scope runner has a READY suite or a recorded coverage-hole stop
- [x] Suites do not drive production child bats
- [x] Production `.sh` not behavior-changed
- [x] Verified by — `.claude/workflows/tests/run-tests.bats` and `.claude/skills/project-create/tests/integration-test.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on new `.bats` (and any header-only `.sh`); Must-fix fixed

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

### Goal

Extract oversized functions from each Phase-2-READY runner into sibling
`lib/<stem>-lib.sh` helpers so driver and helpers are within 300/50, or
revert as `extract-unsafe`.

### Interfaces

- **Consumes:** Phase 2 READY suites; the two production runners.
- **Produces:** same public paths (unchanged CLI); optional
  `lib/run-tests-lib.sh` and `lib/integration-test-lib.sh` as in the
  Architectural Notes table.

### Prerequisites

Phase 2 checklist all `[x]`.

### Judge

- Each extracted driver and every new `*-lib.sh` pass
  `check-bash-length.sh` (300/50), including `t_macro` and `t_linking` ≤50.
- The Phase 2 dedicated suite for that runner still exits 0.
- Public path, flags, exit codes, and stdout match the pre-extract contract.
- On failure: tree matches pre-extract (revert); class is `extract-unsafe`;
  length bug stays open.

> These must fail (RED) before the extract and pass (GREEN) after, except on
> an explicit fail-closed revert.

### Steps

1. Extract only runners Phase 2 marked READY. Skip coverage-hole rows.
2. Move helpers into the lib path from Architectural Notes. Keep the public
   driver path. Source via `BASH_SOURCE`. Split `t_macro` / `t_linking` to
   ≤50 in the lib.
3. Re-run that runner’s dedicated bats. Re-run
   `check-bash-length.sh` on the driver and every new helper.
4. If the suite goes red, CLI changes, or length still fails: revert the
   extract, record `extract-unsafe`, leave the length bug open.
5. Do not close bugs in this phase (Phase 5).
6. CHANGELOG entry for this phase.

### Checklist

- [x] Each READY runner is under 300/50 or recorded `extract-unsafe`
- [x] Dedicated bats still green on successful extracts
- [x] Public CLI/path/flags/exit/stdout unchanged
- [x] Verified by — Phase 2 bats + `check-bash-length.sh` on the touched set
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh`; Must-fix fixed

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

### Goal

Apply the same READY-then-split rule to every extract-unsafe leftover and
every new 300/50 hit Phase 0 listed, or record an explicit empty-inventory
no-op.

### Interfaces

- **Consumes:** Phase 0 leftover rows; Wave-1 D2/D3 rules.
- **Produces:** READY suites and/or extracts for those rows, or a CHANGELOG
  no-op.

### Prerequisites

Phase 3 checklist all `[x]`.

### Judge

- If Phase 0 leftover list is empty: CHANGELOG records no-op; no other
  predicate.
- Else: each leftover is READY-then-split, `extract-unsafe` (reverted), or a
  coverage-hole stop. No leftover is force-split without READY.

> Empty inventory is GREEN without RED. Non-empty leftovers follow Phase 2/3
> predicates.

### Steps

1. Read the Phase 0 leftover list. If empty, write a no-op note and stop.
2. For each leftover, do not invent a meta-suite and do not exempt it.
   Test-then-split with Wave-1 D3 paths for the leftover script's directory.
3. Fail-closed on extract. Do not absorb unrelated open bugs.
4. CHANGELOG entry for this phase.

### Checklist

- [x] Empty leftover list recorded as no-op, or each leftover processed
- [x] No gate-threshold change
- [x] Verified by — leftover dedicated bats + `check-bash-length.sh`, or CHANGELOG no-op
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on any changed `.sh`; Must-fix fixed — or N/A on no-op

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

### Goal

Close `fc8a01c8` and `72402e65` (and any leftover IDs Phase 0 absorbed) only
when the matching extract is green and under 300/50.

### Interfaces

- **Consumes:** Phase 3/4 outcomes; git-bug IDs `fc8a01c8`, `72402e65`.
- **Produces:** closed bugs with resolution text that matches the actual
  outcome, or still-open bugs labelled `extract-unsafe` / coverage-hole.

### Prerequisites

Phase 4 checklist all `[x]`.

### Judge

- `issue-review.sh --id fc8a01c8` and `issue-review.sh --id 72402e65`
  report `closed` if and only if that runner extracted green under 300/50.
- Those IDs are absent from `plan-bug-enumerate.sh --kind bug` (default
  `--status open`) after a green extract; coverage-hole and
  `extract-unsafe` IDs remain present in that enumeration.
- Resolution comment names the driver path, lib path, and dedicated bats
  (or the stop reason).

### Steps

1. For each successful extract, close the matching length bug via
   `issue-review`. Resolution must name the files, not “fixed in Wave 3.”
2. Leave coverage-hole and `extract-unsafe` bugs open. Add a comment with
   the stop reason and `horizon:next-plan` if still deferred.
3. Do not close unrelated open bugs.
4. CHANGELOG entry listing each ID and closed/left-open.

### Checklist

- [x] Successful-split bugs closed
- [x] Failed-split / coverage-hole bugs still open with a comment
- [x] No unrelated bug closed
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` — N/A unless a `.sh` changed

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

### Goal

Confirm the Wave-3 contract in docs: CHANGELOG complete, public CLIs
unchanged, thresholds unchanged, Wave-2 follow-on pointer in place.

### Prerequisites

Phase 5 checklist all `[x]`.

> Judge: exempt — documentation and export phase.

### Steps

1. Re-run `check-bash-length.sh` on every file this plan touched (drivers +
   new helpers). Must be clean except recorded `extract-unsafe` leftovers.
2. Confirm no new public Swift symbols. Do not edit `Vision.md`.
3. Update `project-create` or workflow test docs only if they claim a
   single-file layout the extract made false. Public CLI docs stay as-is.
4. If `CLAUDE.md` or any skill was touched, run `/context-review` and
   resolve every Must-fix; otherwise record N/A.
5. Ensure CHANGELOG has an entry for Phase 0 through Phase 5.
6. Confirm Wave-2 spec follow-on points at this plan. Confirm the Wave-3
   spec exists.
7. Do not stage `plans/INDEX.md`.

### Checklist

- [x] Touched-set `check-bash-length.sh` clean except recorded `extract-unsafe`
- [x] All new public symbols have DocC comments — N/A: no new public Swift symbols
- [x] CLAUDE.md key-reference/overview update — N/A unless CLAUDE.md was edited
- [x] `/context-review` run; all Must-fix items resolved — or N/A if CLAUDE.md and skills were not touched
- [x] Stale skill references removed from CLAUDE.md — N/A unless CLAUDE.md was edited
- [x] Vision.md reflects current API — N/A: no optic API change
- [x] New skills created — N/A: no new skills
- [x] Evolution/progress table updated if applicable — or N/A
- [x] CHANGELOG entries complete
- [x] Wave-3 spec present; Wave-2 follow-on updated
- [x] `plans/INDEX.md` not staged
- [x] `/markdown-review` on docs this phase touched; Must-fix fixed
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on any remaining dirty `.sh`; Must-fix fixed
- [x] `code-review` skill (low effort) run; violations fixed — N/A: no Swift in this phase

---

## Phase `phase-7` — [x]

> **Depends on:** phase-6

### Goal

Create the plan-final commit on the feature branch. The annotated release tag
is not created here — it is computed at land from the header `Release:` kind
and origin’s max tag.

### Prerequisites

Phase 6 checklist all `[x]`.

> Judge: exempt — commit-and-tag phase has no testable unit.

### Steps

1. `git status` — confirm working tree is clean (or only intentional final files).
2. Stage any files not yet committed. Do not stage `plans/INDEX.md`.
3. Commit with message naming the plan label, not an invented version:

   ```text
   Plan 2026-08-14-bash-length-backlog-wave-3 · Phase 7 — Commit & Tag

   Wave 3 brought the two Wave-2 runner-out scripts to CLI-contract READY
   suites then split them, or left them open as extract-unsafe / coverage-hole.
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
