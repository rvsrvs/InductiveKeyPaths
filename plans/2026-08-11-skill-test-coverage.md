# Skill Test Coverage: Enforcement + Creation Guidance

> **Release:** patch
> **Landed:** 0.4.24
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

### Goal

Confirm the working tree is clean and the branch is current before Phase 1.

### Prerequisites

Prior plan's final phase checklist complete `[x]`.

> Judge: exempt — housekeeping phase has no testable unit.

### Steps

1. Run `git status` — confirm working tree is clean (design doc committed in prior step).
2. Run `enforce-worktree-branch.sh --preflight --rebase` — confirm branch is current with
   `origin/master`.
3. Read `.claude/learnings.md` — note any lessons applicable to bash signal scripting or bats.

### Checklist

- [x] Working tree clean
- [x] Branch current with origin/master
- [x] No annotated release tag created in this phase

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

### Goal

Add a `DESCRIPTION_TRIGGER_DENSITY` signal to `skill-signals.sh` and a corresponding
Must-fix row to `references/rules/sdo.md`, with bats test coverage.

### Interfaces

- **Consumes:** `skill-signals.sh` (extend), `references/rules/sdo.md` (extend),
  `tests/skill-signals.bats` (extend), `tests/fixtures/` (extend)
- **Produces:** `DESCRIPTION_TRIGGER_DENSITY` signal output in `skill-signals.sh`;
  new Must-fix row in `sdo.md`; three new bats test cases

### Prerequisites

Phase 0 checklist all `[x]`.

> Judge: three bats test cases pass (conformant fixture ≥ 1, capability fixture = 0,
> regression on skill-review itself ≥ 1).

### Steps

1. Add `DESCRIPTION_TRIGGER_DENSITY` to `skill-signals.sh`:

   Extract the `description:` frontmatter value with `awk` (between `---` delimiters,
   first match of `^description:`). Count matches of the patterns:
   `"This skill should be used when"`, `"when the user "`, `"when asked to"`.
   Emit `DESCRIPTION_TRIGGER_DENSITY=<count>`.

2. Add a fixture `tests/fixtures/capability-desc/SKILL.md` — a minimal SKILL.md whose
   `description:` is a capability summary with no trigger phrases.

3. Add three test cases to `tests/skill-signals.bats` (these are the test names; implement
   each with a real assertion using the fixtures created in Steps 1–2):

   ```bash
   @test "DESCRIPTION_TRIGGER_DENSITY: conformant description fires >= 1" { :; }
   @test "DESCRIPTION_TRIGGER_DENSITY: capability description fires 0" { :; }
   @test "DESCRIPTION_TRIGGER_DENSITY regression: skill-review itself >= 1" { :; }
   ```

4. Add one row to `references/rules/sdo.md`:

   ```markdown
   | `DESCRIPTION_TRIGGER_DENSITY=0` | Must fix — description contains no trigger phrases |
   ```

5. Run `tests/run-tests.sh` — all three new cases must pass.

### Checklist

- [x] `DESCRIPTION_TRIGGER_DENSITY` signal emitted by `skill-signals.sh`
- [x] `tests/fixtures/capability-desc/SKILL.md` added
- [x] Three bats cases added and passing
- [x] `sdo.md` new row added
- [x] `/script-review` run on `skill-signals.sh`; zero Must-fix findings
- [x] `/markdown-review` run on `references/rules/sdo.md`; zero Must-fix findings
- [x] `swiftformat .` run; no changes
- [x] `swiftlint` reports zero violations
- [x] `tests/run-tests.sh` exits 0

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

### Goal

Add three test-coverage signals to `skill-signals.sh`, create `references/rules/test-coverage.md`,
add four bats test cases, and add a broken-suite fixture.

### Interfaces

- **Consumes:** `skill-signals.sh` (extend), `references/rules/` (extend),
  `tests/skill-signals.bats` (extend), `tests/fixtures/` (extend)
- **Produces:** `SCRIPTS_WITHOUT_TESTS`, `TESTS_RUNNER_EXISTS`, `TESTS_PASS` signals;
  `references/rules/test-coverage.md`; broken-bats fixture; four new bats cases

### Prerequisites

Phase 1 checklist all `[x]`.

> Judge: four bats test cases pass (`TESTS_RUNNER_EXISTS=1`, `TESTS_PASS=1`,
> `SCRIPTS_WITHOUT_TESTS=0` on skill-review itself; `TESTS_PASS=0` on broken-suite fixture).

### Steps

1. Add to `skill-signals.sh`:

   - `SCRIPTS_WITHOUT_TESTS`: count `scripts/*.sh` files with no matching `.bats` file
     under `tests/` (basename without `.sh` suffix must appear in at least one `.bats`
     filename under `tests/`).
   - `TESTS_RUNNER_EXISTS`: `1` if `tests/run-tests.sh` exists, `0` otherwise.
   - `TESTS_PASS`: if `TESTS_RUNNER_EXISTS=1`, run
     `timeout 30 /opt/homebrew/bin/bash tests/run-tests.sh >/dev/null 2>&1`
     and emit `1` on exit 0, `0` on non-zero or timeout. If `TESTS_RUNNER_EXISTS=0`,
     emit `—` (no runner).

2. Add `tests/fixtures/broken-suite/` — a minimal skill with `scripts/` + `tests/` where
   `tests/run-tests.sh` is a valid bats runner but `tests/broken.bats` contains a `false`
   assertion, ensuring `TESTS_PASS=0`.

3. Add four bats cases to `tests/skill-signals.bats`:
   - `TESTS_RUNNER_EXISTS=1` for skill-review (has a runner).
   - `TESTS_PASS=1` for skill-review (suite passes).
   - `SCRIPTS_WITHOUT_TESTS=0` for skill-review (all scripts covered).
   - `TESTS_PASS=0` for the broken-suite fixture.

4. Write `references/rules/test-coverage.md`:

   ```markdown
   # Test Coverage

   | Condition | Severity |
   |---|---|
   | `scripts/` exists, `tests/` absent | Must fix |
   | Any script in `scripts/` has no matching `.bats` | Must fix (named per script) |
   | `TESTS_RUNNER_EXISTS=0` but `tests/` exists | Must fix (runner absent) |
   | `TESTS_PASS=0` | Must fix |
   ```

5. Confirm `check-rule-families-sync.sh` exits non-zero reporting `test-coverage` as the
   one unsynced entry — this is the expected pre-Phase-5 state. Do not add `test-coverage`
   to `RULE_FAMILIES` yet; backfill must land first.

6. Run `tests/run-tests.sh` — all four new cases must pass.

### Checklist

- [x] Three new signals emitted by `skill-signals.sh`
- [x] `tests/fixtures/broken-suite/` added
- [x] Four bats cases added and passing
- [x] `references/rules/test-coverage.md` written
- [x] `check-rule-families-sync.sh` exits non-zero with `test-coverage` as the one unsynced entry
- [x] `/script-review` run on `skill-signals.sh`; zero Must-fix findings
- [x] `/markdown-review` run on `references/rules/test-coverage.md`; zero Must-fix findings
- [x] `swiftformat .` run; no changes
- [x] `swiftlint` reports zero violations
- [x] `tests/run-tests.sh` exits 0

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

### Goal

Write real tests for `code-review`, `coding-standards`, `issue-create`, and `issue-review`.

### Interfaces

- **Consumes:** scripts in each skill's `scripts/` directory
- **Produces:** `tests/run-tests.sh` + `tests/<name>.bats` for each of the four skills;
  each suite has smoke + ≥ 1 real behavior assertion per script

### Prerequisites

Phase 2 checklist all `[x]`.

> Judge: run-tests.sh exits 0 for code-review, coding-standards, issue-create, issue-review.

### Steps

For each skill (`code-review`, `coding-standards`, `issue-create`, `issue-review`):

1. Read `scripts/<name>.sh` — understand what each script does and what inputs it accepts.
2. Write `tests/run-tests.sh` (standard bats runner pattern).
3. Write `tests/<name>.bats` per script with:
   - `@test "smoke: <name> exits cleanly"` — run the script with no args or `--help`;
     assert `status -eq 0` or the documented non-zero (e.g. usage error).
   - `@test "behavior: <name> — <specific behavior>"` — a real assertion using a fixture
     input that exercises the script's main path and checks expected output or side effect.
   - No `false` stubs — all tests are real.
4. Run `tests/run-tests.sh` for that skill — passes before moving to the next.

### Checklist

- [x] `code-review/tests/` added; suite passes
- [x] `coding-standards/tests/` added; suite passes
- [x] `issue-create/tests/` added; suite passes
- [x] `issue-review/tests/` added; suite passes
- [x] `/script-review` run on each new `run-tests.sh` and `.bats` file; zero Must-fix findings
- [x] `swiftformat .` run; no changes
- [x] `swiftlint` reports zero violations

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

### Goal

Write real tests for `phase-review`, `plan-create`, `skill-graph`, `verify`, and
`xcode-build-expert`.

### Interfaces

- **Consumes:** scripts in each skill's `scripts/` directory
- **Produces:** `tests/run-tests.sh` + `tests/<name>.bats` for each of the five skills

### Prerequisites

Phase 3 checklist all `[x]`.

> Judge: run-tests.sh exits 0 for phase-review, plan-create, skill-graph, verify, xcode-build-expert.

### Steps

Same process as Phase 3, applied to: `phase-review`, `plan-create`, `skill-graph`,
`verify`, `xcode-build-expert`.

For skills whose scripts make network calls or depend on external state (e.g.
`xcode-build-expert`), use fixture files or environment-variable overrides to isolate
the test from live system state.

### Checklist

- [x] `phase-review/tests/` added; suite passes
- [x] `plan-create/tests/` added; suite passes
- [x] `skill-graph/tests/` added; suite passes
- [x] `verify/tests/` added; suite passes
- [x] `xcode-build-expert/tests/` added; suite passes
- [x] `/script-review` run on each new `run-tests.sh` and `.bats` file; zero Must-fix findings
- [x] `swiftformat .` run; no changes
- [x] `swiftlint` reports zero violations

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

### Goal

Add `test-coverage` to `RULE_FAMILIES` in `skill-review.js` and `skill-review.rhai`, add
the row to `references/criteria.md`, and verify `check-rule-families-sync.sh` exits 0.

### Interfaces

- **Consumes:** `skill-review.js`, `skill-review.rhai`, `references/criteria.md`,
  `scripts/check-rule-families-sync.sh`, `tests/check-rule-families-sync.bats`
- **Produces:** `test-coverage` wired into the workflow fan-out; sync check clean

### Prerequisites

Phase 4 checklist all `[x]` (all backfill complete — enforcement must find a clean corpus).

> Judge: `check-rule-families-sync.sh` exits 0; `check-rule-families-sync.bats` passes.

### Steps

1. Add `'test-coverage'` to the `RULE_FAMILIES` array in `skill-review.js`.
2. Append `#{ key: "test-coverage", title: "Test coverage" }` to the `RULE_FAMILIES` array in `skill-review.rhai`.
3. Add a row to `references/criteria.md` rule-families table:

   ```markdown
   | Test coverage | `references/rules/test-coverage.md` |
   ```

4. Run `scripts/check-rule-families-sync.sh` — must exit 0.
5. Run `tests/check-rule-families-sync.bats` — must pass.
6. Run `tests/run-tests.sh` — full suite must pass.

### Checklist

- [x] `test-coverage` in `skill-review.js` `RULE_FAMILIES`
- [x] `#{ key: "test-coverage", title: "Test coverage" }` appended to `skill-review.rhai` `RULE_FAMILIES`
- [x] `skill-review.rhai` change validated (diff reviewed; `#{ key:, title: }` shape matches existing entries)
- [x] `references/criteria.md` row added
- [x] `check-rule-families-sync.sh` exits 0
- [x] `check-rule-families-sync.bats` passes
- [x] `tests/run-tests.sh` exits 0
- [x] `node --check` passes on `skill-review.js`
- [x] `/workflow-review` run on `skill-review.js`; zero Must-fix findings

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

### Goal

Write `validate-workflow-meta.sh`, integrate it into `workflows/tests/run-tests.sh` and
`workflow-review` pre-flight, and validate all 13 shipped workflows.

### Interfaces

- **Consumes:** `.claude/workflows/*.js` (validate), `.claude/workflows/tests/run-tests.sh`
  (extend), `workflow-review/SKILL.md` (extend)
- **Produces:** `.claude/scripts/validate-workflow-meta.sh`; updated `workflows/tests/run-tests.sh`;
  updated `workflow-review/SKILL.md` pre-flight; `scripts/INDEX.md` updated

### Prerequisites

Phase 5 checklist all `[x]`.

> Judge: `validate-workflow-meta.sh` exits 0 on all 13 shipped workflows;
> `workflows/tests/run-tests.sh` exits 0.

### Steps

1. Write `.claude/scripts/validate-workflow-meta.sh`:

   For each target `.js` file:
   - Extract the `export const meta = { ... }` block using `awk` (from `export const meta`
     to the next `}` at column 0).
   - Run `node -e` with all harness globals stubbed to no-ops and the extracted block, then
     `console.log(JSON.stringify(meta))`.
   - Parse the JSON output with `jq` and check:
     - `name` is a non-empty string matching the file basename without `.js`.
     - `description` is a non-empty string.
     - `phases` if present is an array where every element has `title` (string) and
       `detail` (string).
   - Report pass/fail per file; exit non-zero if any file fails.

   Include executable header (`# when:`, `# usage:`, `# approved:`).

2. Add a section to `workflows/tests/run-tests.sh` after the parse gate:

   ```bash
   echo "== workflow meta structural validation =="
   /opt/homebrew/bin/bash "$REPO/.claude/scripts/validate-workflow-meta.sh" \
     "$REPO"/.claude/workflows/*.js
   ```

3. Add a pre-flight step to `workflow-review/SKILL.md` before the LLM Dispatch section:

   ```markdown
   ## Pre-flight — meta structural validation

   Before dispatching the review, run the meta shape validator:

   ```bash
   /opt/homebrew/bin/bash "${CLAUDE_SKILL_DIR}/../scripts/validate-workflow-meta.sh" \
     <resolved-workflow-path>
   ```

   If it exits non-zero, **HALT** — fix the `meta` shape before dispatching the LLM review.

4. Update `scripts/INDEX.md` with the new entry for `validate-workflow-meta.sh`.

5. Run `workflows/tests/run-tests.sh` — parse gate + meta validation must pass for all 11
   shipped workflows.

### Checklist

- [x] `validate-workflow-meta.sh` written with executable header
- [x] All 13 shipped workflows pass `validate-workflow-meta.sh`
- [x] `workflows/tests/run-tests.sh` updated and exits 0
- [x] `workflow-review/SKILL.md` pre-flight step added
- [x] `scripts/INDEX.md` updated
- [x] `/script-review` run on `validate-workflow-meta.sh`; zero Must-fix findings
- [x] `/script-review` run on updated `workflows/tests/run-tests.sh`; zero Must-fix findings
- [x] `swiftformat .` run; no changes
- [x] `swiftlint` reports zero violations
- [x] `skill-signals.bats` re-run (no regressions)

---

## Phase `phase-7` — [x]

> **Depends on:** phase-6

### Goal

Update `skill-creator/SKILL.md` Step 2 and Step 3 to guide test planning and generate a
fail-closed test scaffold alongside every new script.

### Interfaces

- **Consumes:** `skill-creator/SKILL.md` (extend)
- **Produces:** Updated Step 2 + Step 3 prose; scaffold template embedded in Step 3

### Prerequisites

Phase 6 checklist all `[x]`.

> Judge: exempt — prose-only change; correctness verified by Phase 2's bats fixtures
> (which test that `TESTS_PASS=0` for the false-stub pattern).

### Steps

1. In `skill-creator/SKILL.md` Step 2 ("Plan Reusable Contents"), add after the
   `scripts/` bullet:

   > For each planned script, also plan its tests: a smoke test (script exits with
   > expected status when called with no args or `--help`) and one behavior test
   > (known input → expected output or side effect). Tests ship in the same commit
   > as the script.

2. In Step 3 ("Create Structure"), extend the scaffold block:

   ```bash
   mkdir -p .claude/skills/skill-name/{references,scripts,assets,tests/lib}
   ```

   And add prose immediately after the mkdir line:

   > When any script is planned, generate these files immediately:
   >
   > **`tests/run-tests.sh`** — brew bash-5 shebang, `set -euo pipefail`,
   > `exec bats "$@" tests/*.bats`.
   >
   > **`tests/<name>.bats`** per `scripts/<name>.sh`:
   >
   > ```bash
   > @test "smoke: <name> exits cleanly" {
   >     SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
   >     run /opt/homebrew/bin/bash "${SCRIPT_DIR}/../scripts/<name>.sh"
   >     [ "$status" -eq 0 ]
   > }
   >
   > @test "behavior: <name> — <describe expected behavior>" {
   >     false  # replace with real assertion before merging
   > }
   > ```
   >
   > The `false` stub makes the suite fail from birth. Replace it with a real assertion
   > to satisfy `/skill-review`'s test-coverage gate.

3. Run `skill-signals.sh skill-creator` — confirm `DESC_THIRD_PERSON=yes`,
   `BODY_WORDS` within bounds, no new signal violations.

### Checklist

- [x] Step 2 updated with test-planning guidance
- [x] Step 3 updated with scaffold template
- [x] `skill-signals.sh skill-creator` — no new violations
- [x] `/skill-review` run on `skill-creator`; zero Must-fix findings on updated sections
- [x] `swiftformat .` run; no changes
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-8` — [x]

> **Depends on:** phase-7

### Goal

Update CHANGELOG, confirm all context files are clean, and run a final self-review of
`skill-review` to confirm zero Must-fix findings under the new rule.

### Prerequisites

Phase 7 checklist all `[x]`.

> Judge: exempt — documentation and verification phase.

### Steps

1. Run `/skill-review` on `skill-review` itself — must return zero Must-fix findings
   including the new `test-coverage` rule.
2. Run `/skill-review` on `skill-creator` — must return zero Must-fix findings.
3. Run `/context-review` — resolve all Must-fix items.
4. Add CHANGELOG entry:

   ```markdown
   ## [Unreleased] — 2026-08-11-skill-test-coverage (patch)

   ### Changed
   - `skill-review`: new `test-coverage` rule family (Must-fix for untested scripts,
     absent runner, or failing suite); new `SCRIPTS_WITHOUT_TESTS`, `TESTS_RUNNER_EXISTS`,
     `TESTS_PASS` signals in `skill-signals.sh`
   - `skill-review`: new `DESCRIPTION_TRIGGER_DENSITY` signal; `DENSITY=0` is Must-fix
     in SDO rule
   - `skill-creator`: Step 2 and Step 3 updated with test-planning guidance and
     fail-closed scaffold template
   - `workflow-review`: new `validate-workflow-meta.sh` pre-flight step; deterministic
     `meta` shape validation
   - 9 skills backfilled with smoke + behavior tests:
     `code-review`, `coding-standards`, `issue-create`, `issue-review`,
     `phase-review`, `plan-create`, `skill-graph`, `verify`, `xcode-build-expert`
   ```

5. Confirm no stale SKILL.md references in CLAUDE.md.

### Checklist

- [x] `/skill-review` on `skill-review` — zero Must-fix findings
- [x] `/skill-review` on `skill-creator` — zero Must-fix findings
- [x] `/context-review` — all Must-fix items resolved
- [x] CHANGELOG entry added
- [x] CHANGELOG.md overall-progress table row added for this plan
- [x] No stale CLAUDE.md skill references
- [x] `swiftformat .` run; no changes
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed
- [x] Evolution table updated if applicable
- [x] `markdownlint-cli2` run on CHANGELOG.md; zero violations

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
