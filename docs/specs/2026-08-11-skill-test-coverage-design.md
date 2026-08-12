# Skill Test Coverage: Enforcement + Creation Guidance

**Date:** 2026-08-11
**Status:** Approved — ready for plan-create

---

## Background

`skill-review` has nine enforceable rule families but none of them check whether a skill's
bundled scripts have tests. `script-review` already flags missing tests (Step 3), but only
runs on modified scripts during a commit pre-flight — it is never invoked by `skill-review`.
`skill-creator` says nothing about writing tests when it guides script creation.

Result: 9 of 27 skills with `scripts/` directories have no `tests/` directory at all, and
there is no gate that prevents new skills from shipping untested scripts.

The `description:` prose gap is symmetric: the SDO rule checks third-person form and character
budget, but nothing detects descriptions that have drifted from trigger-phrase form toward
capability summaries — the most common SDO failure mode.

Workflows (`.claude/workflows/*.js`) have a parallel gap: the existing `tests/run-tests.sh`
does a parse gate (`node --check`) and grep-based contract assertions, but no deterministic
structural validation of the mandatory `meta` export shape. `workflow-review`'s Step 2 checks
`meta` structure via an LLM agent — expensive and non-deterministic. A `node`-based validator
that stubs harness globals and checks the pure literal `meta` shape can make this gate
deterministic and cheap.

---

## Goals

1. `skill-review` flags any skill with untested scripts as a Must-fix finding.
2. `skill-review` flags any failing test suite as a Must-fix finding.
3. New skills created with `skill-creator` are born with a passing test scaffold — smoke
   tests pass immediately, behavior stubs fail until the author fills them in.
4. Descriptions that have lost all trigger phrases are caught by a deterministic signal and
   reported as a Must-fix finding via the existing SDO rule family.
5. All 9 existing skills with untested scripts receive real tests before the new enforcement
   rule lands, so day-one review runs produce zero false positives.
6. Workflow `meta` structural validation is deterministic and cheap — a `node`-based script
   runs before the LLM review agent and is exercised by the existing `workflows/tests/run-tests.sh`.

---

## Design

### 1. Enforcement layer — skill-review

**Three new signals** added to `skill-signals.sh`:

| Signal | Value |
|---|---|
| `SCRIPTS_WITHOUT_TESTS` | Count of `scripts/*.sh` files with no matching `.bats` file anywhere under `tests/` |
| `TESTS_RUNNER_EXISTS` | `1` if `tests/run-tests.sh` exists, `0` otherwise |
| `TESTS_PASS` | `1` if runner exits 0 within 30 s, `0` if it fails or times out; `—` if no runner |

**New rule file:** `references/rules/test-coverage.md`

| Condition | Severity |
|---|---|
| `scripts/` exists, `tests/` directory absent | Must fix |
| Any script in `scripts/` has no matching `.bats` | Must fix (named per script) |
| `TESTS_RUNNER_EXISTS=0` but `tests/` exists | Must fix (runner absent — suite unverifiable) |
| `TESTS_PASS=0` | Must fix |

`TESTS_RUNNER_EXISTS=1` and `TESTS_PASS=1` and `SCRIPTS_WITHOUT_TESTS=0` → rule passes with
no findings.

**Wiring changes:**

- `skill-review.js` and `skill-review.rhai`: add `test-coverage` to `RULE_FAMILIES`.
- `references/criteria.md`: add `test-coverage` row to the rule-families table.
- `scripts/check-rule-families-sync.sh`: picks up the new file automatically.
- `tests/skill-signals.bats`: four new test cases:
  - Positive: `TESTS_RUNNER_EXISTS=1` for skill-review itself (has a runner).
  - Positive: `TESTS_PASS=1` for skill-review itself (suite passes).
  - Positive: `SCRIPTS_WITHOUT_TESTS=0` for skill-review itself (all scripts covered).
  - Negative: fixture skill with a broken `.bats` → `TESTS_PASS=0`.

Running the test suite from `skill-signals.sh` introduces a side effect. It is bounded: the
30 s timeout prevents runaway, and the signal only invokes the runner when `run-tests.sh` is
present. The test execution cost is acceptable because `skill-review` already performs file
reads, `shellcheck`, and Vale passes that take comparable time.

### 2. Creation layer — skill-creator

**Step 2 addition** ("Plan Reusable Contents"): for each planned script, plan its tests —
minimum a smoke test (script exits with expected status when called with no args or `--help`)
and one behavior test (known input → expected output or side effect). Tests ship in the same
commit as the script.

**Step 3 addition** ("Create Structure"): when any script is planned, extend the scaffold:

```bash
mkdir -p .claude/skills/skill-name/{references,scripts,assets,tests/lib}
```

Generate immediately:

**`tests/run-tests.sh`** — standard bats runner pattern (brew bash-5 shebang,
`set -euo pipefail`, `exec bats "$@" tests/*.bats`).

**`tests/<name>.bats`** per `scripts/<name>.sh`:

```bash
@test "smoke: <name> exits cleanly" {
    run "$BREW_BASH" "$REPO/.claude/skills/<skill>/scripts/<name>.sh"
    [ "$status" -eq 0 ]
}

@test "behavior: <name> — <describe expected behavior>" {
    false  # replace with real assertion before merging
}
```

The `false` stub makes the generated suite fail from birth. The smoke test passes immediately
after the script is created. The author must replace `false` with a real assertion to achieve
`TESTS_PASS=1` and satisfy the `skill-review` Must-fix gate.

### 3. Prose signal — DESCRIPTION_TRIGGER_DENSITY

**New signal** added to `skill-signals.sh`:

`DESCRIPTION_TRIGGER_DENSITY` — count of SDO-conformant trigger patterns in the `description:`
frontmatter value:

- `"This skill should be used when"`
- `"when the user (asks|requests|wants|says|types)"`
- `"when asked to"`

A count of `0` means the description has drifted to a capability summary.

**Rule change:** `references/rules/sdo.md` gains one new row:

| Condition | Severity |
|---|---|
| `DESCRIPTION_TRIGGER_DENSITY=0` | Must fix — description contains no trigger phrases |

**Tests** in `tests/skill-signals.bats`:

- Conformant fixture (single `"This skill should be used when"` phrase) → fires ≥ 1.
- Capability-description fixture (no trigger phrases) → fires 0.
- Regression: `skill-review` itself → ≥ 1 (its description is SDO-conformant).

### 4. Workflow structural validation

Workflows cannot be bats-tested (they require the harness runtime), but their `meta` export
shape is a pure object literal that can be validated deterministically with `node`.

**New script:** `.claude/scripts/validate-workflow-meta.sh`

Uses `node -e` with all harness globals stubbed to no-ops, evaluates the `export const meta`
block extracted from the workflow file, then checks:

| Check | Severity |
|---|---|
| `meta` export present | Must fix |
| `meta.name` is a non-empty string matching the file base name (without `.js`) | Must fix |
| `meta.description` is a non-empty string | Must fix |
| `meta.phases` if present is an array where every element has `title` (string) and `detail` (string) | Must fix |
| `meta` contains no computed values (template literals `` ` ``, spread `...`, or function calls outside the literal) | Must fix |

Script exits 0 if all checks pass for all target files, non-zero otherwise, reporting
per-file findings to stderr.

**Integration points:**

- `.claude/workflows/tests/run-tests.sh`: new section after the parse gate, runs
  `validate-workflow-meta.sh` over all `*.js` in the workflows directory.
- `workflow-review` SKILL.md pre-flight: add a step before the LLM dispatch that runs
  `validate-workflow-meta.sh` on the target workflow and halts on non-zero.

**Tests for the validator** live inside `.claude/workflows/tests/run-tests.sh` as sourced
bash assertions (not bats — the workflows test runner is a custom bash script, not bats):
a fixture with a conformant `meta` block (passes), a fixture with a missing `name` (fails),
and a regression run over all shipped workflows (all must pass).

### 5. Backfill sweep

The 9 skills with `scripts/` but no `tests/` must be backfilled before the enforcement wiring
lands. Each gets a real `tests/` directory with:

- `tests/run-tests.sh` (standard runner)
- `tests/<name>.bats` per script — smoke test + ≥ 1 real behavior test

Skills in scope:
`code-review`, `coding-standards`, `issue-create`, `issue-review`, `phase-review`,
`plan-create`, `skill-graph`, `verify`, `xcode-build-expert`

All 11 shipped workflows also receive meta structural validation as part of Phase 7 — the
validator runs against the full corpus and must pass before that phase commits.

---

## Phase ordering

| Phase | Deliverable |
|---|---|
| 0 | Housekeeping (lint, stale refs) |
| 1 | `DESCRIPTION_TRIGGER_DENSITY` signal + SDO rule row + tests |
| 2 | `SCRIPTS_WITHOUT_TESTS` / `TESTS_RUNNER_EXISTS` / `TESTS_PASS` signals + tests |
| 3 | `references/rules/test-coverage.md` rule file |
| 4 | Backfill: `code-review`, `coding-standards`, `issue-create`, `issue-review` |
| 5 | Backfill: `phase-review`, `plan-create`, `skill-graph`, `verify`, `xcode-build-expert` |
| 6 | Wire enforcement: `RULE_FAMILIES` in `skill-review.js` + `skill-review.rhai`, `criteria.md` row, sync-check |
| 7 | Workflow structural validation: `validate-workflow-meta.sh` + `workflows/tests` integration + `workflow-review` pre-flight |
| 8 | `skill-creator` Step 2 + Step 3 scaffold guidance |
| 9 | `skill-review` self-review passes with zero Must-fix findings |

Phases 4–5 (backfill) precede Phase 6 (enforcement wiring) so the new rule finds a clean
corpus on day one. Phase 7 (workflow validation) is independent but placed after enforcement
wiring since it is a parallel track to the script-testing work.

---

## Constraints

- All scripts: brew bash-5 shebang (`#!/opt/homebrew/bin/bash`), `set -euo pipefail`.
- No `TESTS_PASS` signal side effect when `run-tests.sh` is absent — silent skip.
- Backfill tests must be real (smoke + ≥ 1 behavior assertion) — no `false` stubs in
  backfilled skills.
- `skill-creator` stubs use `false` intentionally; backfill does not.
- `Package.swift` dependency changes require explicit user approval (not applicable here).
