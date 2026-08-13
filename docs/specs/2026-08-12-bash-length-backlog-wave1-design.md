# Bash Length Backlog — Wave 1 (READY scripts only)

**Date:** 2026-08-12
**Status:** Approved — ready for plan-create
**Predecessor:** Plan `2026-08-12-bash-and-swift-size-limit-enforcement` (gate + 29 P3 bugs; no splits)

---

## Background

Plan `2026-08-12-bash-and-swift-size-limit-enforcement` landed a mechanical 300-line /
50-line bash gate (`check-bash-length.sh`, `git-commit` Step 7b, `script-review` Step 1,
coding-standards §5.11) and filed one `kind:bug` per pre-existing offender. A live
no-args audit still reports those 29 files. None have been resized.

The gate has **no grandfathering**: the first time an offender is staged, the commit
fails. Repairing them is therefore load-bearing for any later edit of those scripts.

The user constraint that dominates this design: **do not break anything that works
today.** A length-only refactor with a red or incomplete suite is not an acceptable
risk. §5.7 already requires a `tests/` suite that proves behavior; this design uses
that requirement as a *precondition* for moving code, not as a follow-up.

---

## Goals

1. Classify all 29 length-bug scripts as **READY** or **DEFER** against a documented bar.
2. Mechanically split every READY script so `check-bash-length.sh` is clean on the
   driver and every new helper, **without** changing public CLI, flags, exit codes,
   or stdout.
3. Close the corresponding `kind:bug` only after the existing dedicated suite is still
   green and the length gate is clean.
4. Leave every DEFER script untouched (except listing it in the inventory).

---

## Non-goals (this plan)

- Writing new test suites, or repairing a broken existing suite.
- Changing git-commit Step 7b, `check-bash-length.sh` thresholds, or §5.11.
- Cross-script “family extracts” that shrink several `plan-*` files at once.
- Splitting one public CLI into two user-facing commands.
- Swift / SwiftLint work.
- Wave 2 (test-first then split for DEFER scripts). Mentioned only as a follow-on.

---

## READY bar

A script is **READY** only if all of the following hold at plan start **and**
immediately before its split phase:

1. **Dedicated suite.** A sibling bats file named for the script exists
   (`.claude/scripts/tests/<basename>.bats`, or `<skill>/tests/<basename>.bats` for
   skill-local scripts).
2. **Green.** That suite exits 0 today (not merely “a `.bats` file exists”).
3. **Command-complete.** Every public subcommand and every documented flag appears
   in at least one `@test`. The command list is taken from the script’s usage /
   header comment, not from reading the implementation.
4. **Suite not itself bug-filed.** No open `kind:bug` says this suite is broken
   (example: `plan-index.bats` parse failure → `plan-index.sh` is DEFER even though
   a large bats file exists).

Otherwise the script is **DEFER**, with a one-line reason (`no-suite` / `suite-red` /
`coverage-hole` / `suite-bug` / `is-a-test-runner`).

Classification is **re-run** before each split. A script that fails the bar mid-plan
is skipped, not force-split.

---

## Inventory (plan Phase 0 output)

Phase 0 writes a table in `CHANGELOG.md` (Phase 0 heading of this plan) — an
ordinary file, not a `plans/*.md` projection. Optional mirror: the same table
in the phase-0 git-bug comment via `plan-reimport.sh` then `plan-project.sh`.
Never hand-edit `plans/*.md`. One row per length bug:

| Column | Source |
|---|---|
| Path | live `check-bash-length.sh` / `wc -l` |
| File lines | `wc -l` |
| Worst function + span | auditor function-length lines |
| Dedicated suite path | sibling `.bats` or `NONE` |
| Suite `@test` count | `rg -c '^@test'` |
| READY / DEFER | bar above |
| DEFER reason | one token |

The live 2026-08-12 audit (pre-classification) is the starting set. Function-only
offenders (file already ≤300) are still in scope if READY — they only need the
oversized function extracted.

Likely DEFER *before* formal classification (informational, Phase 0 confirms):

| Script | Why |
|---|---|
| `plan-index.sh` | dedicated suite exists but is bug-filed as unparsable |
| `wiki-forest-sync.sh` | no dedicated bats |
| `.claude/workflows/tests/run-tests.sh` | the runner itself; no dedicated suite |
| `project-create/scripts/integration-test.sh` | it *is* a test; no meta-suite |
| `skill-optimize/scripts/score.sh` | no `score.bats` (only sibling skill tests) |

Largest READY *candidates* if their suites are green and command-complete:

| Script | Lines | Worst function |
|---|---:|---|
| `session-context-growth.sh` | 1366 | `_subagent_summary` 216 |
| `plan-bug.sh` | 726 | `cmd_import` 137 |
| `plan-project.sh` | 684 | `render_plan` 87 |
| `plan-tag-on-merge.sh` | 620 | `wiki_archive_plan` 67 |
| `plan-import.sh` | 584 | `import_one` 124 |

Phase 0 may move any of these to DEFER. That is expected, not a plan failure.

---

## Split mechanic (per READY script)

One implement phase per READY script, **size-descending** (worst file-line count
first among READY).

**Allowed change.** Move oversized functions into a **flat sibling**
`lib/<stem>-lib.sh` (AIPrompts Scripter/Linter; same as existing
`.claude/scripts/lib/*.sh`). Shared driver `.claude/scripts/foo.sh` →
`.claude/scripts/lib/<stem>-lib.sh`. Skill-local driver →
`.claude/skills/<skill>/scripts/lib/<stem>-lib.sh`. Do **not** create
`lib/<basename>/` directories. If one lib exceeds 300 lines, add another
focused `*-lib.sh`. The driver keeps:

- the same path (call sites in skills, hooks, and other scripts stay valid)
- the same shebang, usage, flags, exit codes, and stdout/stderr contract
- the role of the **only** public entry point

Source with `SCRIPT_DIR` from `BASH_SOURCE`, then
`source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libraries are source-only: no `set -e`;
`_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Shared
`.claude/scripts/` helpers do **not** locate themselves via
`git rev-parse --show-toplevel`. Update every test that sources or fixture-copies
libs. No new public CLI. No flag adds/removes. No stdout format change.

**Fail-closed.** If the extract would require a behavior change, or the dedicated
suite goes red, **stop and DEFER**. Do not “fix forward” by changing semantics or
rewriting tests to match a new contract.

**Done for that script.**

1. Existing dedicated bats still exits 0.
2. `check-bash-length.sh` on the driver **and** every new helper exits 0.
3. No new public symbols (no new top-level script on `PATH` / no new skill entry).
4. That file’s `kind:bug` is closed.

---

## Plan shape

| Phase | Work |
|---|---|
| 0 | Live re-audit + READY/DEFER inventory in `CHANGELOG.md` (not a hand-edit of `plans/*.md`). No production splits. |
| 1…N | One READY script per phase, size-descending, fail-closed. |
| Final | Re-run `check-bash-length.sh` on the touched set; confirm every DEFER bug is still open and those files are unmodified vs Phase 0; CHANGELOG. |

`N` is the Phase 0 READY count. It is not fixed in this spec.

---

## Success

- Every Wave-1 READY script is ≤300/50 (file and functions).
- Each of those scripts’ original dedicated suite is still green.
- Each corresponding length bug is closed.
- No DEFER script was modified except by the inventory listing.
- Public CLIs, flags, exit codes, and stdout of split scripts are unchanged.

---

## Follow-on (not this plan)

**Wave 2 — test-first then split.** For each DEFER script: write or repair a
dedicated green, command-complete suite *with no production split*, then apply
the same mechanical extract. That is a separate plan after Wave 1 lands.

---

## Decisions

| ID | Decision |
|---|---|
| D1 | Wave packaging: READY scripts first; DEFER wait for a later plan. |
| D2 | READY bar: dedicated suite + green + every public command/flag covered + suite not itself bug-filed. |
| D3 | Split style: mechanical driver + flat sibling `lib/<stem>-lib.sh`; no new public CLI. |
| D4 | Phase order among READY: size-descending. |
| D5 | Fail-closed: suite red or behavior change → DEFER, do not fix-forward. |
