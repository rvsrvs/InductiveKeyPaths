# Bash Length Backlog Wave 4

> **Release:** patch
> **Landed:** 0.4.33
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

Wave 4 of the bash 300/50 repair. Wave 3 (`2026-08-14-bash-length-backlog-wave-3`,
landed `0.4.31`) classified the two leftover runners as coverage-holes because
READY required a fixture-aimed run command and Wave 3 forbade adding that CLI.
This plan **adds** a documented `--fixture <dir>` operand and `--dry-run` on
both leftovers, writes CLI-contract bats, extracts to ≤300/50, and closes
`fc8a01c8` and `72402e65`. It also extends `check-bash-length.sh` and
git-commit Step 7b to tracked `*.bash`, and adds a `/bash-length` skill that
reports hits and proposes a driver/`lib/` split sketch without writing it.
Thresholds stay 300/50. `*.bats`, `.js`, and `.rhai` stay out of the gate.

Live 2026-08-14 audit (slot3, post-0.4.31): 235 tracked `*.sh`; only
`run-tests.sh` (513) and `integration-test.sh` (384; `t_macro`/`t_linking` 68)
fail. Eleven tracked `*.bash` files are all ≤235 lines and currently ungated.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| 300/50 thresholds | 300 file / 50 function | Unchanged |
| Gate file set | tracked `*.sh` only | tracked `*.sh` and `*.bash` |
| `run-tests.sh` / `integration-test.sh` | coverage-hole; bugs open | documented `--fixture` + `--dry-run`; READY bats; extracted; bugs closed |
| `/bash-length` skill | none | report + propose-extract sketch; never writes the split |
| `*.bats` / JS / Rhai length | ungated | still ungated |

### Unchanged behaviors

- All Swift public types, macros, and operators.
- Default runner invocation (no `--fixture`, no `--dry-run`): same live /
  production path, flags, exit codes, and stdout/stderr as Wave 3.
- Wave-1 READY bar (dedicated + green + command-complete from usage/header +
  suite not bug-filed).
- Wave-1/2 `lib/<stem>-lib.sh` extract layout and fail-closed `extract-unsafe`.
- `MAX_FILE_LINES` / `MAX_FUNC_LINES` defaults. No grandfathering.
- `Package.swift` dependencies.
- `*.bats` remain outside `check-bash-length.sh`.

---

## Non-Goals

- Capping `*.bats` file or function length.
- Applying 300/50 to `.claude/workflows/*.js` or `.grok/workflows/*.rhai`.
- Changing 300/50 numbers or adding a per-file allow-list.
- A meta-suite: bats that drive a runner that then drives production child
  bats or the live `project-create` integration matrix.
- Force-split (`extract-unsafe`) without a green READY suite.
- Changing the default no-operand live/production run.
- Re-splitting Wave 1/2 drivers that already pass.
- Swift work or `Package.swift` dependency changes.
- Other open bugs (duplicate plan-bugs, GADT/design P3s, P2 projection race).
- Staging `plans/INDEX.md` on the feature branch.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| New flags change the no-arg live path | Med | Bats assert default invocation matches the Wave-3 contract. Revert the runner if default output/exits drift. |
| Extract breaks a runner | Med | READY-then-split. Fail-closed revert (`extract-unsafe`). Do not rewrite bats to match a new contract. Continue the other runner. |
| git-commit 7b rejects staging an over-cap `.sh` | High | D8: production `.sh` is staged only after extract, in the extract-phase commit. |
| `/bash-length` propose-extract is judgment-heavy | Med | Skill script emits a sketch only. It never writes driver/`lib/` files. |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated
- `-warnings-as-errors` on all targets — warnings are build failures
- No `Combine` — `async`/`await` only
- No force unwraps
- No `@escaping` closures outside macro targets (see `coding-standards`)
- Brew bash 5 only (`#!/opt/homebrew/bin/bash`); no Package.swift dependency changes
- Helpers sourced via `BASH_SOURCE` (not `git rev-parse` for own files)
- No grandfathering of 300/50
- Feature branch never stages `plans/INDEX.md`
- Default runner CLI (no new flags) is frozen
- Split phase: fail-closed revert; do not rewrite tests to match a new contract

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Wave packaging | Wave 3 left two coverage-holes; user asked to ensure all non-bats scripts meet 300/50 | Inventory-only / extract-without-READY / runners-only / runners + `*.bash` gate | Runners + `*.bash` gate + `/bash-length` |
| D2 | READY bar | Coverage must match documented CLI | Soften command-complete / Wave-1 D2 | Wave-1 D2 unchanged |
| D3 | New CLI | Wave 3 forbade new flags; READY is unreachable without them | Fixture-dir only / env-only / `--fixture` + `--dry-run` | **`--fixture <dir>` and `--dry-run` on both leftovers** |
| D4 | Split style | Call sites name current paths | Family extract / new public paths / flat `lib/<stem>-lib.sh` | Wave-1 D3 flat `lib/<stem>-lib.sh` |
| D5 | Gate file set | `*.bash` test libs are ungated; all 11 already under cap | Leave ungated / also gate bats / gate `*.sh`+`*.bash` | Gate tracked `*.sh` and `*.bash`; still exclude `*.bats` |
| D6 | `/bash-length` | User asked for a new audit skill | Report-only / report+file-bugs / report+propose-extract | Report + propose-extract **sketch**; never writes the split |
| D7 | Release | Tooling-only; no library surface | major / minor / patch | `patch` |
| D8 | Commit vs 7b | 7b cannot stage an over-cap `.sh` | Soften 7b / commit oversized then extract / stage `.sh` only after extract | Stage each leftover `.sh` only in its extract-phase commit |

### D1 — Wave packaging

The live no-args gate already has exactly two `*.sh` hits. Extending the
checker to `*.bash` is cheap (eleven files, all under cap today) and matches
“all scripts except bats.” The skill is the standing audit surface so a later
session does not re-discover the inventory by hand.

### D2 — READY bar

Command-complete is taken from the script usage/header after the new flags are
documented. A sibling `.bats` that exists but fails or is bug-filed is not a
harness. Do not mark READY because “it is a test runner.”

### D3 — New CLI (`--fixture` and `--dry-run`)

Wave 3 D3 forbade adding a CLI so a sandbox would become possible. That stop
is why the leftovers remain. This plan reverses **only** that prohibition, and
only on the two leftovers.

```bash
# Documented additions (both runners). Default (no flags) is unchanged.
./run-tests.sh --dry-run
./run-tests.sh --fixture "$sandbox"
./integration-test.sh --dry-run
./integration-test.sh --fixture "$sandbox" library
```

`--dry-run` must not invoke production child suites or the live archetype
matrix. `--fixture <dir>` aims the run command at that tree only. KEEP=1 and
existing archetype operands on `integration-test.sh` stay.

### D4 — Split style

Same as Wave 1/2/3: driver keeps the public path; oversized functions move to
a sibling `lib/<stem>-lib.sh` sourced via `BASH_SOURCE`.

### D5 — Gate file set

`check-bash-length.sh` with no args lists `git ls-files '*.sh' '*.bash'`.
git-commit Step 7b filters staged `*.sh` **and** `*.bash`. script-review Step 1
already takes explicit paths. `*.bats` stay unlisted.

### D6 — `/bash-length` skill

The skill runs the no-args checker, prints file/function hits, and emits a
proposed driver/`lib/` split (which functions, suggested helper names). It
does not edit production files, does not run extract, and does not file bugs.

### D7 — Release kind

Patch. No library API. Land assigns the concrete tag.

### D8 — Stage leftover `.sh` only after extract

Adding flags to a 513-line file cannot be committed under 7b. Work order
inside each runner pair is still READY-then-split (CLI + bats green in the
worktree, then extract). The READY-phase commit stages bats + CHANGELOG (and
any new helper that is already ≤300/50). The extract-phase commit is the first
commit that stages the leftover runner (`.claude/workflows/tests/run-tests.sh`
or `.claude/skills/project-create/scripts/integration-test.sh`), and the
staged runner must be ≤300/50 in the index.

---

## Architectural Notes

| Path | Dedicated bats | Extract helper |
|---|---|---|
| `.claude/workflows/tests/run-tests.sh` | `.claude/workflows/tests/run-tests.bats` | `.claude/workflows/tests/lib/run-tests-lib.sh` |
| `.claude/skills/project-create/scripts/integration-test.sh` | `.claude/skills/project-create/tests/integration-test.bats` | `.claude/skills/project-create/scripts/lib/integration-test-lib.sh` |

Fixture sandbox: a temp directory owned by the bats file. Forbidden: invoking
the runner with the default that drives repo workflow suites or the live
`project-create` matrix as the subject under test.

`/bash-length` lives at `.claude/skills/bash-length/` (`skill-creator`).
Bundled script owns the report + sketch; SKILL.md is WHEN-only in
`description:`.

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Live inventory of remaining hits | 0 | no-args `check-bash-length.sh` + `*.bash` sizes | CHANGELOG table |
| CLI + fixture + extract contract | 1 | Wave-4 spec; Wave-3 follow-on | markdown-review |
| Gate `*.bash` + `/bash-length` | 2 | checker, 7b, skill, bats | `check-bash-length.bats`; skill tests |
| `run-tests.sh` READY then extract | 3, 4 | `--fixture`/`--dry-run`; bats; lib split | `run-tests.bats`; 300/50 on driver+lib |
| `integration-test.sh` READY then extract | 5, 6 | same | `integration-test.bats`; 300/50 |
| Bugs closed; full-repo green | 7 | close `fc8a01c8` `72402e65`; no-args gate | enumerate + checker exit 0 |
| Docs / skill map / CHANGELOG | 8 | §5.11, AGENTS/CLAUDE skill row | context-review |
| Plan-final commit | 9 | label + release kind | no tag on branch |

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

---

## Phase `phase-0` — [x]

> **Depends on:** _none (root)_

### Goal

Commit a live inventory of tracked `*.sh` / `*.bash` length hits without
editing any production script or suite.

### Interfaces

- **Consumes:** `check-bash-length.sh` (no-args); tracked `*.sh` / `*.bash`.
- **Produces:** Phase 0 inventory — CHANGELOG table listing every no-args
  hit and every tracked `*.bash`.

### Prerequisites

Plan `2026-08-14-bash-length-backlog-wave-3` landed (`0.4.31`).

> Judge: exempt — housekeeping phase has no testable unit.

### Steps

1. Run `check-bash-length.sh` with no args. Record every file- and
   function-length hit.
2. List tracked `*.bash` with `wc -l`. Note they are currently ungated.
3. Confirm no shebang scripts exist outside `*.sh` / `*.bats` / `*.bash`.
4. Write the inventory table into CHANGELOG under this plan’s Phase 0 heading.
5. Do not edit offender scripts or suites. Do not hand-edit `plans/*.md`.

### Checklist

- [x] CHANGELOG inventory lists every no-args hit and every tracked `*.bash`
- [x] No production `.sh` / `.bash` / `.bats` edited
- [x] Working tree clean after commit
- [x] No annotated release tag created in this phase
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed — N/A: no Swift

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

### Goal

Write the Wave-4 spec that locks `--fixture` / `--dry-run`, fixture-sandbox
rules, D8 staging, `*.bash` gate wiring, and the `/bash-length` skill shape.

### Interfaces

- **Consumes:** Wave 3 spec; Phase 0 inventory.
- **Produces:** `docs/specs/2026-08-14-bash-length-backlog-wave4-design.md`;
  Wave-3 spec follow-on pointer.

### Prerequisites

Phase 0 checklist all `[x]`.

> Judge: exempt — predicates tested by Phase 3/5 bats and Phase 7 no-args gate.

### Steps

1. Write `docs/specs/2026-08-14-bash-length-backlog-wave4-design.md`. Required
   headings: READY bar (Wave-1 D2 verbatim), new CLI (`--fixture`, `--dry-run`),
   default-path freeze, fixture-sandbox vs meta-suite, D8 staging, extract
   layout, `*.bash` gate, `/bash-length` report+sketch, thresholds unchanged.
2. Point the Wave-3 spec follow-on at this plan label and the new spec path.
   Do not rewrite Wave 3 coverage-hole history.
3. CHANGELOG entry for this phase.

### Checklist

- [x] Spec file exists at `docs/specs/2026-08-14-bash-length-backlog-wave4-design.md`
- [x] Spec requires `--fixture` and `--dry-run` and forbids default-path drift
- [x] Wave-3 spec follow-on points at this plan and spec
- [x] `/markdown-review` on the new spec and the Wave-3 follow-on edit; Must-fix fixed
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` — N/A: no `.sh` in this phase
- [x] `code-review` skill (low effort) run; violations fixed — N/A: no Swift

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

### Goal

Extend the length gate to tracked `*.bash` and add the `/bash-length` skill
(report + propose-extract sketch) while the two leftovers are still over cap
so the sketch path has live operands.

### Interfaces

- **Consumes:** Phase 1 spec; `check-bash-length.sh`; git-commit 7b snippet.
- **Produces:** updated checker + 7b filter; `.claude/skills/bash-length/`;
  new `check-bash-length.bats` cases.

### Prerequisites

Phase 1 checklist all `[x]`.

### Judge

- `check-bash-length.sh` with no args lists tracked `*.sh` and `*.bash` and
  still reports the two leftover runners.
- A planted over-cap `*.bash` fixture fails the checker; a clean `*.bash`
  fixture passes.
- git-commit 7b documentation/snippet filters staged `*.sh` and `*.bash`.
- `/bash-length` bundled script exits non-zero on a hit, prints a split
  sketch, and does not write production files.
- `*.bats` still not listed by the no-args checker.

> These must fail (RED) before the implementation steps begin and pass
> (GREEN) after.

### Steps

1. Change `check-bash-length.sh` no-args listing to
   `git ls-files '*.sh' '*.bash'`.
2. Update git-commit Step 7b to pass staged `*.sh` and `*.bash`. Update
   coding-standards §5.11 to name both extensions.
3. Add bats cases for `*.bash` inclusion and for bats-exclusion.
4. Invoke `/skill-creator` for `bash-length`. Bundled script: run the
   checker, print hits, emit a proposed `lib/<stem>-lib.sh` split. Never
   write those files. Tests: smoke + one fixture that expects a sketch and
   a dirty-tree-free workdir.
5. CHANGELOG entry for this phase.

### Checklist

- [x] No-args checker includes `*.bash` and excludes `*.bats`
- [x] git-commit 7b and §5.11 name `*.sh` and `*.bash`
- [x] `.claude/skills/bash-length/` created via `skill-creator` with tests
- [x] `/skill-review` on `bash-length`; Must-fix fixed
- [x] Verified by — `.claude/scripts/tests/check-bash-length.bats` and
      `.claude/skills/bash-length/tests/`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on changed `.sh` / new skill scripts; Must-fix fixed
- [x] `code-review` skill (low effort) run; violations fixed — N/A: no Swift

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

### Goal

Add `.claude/workflows/tests/run-tests.bats` covering current usage plus the
Phase-1 CLI contract, without staging the still-over-cap production file.

### Interfaces

- **Consumes:** Phase 1 spec; `run-tests.sh` usage/header.
- **Produces:** `.claude/workflows/tests/run-tests.bats`. Production
  `run-tests.sh` unstaged (D8).

### Prerequisites

Phase 2 checklist all `[x]`.

### Judge

- Dedicated `run-tests.bats` exists and does not invoke the runner against
  production workflow child suites.
- New-flag `@test`s are present and may `@skip` until Phase 4 removes the
  skip after the CLI exists.
- Production `run-tests.sh` is not in the Phase 3 commit.

> These must fail (RED) before the implementation steps begin and pass
> (GREEN) after.

### Steps

1. Write `run-tests.bats`. Derive `@test`s from current usage plus spec’d
   `--fixture` / `--dry-run`. Skip the new-flag cases until Phase 4.
2. Do not stage `run-tests.sh`.
3. CHANGELOG entry for this phase.

### Checklist

- [x] `run-tests.bats` exists; no meta-suite invocations
- [x] New-flag tests listed (skipped until Phase 4)
- [x] Production `run-tests.sh` not staged
- [x] Verified by — `.claude/workflows/tests/run-tests.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on the new `.bats`; Must-fix fixed
- [x] `code-review` skill (low effort) run; violations fixed — N/A: no Swift

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

### Goal

Add `--fixture` / `--dry-run` to `run-tests.sh`, unskip Phase 3 tests, extract
to ≤300/50, and stage the driver only after it is under the cap.

### Interfaces

- **Consumes:** Phase 3 bats; Phase 1 CLI contract.
- **Produces:** updated `run-tests.sh`; `lib/run-tests-lib.sh`; green
  unskipped `run-tests.bats`.

### Prerequisites

Phase 3 checklist all `[x]`.

### Judge

- Usage/header documents `--fixture <dir>` and `--dry-run`.
- Default (no new flags) matches Wave-3 behavior.
- `--dry-run` and `--fixture` do not drive production child suites.
- `run-tests.bats` exits 0 with new-flag skips removed (READY).
- `check-bash-length.sh` on the driver and `lib/run-tests-lib.sh` exits 0.

> These must fail (RED) before the implementation steps begin and pass
> (GREEN) after. If extract is unsafe, revert and leave `fc8a01c8` open.

### Steps

1. Implement `--fixture` and `--dry-run`. Freeze the default path.
2. Extract oversized logic into `lib/run-tests-lib.sh`.
3. Unskip Phase 3 new-flag tests. Iterate until READY and 300/50.
4. On extract failure: revert, classify `extract-unsafe`, stop this runner.
5. CHANGELOG entry for this phase.

### Checklist

- [x] Default path unchanged
- [x] READY: `run-tests.bats` green and command-complete
- [x] Driver + lib pass `check-bash-length.sh`
- [x] Verified by — `.claude/workflows/tests/run-tests.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on driver, lib, bats; Must-fix fixed
- [x] `code-review` skill (low effort) run; violations fixed — N/A: no Swift

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

### Goal

Add `.claude/skills/project-create/tests/integration-test.bats` covering
current usage plus the Phase-1 CLI contract, without staging the over-cap
production file.

### Interfaces

- **Consumes:** Phase 1 spec; `integration-test.sh` usage/header.
- **Produces:** `integration-test.bats`. Production script unstaged (D8).

### Prerequisites

Phase 4 checklist all `[x]`.

### Judge

- Dedicated bats exists and does not invoke the live archetype matrix as the
  subject under test.
- New-flag `@test`s are present and may `@skip` until Phase 6.
- Production `integration-test.sh` is not in the Phase 5 commit.

> These must fail (RED) before the implementation steps begin and pass
> (GREEN) after.

### Steps

1. Write `integration-test.bats`. Keep existing archetype / `KEEP=1` coverage
   as documentation-only or skipped live cases; do not run the live matrix.
2. Do not stage `integration-test.sh`.
3. CHANGELOG entry for this phase.

### Checklist

- [x] `integration-test.bats` exists; no live-matrix subject
- [x] New-flag tests listed (skipped until Phase 6)
- [x] Production `integration-test.sh` not staged
- [x] Verified by — `.claude/skills/project-create/tests/integration-test.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on the new `.bats`; Must-fix fixed
- [x] `code-review` skill (low effort) run; violations fixed — N/A: no Swift

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

### Goal

Add `--fixture` / `--dry-run` to `integration-test.sh`, unskip Phase 5 tests,
extract `t_macro` / `t_linking` (and file length) to ≤300/50, and stage the
driver only after it is under the cap.

### Interfaces

- **Consumes:** Phase 5 bats; Phase 1 CLI contract.
- **Produces:** updated `integration-test.sh`;
  `.claude/skills/project-create/scripts/lib/integration-test-lib.sh`;
  green unskipped bats.

### Prerequisites

Phase 5 checklist all `[x]`.

### Judge

- Usage/header documents `--fixture <dir>` and `--dry-run`.
- Default (archetypes, `KEEP=1`) matches Wave-3 behavior.
- `--dry-run` / `--fixture` do not run the live matrix.
- `integration-test.bats` exits 0 with new-flag skips removed (READY).
- `check-bash-length.sh` on the driver and lib exits 0.

> These must fail (RED) before the implementation steps begin and pass
> (GREEN) after. If extract is unsafe, revert and leave `72402e65` open.

### Steps

1. Implement `--fixture` and `--dry-run`. Freeze default/archetype/`KEEP=1`.
2. Extract oversized functions into
   `.claude/skills/project-create/scripts/lib/integration-test-lib.sh`.
3. Unskip Phase 5 new-flag tests. Iterate until READY and 300/50.
4. On extract failure: revert, classify `extract-unsafe`, stop this runner.
5. CHANGELOG entry for this phase.

### Checklist

- [x] Default / archetype / `KEEP=1` path unchanged
- [x] READY: `integration-test.bats` green and command-complete
- [x] Driver + lib pass `check-bash-length.sh`
- [x] Verified by — `.claude/skills/project-create/tests/integration-test.bats`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` on driver, lib, bats; Must-fix fixed
- [x] `code-review` skill (low effort) run; violations fixed — N/A: no Swift

---

## Phase `phase-7` — [x]

> **Depends on:** phase-6

### Goal

Close `fc8a01c8` and `72402e65` only when the matching extract is green, and
confirm `check-bash-length.sh` with no args exits 0.

### Interfaces

- **Consumes:** Phase 4/6 outcomes; open bugs `fc8a01c8`, `72402e65`.
- **Produces:** closed bugs (or recorded leftover); CHANGELOG ID table.

### Prerequisites

Phase 6 checklist all `[x]`.

### Judge

- If both extracts were green: `check-bash-length.sh` (no args) exits 0 and
  both bug IDs are absent from `plan-bug-enumerate.sh --kind bug`.
- If a runner was `extract-unsafe`: that bug stays open with a stop comment;
  the other may close.

> These must fail (RED) before the implementation steps begin and pass
> (GREEN) after.

### Steps

1. Re-run no-args `check-bash-length.sh`.
2. Close each bug only when its driver+lib is under 300/50 and its bats are
   READY. Otherwise leave it open with a stop comment.
3. Run `/bash-length` and confirm the report matches the checker (clean, or
   only recorded extract-unsafe leftovers).
4. CHANGELOG ID table.

### Checklist

- [x] No-args `check-bash-length.sh` exits 0, or only recorded extract-unsafe hits remain
- [x] `fc8a01c8` / `72402e65` closed or left open with a stop comment
- [x] `/bash-length` report agrees with the checker
- [x] Verified by — `check-bash-length.sh` and `plan-bug-enumerate.sh --kind bug`
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `/script-review` — N/A unless a script was edited
- [x] `code-review` skill (low effort) run; violations fixed — N/A: no Swift

---

## Phase `phase-8` — [x]

> **Depends on:** phase-7

### Goal

Confirm Wave-4 docs, skill map, and CHANGELOG; no public Swift API.

### Prerequisites

Phase 7 checklist all `[x]`.

> Judge: exempt — documentation and export phase.

### Steps

1. Confirm §5.11 names `*.sh` and `*.bash`. No Vision.md / Swift DocC edits.
2. Add `bash-length` to the AGENTS.md / CLAUDE.md skill map (WHEN-only).
3. Run `/context-review`; resolve Must-fix items. CLAUDE.md stays a map.
4. Confirm `/bash-length` `description:` is WHEN-only, third person, ≤500
   chars.
5. Confirm CHANGELOG entries exist for Phases 0–7; add this phase’s entry.
6. Update the Evolution-series progress table if this plan has a row.
7. Do not stage `plans/INDEX.md`.

### Checklist

- [x] §5.11 names `*.sh` and `*.bash`
- [x] `bash-length` listed in AGENTS.md / CLAUDE.md skill map
- [x] `/context-review` run; all Must-fix items resolved
- [x] Stale skill references removed from CLAUDE.md
- [x] New skills created (invoked skill-creator); CLAUDE.md updated if
      needed — Phase 2 created `/bash-length`; this phase confirms the
      skill-map row
- [x] All new public symbols have DocC comments — N/A: no public Swift API
- [x] Vision.md reflects current API — N/A: no Vision.md / Swift DocC edits
- [x] CHANGELOG entries added for all phases
- [x] Evolution table updated if applicable
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed — N/A: no Swift

---

## Phase `phase-9` — [x]

> **Depends on:** phase-8

### Goal

Create the plan-final commit on the feature branch. The annotated release tag
is not created here.

### Prerequisites

Phase 8 checklist all `[x]`.

> Judge: exempt — commit-and-tag phase has no testable unit.

### Steps

1. `git status` — confirm working tree is clean (or only intentional final files).
2. Stage any files not yet committed.
3. Commit with message naming the plan label, not an invented version:

   ```text
   Plan 2026-08-14-bash-length-backlog-wave-4 · Phase 9 — Commit & Tag

   Fixture CLI and extract for the two leftover runners; *.bash in the
   length gate; /bash-length skill. Release kind: patch (concrete version
   assigned at land).
   ```

4. Do not run `git tag -a` on the feature branch for the release.

### Checklist

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---

## Open Questions

- Exact `--fixture` semantics for `run-tests.sh` (must a fixture contain a
  mini workflow suite, or is an empty/marker tree enough for `--dry-run`
  plus validation tests?) — resolve in Phase 1 spec from the current
  `run-tests.sh` usage/header, not by inventing a second runner protocol.
- Whether `--fixture` is mutually exclusive with `integration-test.sh`
  archetype operands — Phase 1 spec must pick one and bats must lock it.
