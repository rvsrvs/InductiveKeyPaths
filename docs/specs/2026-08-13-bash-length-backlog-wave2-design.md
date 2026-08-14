# Bash Length Backlog — Wave 2 (test-first then split)

**Date:** 2026-08-13
**Status:** Approved — ready for plan-create
**Predecessor:** Plan `2026-08-13-bash-length-backlog-wave-1` (landed `0.4.28`)
**Spec:** Wave 1 design `docs/specs/2026-08-12-bash-length-backlog-wave1-design.md`

---

## Background

Wave 1 classified 29 bash-length bugs as READY or DEFER and split only READY
scripts. The 300/50 gate (`check-bash-length.sh`, git-commit Step 7b,
script-review Step 1, coding-standards §5.11) is unchanged and still has no
grandfathering.

Fourteen DEFER scripts were left untouched. Their length bugs are still open.
Wave 1's follow-on was: write or repair a dedicated green, command-complete
suite *with no production split*, then apply the same mechanical extract.

Two of those fourteen *are* test runners
(`.claude/workflows/tests/run-tests.sh`,
`project-create/scripts/integration-test.sh`). This wave does not write
meta-suites for them. They stay open for Wave 3.

The user constraint is the same as Wave 1: **do not break anything that works
today.** Tests move first. Production code moves only after the Wave-1 READY
bar holds, and only via the Wave-1 extract.

---

## Goals

1. Phase 0 live re-audit of the 14 Wave-1 DEFER rows. Classify each as
   **in-scope**, **runner-out**, or **now-READY**.
2. For every in-scope script, bring a dedicated basename-matched suite to the
   Wave-1 READY bar *before* any production edit. Keep iterating that test
   phase until the bar holds.
3. Then apply the Wave-1 extract (same public driver path + sibling
   `lib/<stem>-lib.sh`). Close the corresponding length bug only after the
   suite is still green and `check-bash-length.sh` is clean on the driver and
   every new helper.
4. If Phase 0 finds a suite already READY, skip that script's test phase and
   only split.

---

## Non-goals (this plan)

- `.claude/workflows/tests/run-tests.sh` and
  `project-create/scripts/integration-test.sh` (Wave 3).
- Absorbing new 300/50 offenders found in Phase 0 (inventory only).
- Changing `check-bash-length.sh` thresholds, git-commit Step 7b, or §5.11.
- Cross-script family extracts.
- Splitting one public CLI into two user-facing commands.
- Swift / SwiftLint work.

---

## READY bar

Unchanged from Wave 1 D2. A script is READY only if all hold at the start of
its split phase (and were the exit condition of its test phase):

1. **Dedicated suite.** A sibling bats file named for the script exists
   (`.claude/scripts/tests/<basename>.bats`, or `<skill>/tests/<basename>.bats`
   for skill-local scripts).
2. **Green.** That suite exits 0.
3. **Command-complete.** Every public subcommand and every documented flag
   appears in at least one `@test`. The command list is taken from the
   script's usage / header comment, not from reading the implementation.
4. **Suite not itself bug-filed.** No open `kind:bug` says this suite is
   broken.

Reason tokens: `ready` / `no-suite` / `suite-red` / `coverage-hole` /
`suite-bug` / `is-a-test-runner` / `extract-unsafe` / `runner-out`.

`extract-unsafe` is new to Wave 2: the test bar held, but the extract was
reverted (suite went red or the move required a behavior change).
`runner-out` is the Phase 0 label for the two excluded test runners.

---

## Inventory (plan Phase 0 output)

Phase 0 writes a table in `CHANGELOG.md` (Phase 0 heading of this plan). Never
hand-edit `plans/*.md`. One row per Wave-1 DEFER length bug, plus any new
300/50 hit (those new hits are listed **out-of-scope**, not absorbed).

| Column | Source |
|---|---|
| Path | live `check-bash-length.sh` / `wc -l` |
| File lines | `wc -l` |
| Worst function + span | auditor function-length lines |
| Dedicated suite path | sibling `.bats` or `NONE` |
| Suite `@test` count | `rg -c '^@test'` |
| Class | `in-scope` / `now-READY` / `runner-out` / `out-of-scope` |
| Reason | one token |

Starting set (Wave-1 Phase 0, 2026-08-13). Phase 0 re-measures.

**Expected in-scope (12):**

| Path | Wave-1 lines | Wave-1 reason |
|---|---:|---|
| `.claude/scripts/session-context-growth.sh` | 1366 | coverage-hole |
| `.claude/skills/plan-archive/scripts/plan-index.sh` | 786 | suite-bug |
| `.claude/scripts/plan-tag-on-merge.sh` | 620 | coverage-hole |
| `.claude/scripts/plan-import.sh` | 584 | suite-red |
| `.claude/skills/session-audit/scripts/session-interrupt-audit.sh` | 417 | no-suite |
| `.claude/scripts/bench-gitbug-cs.sh` | 409 | coverage-hole |
| `.claude/skills/skill-optimize/scripts/score.sh` | 407 | no-suite |
| `.claude/scripts/plan-cutover.sh` | 392 | coverage-hole |
| `.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh` | 378 | suite-red |
| `.claude/skills/skill-review/scripts/check-portability.sh` | 324 | coverage-hole |
| `.claude/scripts/session-subagent-audit.sh` | 319 | coverage-hole |
| `.claude/skills/wiki-maintenance/scripts/wiki-forest-sync.sh` | 128 | no-suite |

**Runner-out (Wave 3):**

| Path | Wave-1 reason |
|---|---|
| `.claude/workflows/tests/run-tests.sh` | is-a-test-runner |
| `.claude/skills/project-create/scripts/integration-test.sh` | is-a-test-runner |

A `now-READY` row means the dedicated suite already meets the bar; that
script's test phase is a recorded skip and its split phase still runs.

---

## Test-phase rules (odd phases)

The production `.sh` is **not** edited in a test phase. No flag adds/removes,
no usage rewrite to shrink the command-complete list, no CLI behavior change.

| Class | Allowed work |
|---|---|
| `coverage-hole` | Add `@test`s for the missing usage-line flags/subcommands. |
| `suite-red` | Fix the existing `.bats` and fixtures until it exits 0 and is command-complete. |
| `suite-bug` | Same as suite-red, including rewriting an unparsable file (`plan-index.bats`). Close the suite bug when the suite is green. |
| `no-suite` | Create the basename-matched `.bats`. If a non-matching suite exists (`test-session-interrupt-audit.bats`), do **not** rename it; add `session-interrupt-audit.bats` and share helpers if needed. |
| `ready` / `now-READY` | Skip this phase. |

**Keep iterating.** The test phase does not skip for in-scope scripts that are
not already READY. Stay on that script until the bar holds. If the usage
surface is undocumented, document the *existing* flags in the header to match
today's CLI — do not invent flags.

Re-apply the READY bar immediately before the matching split phase. If it
failed, you are still in the test phase (do not split).

---

## Split mechanic (even phases)

Unchanged from Wave 1 D3.

**Allowed change.** Move oversized functions into a **flat sibling**
`lib/<stem>-lib.sh`. Shared driver `.claude/scripts/foo.sh` →
`.claude/scripts/lib/<stem>-lib.sh`. Skill-local driver →
`.claude/skills/<skill>/scripts/lib/<stem>-lib.sh`. Do **not** create
`lib/<basename>/` directories. If one lib exceeds 300 lines, add another
focused `*-lib.sh`. The driver keeps:

- the same path
- the same shebang, usage, flags, exit codes, and stdout/stderr contract
- the role of the **only** public entry point

Source with `SCRIPT_DIR` from `BASH_SOURCE`, then
`source "$SCRIPT_DIR/lib/<stem>-lib.sh"`. Libraries are source-only: no
`set -e`; `_STEM_LIB_SOURCED` guard; do not clobber `SCRIPT_DIR`. Shared
`.claude/scripts/` helpers do **not** locate themselves via
`git rev-parse --show-toplevel`. Update every test that sources or
fixture-copies libs. No new public CLI.

**Fail-closed (Wave 1 D5).** If the extract would require a behavior change,
or the dedicated suite goes red: **revert the extract**. Do not rewrite tests
to match a new contract. Record `extract-unsafe`, leave the length bug open,
continue to the next script.

**Done for a successful split.**

1. Dedicated bats still exits 0.
2. `check-bash-length.sh` on the driver **and** every new helper exits 0.
3. No new public symbols.
4. That file's length `kind:bug` is closed.

---

## Plan shape

Two phases per in-scope script, size-descending on Phase 0 live line counts.
Odd = tests only (`now-READY` → recorded skip, no test edits). Even =
extract. A fail-closed extract is a revert plus `extract-unsafe`, not a
skipped attempt.

Expected pairs (Wave-1 sizes; Phase 0 re-orders if counts moved):

| Phases | Script |
|---|---|
| 0 | Live re-audit + inventory in `CHANGELOG.md`. No production or test edits. |
| 1–2 | `session-context-growth.sh` |
| 3–4 | `plan-index.sh` |
| 5–6 | `plan-tag-on-merge.sh` |
| 7–8 | `plan-import.sh` |
| 9–10 | `session-interrupt-audit.sh` |
| 11–12 | `bench-gitbug-cs.sh` |
| 13–14 | `score.sh` |
| 15–16 | `plan-cutover.sh` |
| 17–18 | `plan-final-tag.sh` |
| 19–20 | `check-portability.sh` |
| 21–22 | `session-subagent-audit.sh` |
| 23–24 | `wiki-forest-sync.sh` |
| 25 | Exports / CHANGELOG. Confirm runners unmodified. |
| 26 | Commit & Tag (no annotated tag on the feature branch). |

**Release:** patch.

`N` is not fixed if Phase 0 drops a row (`now-READY` still keeps the split
phase) or re-orders by live size. Runners never get a pair.

---

## Success

- Every in-scope script has a READY dedicated suite.
- Every successful split is ≤300/50 (file and functions); its suite is still
  green; its length bug is closed.
- Runner scripts and `extract-unsafe` leftovers are unmodified (except
  inventory listing) and their length bugs stay open for Wave 3.
- New 300/50 hits found in Phase 0 were listed, not absorbed.
- Public CLIs, flags, exit codes, and stdout of split scripts are unchanged.
- Gate wiring and thresholds are unchanged.

---

## Follow-on (not this plan)

**Wave 3 — test runners and leftovers.** Plan
`2026-08-14-bash-length-backlog-wave-3`, spec
`docs/specs/2026-08-14-bash-length-backlog-wave3-design.md`. CLI-contract
dedicated bats plus fixture sandbox (not a meta-suite and not an exemption)
for `run-tests.sh` and `integration-test.sh`; any `extract-unsafe` or new
300/50 hits deferred by Phase 0.

---

## Decisions

| ID | Decision |
|---|---|
| D1 | Wave 2 is test-first then split for the 12 non-runner DEFER scripts, not tests-only and not a later third wave for those 12. |
| D2 | READY bar is Wave 1 D2 unchanged. |
| D3 | Split style is Wave 1 D3 unchanged (`lib/<stem>-lib.sh`). |
| D4 | Phase order among in-scope scripts is size-descending. Two phases per script. |
| D5 | Test phase: keep iterating until READY. Split phase: fail-closed revert (`extract-unsafe`). |
| D6 | Test runners are out (`runner-out` → Wave 3). |
| D7 | Phase 0 is a live re-audit. `now-READY` skips the test phase only. New offenders are not absorbed. |

### D1 — Packaging

One plan that only writes tests would leave the gate blocking the same 12
files. One plan that force-splits without tests repeats the Wave-1 reject.
Test-then-split in one plan matches the Wave-1 follow-on.

### D5 — Asymmetric fail-closed

A missing or red suite is a solvable test-debt problem; the test phase stays
on it. An extract that changes behavior is not solvable inside a length
plan; revert and leave the bug open.

### D6 — Runners

A basename-matched bats that drives a test runner is a meta-suite. That
design is deferred rather than weakening D2 for two files.

### D7 — Live re-audit

Suites may have been patched since 2026-08-13. Re-running the bar avoids a
wasted test phase. Absorbing new offenders would make the plan size unknown
and mix unrelated scripts into a 12-script wave.

---

## Risks

| Risk | Likelihood | Mitigation |
|---|---|---|
| `plan-index.bats` rewrite is large | High | Test phase 3 may rewrite the file; production `plan-index.sh` stays frozen until phase 4. |
| Keep-iterating stalls the wave on one suite | Med | Required. Do not skip to the next script. Finish the test phase (suite READY) before the matching split phase starts. |
| Header "documentation" used to shrink the CLI | Med | Header may only describe flags that already exist; no flag removal. |
| Extract breaks `BASH_SOURCE` / `SCRIPT_DIR` | Med | Revert, `extract-unsafe`, do not fix-forward. |
| Non-matching interrupt-audit suite is forgotten | Low | Add `session-interrupt-audit.bats`; do not rename the existing file. |
