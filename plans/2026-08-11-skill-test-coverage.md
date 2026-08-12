# Skill Test Coverage: Enforcement + Creation Guidance

> **Release:** patch
> **Landed:** 0.4.23
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

`skill-review` has no gate for test coverage of bundled scripts, `skill-creator` never
prompts for test scaffolding, and the SDO rule cannot detect descriptions that have lost
all trigger phrases. Nine skills ship untested scripts today. This plan closes all three
gaps: new signals and a `test-coverage` rule family make untested or failing script suites
Must-fix findings; a `DESCRIPTION_TRIGGER_DENSITY` signal makes trigger-phrase drift a
Must-fix SDO finding; `skill-creator` generates a fail-closed test scaffold alongside every
new script; and a `node`-based structural validator makes workflow `meta` shape checking
deterministic and cheap. All nine untested skills are backfilled with real tests before the
enforcement rule lands.

### Delivered vs. deferred

| Area | Prior plan end state | This plan end state |
|---|---|---|
| Script test coverage | No gate in skill-review; script-review flags at commit time only | Must-fix finding for any skill with untested scripts or failing suite |
| Prose trigger validation | No trigger-density signal; SDO rule only checks form and length | `DESCRIPTION_TRIGGER_DENSITY` signal; density=0 is a Must-fix SDO finding |
| Workflow validation | Parse gate (`node --check`) only; no deterministic meta shape check | `validate-workflow-meta.sh`; deterministic meta validation in workflow-review pre-flight |
| skill-creator guidance | No test scaffolding in creation guidance | Tests scaffold generated with scripts; `false` stub fails closed until filled in |
| Backfill | 9 skills with scripts but no tests | All 9 backfilled with smoke + real behavior tests before enforcement lands |

### Unchanged behaviors

- All existing `skill-signals.sh` signals continue to produce the same output for skills
  that already conform.
- The `skill-review` workflow verdict is unchanged for skills that already pass all
  existing rule families.
- All existing bats tests in `skill-review/tests/` continue to pass.
- `workflow-review` LLM dispatch logic is unchanged; this plan adds only a pre-flight step.
- All `check-rule-families-sync.sh` invariants continue to hold.

---

## Non-Goals

- LLM-based behavioral testing of skill descriptions (does the model actually select this skill
  for a given user message) — out of scope; DESCRIPTION_TRIGGER_DENSITY is deterministic only.
- Full integration-test harness for workflows (requires live harness runtime) — deferred to
  bug f38d50b.
- Test coverage enforcement for shared `.claude/scripts/` (covered by script-review at commit
  time; this plan scopes to skill-local scripts only).
- Changing any existing rule severity thresholds.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Backfill tests for complex scripts (e.g. xcode-build-expert) require heavy fixture setup | Med | Split backfill across two phases; complex skills in Phase 4, simpler in Phase 3 |
| `skill-signals.sh` running tests (side effect) slows reviews with large suites | Low | 30 s timeout hard-cap; signal skips if runner absent — no blocking for clean skills |
| `validate-workflow-meta.sh` extraction fails for unusual `meta` patterns | Low | Use `node -e` with full harness stubs; regression-test against all 11 shipped workflows before landing |
| New test-coverage rule immediately flags existing skills that gain scripts after Phase 5 but before Phase 6 | Low | Phase 5 backfill and Phase 6 enforcement wiring are in the same plan; commit order within plan prevents the window |

---

## Global Constraints

- Bash-5 only: `#!/opt/homebrew/bin/bash`, `set -euo pipefail` on every script.
- No Python, Perl, or Node-executed logic in bash scripts — awk/grep only; `node` is used
  only in `validate-workflow-meta.sh` which is explicitly a node-executed validator.
- No `mapfile`/`readarray` in raw Bash-tool invocations (use `while read`).
- All test suites: `bats` for skill-local scripts; custom bash runner for `workflows/tests/`.
- Portability: scripts derive `REPO` from `git rev-parse --show-toplevel`; no hardcoded paths.
- `Package.swift` untouched — no Swift changes in this plan.

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | All test-coverage findings are Must-fix | Consistent with project's zero-tolerance stance on gate conditions; Should-fix findings are ignored in practice | Should-fix (advisory); Must-fix (blocking) | Must-fix for all four conditions: absent tests/, missing .bats per script, absent runner, failing suite |
| D2 | Tests execute during skill-signals.sh | Static existence check alone is insufficient — a suite that exists but always fails is as bad as no suite | Existence-only signal; execution signal with timeout; execution delegated to LLM agent | Execution signal with 30 s timeout; silent skip when runner absent |
| D3 | Workflow meta validation via node (not bats) | Workflows use harness-injected globals and cannot be unit-tested standalone | Full integration test (impractical); bats with stubs (complex); node -e with stubbed globals | node -e with all harness globals stubbed to no-ops; validates pure literal meta shape |
| D4 | skill-creator stubs use `false` (not `skip`) | `skip` in bats reports as passed — the suite would report TESTS_PASS=1 before any real test is written | skip (hides gap); false (immediately fails until replaced) | `false` stub makes the suite fail from birth; smoke test passes; author must replace false |

### D1 — All test-coverage findings are Must-fix

The existing project convention is that quality gates are either hard (Must-fix) or not gates
at all. Should-fix findings in skill-review are surfaced but routinely deferred, meaning a
Should-fix for "no tests" would never get resolved. Since the goal is to close the coverage
gap, all four test-coverage conditions are Must-fix.

### D2 — Tests execute during skill-signals.sh

A skill that has `tests/run-tests.sh` but whose tests always fail is functionally equivalent
to having no tests. The 30 s timeout is sufficient for all existing bats suites (all run in
under 2 s) and prevents a runaway suite from blocking skill-review indefinitely. The signal
silently skips when no runner is found, so skills without scripts are unaffected.

### D3 — Workflow meta validation via node (not bats)

Workflow scripts use harness-injected globals (`agent`, `parallel`, `pipeline`, `phase`,
`log`, `budget`, `args`) that do not exist in a bare Node.js environment. Stubbing these to
no-ops and evaluating only the `export const meta = { ... }` block allows deterministic
extraction and shape validation without the full harness. The approach is validated against
all 11 shipped workflows in Phase 6.

### D4 — skill-creator stubs use `false` (not `skip`)

bats's `skip` directive marks the test as skipped rather than failed. A suite containing
only a smoke test (passing) and a skipped behavior test reports exit 0, which would set
`TESTS_PASS=1` and satisfy the enforcement gate before any real behavior has been tested.
`false` forces the suite to exit non-zero until the author replaces the stub with a real
assertion, keeping the gate honest.

---

## Architectural Notes

The `test-coverage` rule is a tenth enforceable rule family in `skill-review`. It follows
the established per-family pattern: one file in `references/rules/`, consumed by one agent in
the workflow fan-out, signals from `skill-signals.sh`. The `check-rule-families-sync.sh`
script enforces that `RULE_FAMILIES` in `skill-review.js` and `skill-review.rhai` stay in
lockstep with `references/rules/*.md` filenames — the new file is picked up automatically.

`skill-signals.sh` gains a side-effectful step (test execution) for the first time. This is
bounded and intentional: the signal only runs when `tests/run-tests.sh` is present, with a
hard 30 s timeout. It does not change the signal script's exit code contract (0 on success,
any per-signal failure reflected in the signal value, not the exit code).

`validate-workflow-meta.sh` is a shared `.claude/scripts/` script (not skill-local) because
it is used by both `workflow-review` (as a pre-flight step) and `workflows/tests/run-tests.sh`
(as a regression suite). Shared scripts follow the executable-header convention and appear in
`scripts/INDEX.md`.

---

## Traceability

| Goal | Phase(s) | Key artifacts | Verification |
|---|---|---|---|
| skill-review flags untested scripts | 2, 5 | `SCRIPTS_WITHOUT_TESTS` signal, `test-coverage.md` rule, `RULE_FAMILIES` wiring | `skill-signals.bats` new cases; skill-review run on a fixture with an untested script |
| skill-review flags failing suites | 2, 5 | `TESTS_PASS` signal, broken-bats fixture | `skill-signals.bats` negative fixture |
| New skills born with test scaffold | 7 | `skill-creator` Step 2/3 prose additions | skill-creator self-run on a toy skill; verify generated scaffold fails with false stub |
| Trigger-phrase drift caught | 1 | `DESCRIPTION_TRIGGER_DENSITY` signal, `sdo.md` new row | `skill-signals.bats` conformant/capability fixtures |
| All 9 untested skills backfilled | 3, 4 | `tests/` directories per skill | `run-tests.sh` passes for each backfilled skill |
| Workflow meta validated deterministically | 6 | `validate-workflow-meta.sh`, `workflows/tests/run-tests.sh` integration, `workflow-review` pre-flight | Validator passes against all 11 shipped workflows |

---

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



---

## Phase `phase-1` — [x]

> **Depends on:** phase-0



---

## Phase `phase-2` — [x]

> **Depends on:** phase-1



---

## Phase `phase-3` — [x]

> **Depends on:** phase-2



---

## Phase `phase-4` — [x]

> **Depends on:** phase-3



---

## Phase `phase-5` — [x]

> **Depends on:** phase-4



---

## Phase `phase-6` — [x]

> **Depends on:** phase-5



---

## Phase `phase-7` — [x]

> **Depends on:** phase-6



---

## Phase `phase-8` — [x]

> **Depends on:** phase-7



---

## Phase `phase-9` — [x]

> **Depends on:** phase-8

Run `plan-land-prep.sh`, push the branch, open the PR.

Phase 8 checklist all `[x]`.

> Judge: exempt — land-prep phase has no testable unit; correctness verified by the PR itself.

### Steps

1. Confirm the working tree is clean (`git status`).
2. Run land-prep:
   ```bash
   /opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-land-prep.sh" \
     --plan 2026-08-11-skill-test-coverage --final-phase 9
   ```
   Record the emitted `PLAN_LABEL=` and `PROSPECTIVE_VERSION=`.
3. Run `/git-push` to push the branch.
4. Run `/gh-pr-create` to open the merge-ready PR.
5. Stop with the standard message:
   > Review clean → **ready for your merge.** PR: <URL>. Prospective version: <X.Y.Z>.
   > Claude does not merge and does not push `master`. After you squash-merge, tell me "merged"
   > and the bot will run `plan-tag-on-merge.sh` to push the annotated tag ref on the merge commit.

### Checklist

- [x] Working tree clean before land-prep
- [x] `plan-land-prep.sh` exits 0; `PROSPECTIVE_VERSION` recorded
- [x] Branch pushed to `origin`
- [x] PR open and URL recorded
- [x] Stopped with standard land-prep stop message
