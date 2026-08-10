# Phase Review Deterministic Gates

> **Release:** patch
> **Landed:** 0.4.16
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

`plan-implement` fires a STOP whenever `phase-review` returns a non-PASS verdict. Over the 0.4.x cycle, 17 P1 bugs have accumulated whose title ends in "(completeness)" — the LLM answered a deterministic question ("does the phase's commit exist?") and occasionally answered incorrectly. This plan replaces the completeness dimension in the plan-implement gate with two deterministic bash scripts — one for commit existence, one for checklist state — and adds a recovery workflow that sweeps the 17 existing false-positive STOP bugs and closes any that are confirmed false-positives.

### Delivered vs. deferred

| | Prior state | This plan end state |
|---|---|---|
| Commit-existence gate | LLM in phase-review | `phase-commit-gate.sh` (deterministic) |
| Checklist-state gate | LLM in phase-review | `phase-checklist-gate.sh` (deterministic) |
| Scope / review / test-validity | LLM in phase-review | LLM in phase-review (unchanged) |
| Existing false-positive STOP bugs (17 P1) | Open, blocking | Closed or labelled `needs-review` |

### Unchanged behaviors

- `phase-review` continues to run for scope, review quality, and test-validity findings; its verdict for those dimensions is unchanged.
- `plan-implement` STOP semantics for genuine failures (non-completeness) are unchanged.
- The STOP verdict format and `stopWithTriage` call signature are unchanged.
- All Swift library types, protocols, operators, and macros are unaffected — this is a `.claude/`-only plan.

---

## Non-Goals

- Fixing non-completeness STOPs — scope, test-validity, and review findings remain LLM-driven.
- Removing LLM judgment from `phase-review` entirely.
- Changing the STOP schema, verdict format, or `stopWithTriage` call signature.
- Automated re-running of stalled phases after a false-positive STOP is closed.
- Addressing the `bf1e88f2` STOP (test-failure class, not completeness).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Commit grep pattern does not match actual commit subject | Medium | Gate 1 emits `COMMIT=MISSING` with the grep pattern tried; implementer checks `git log --oneline` to diagnose and adjust |
| `phase-checklist-gate.sh` misparses the plan file and incorrectly reports incomplete | Low | bats test suite with representative plan excerpts; gate exits 1 conservatively (false STOP, not false PASS) |
| Recovery sweep closes a STOP that was a genuine failure | Low | Sweep only closes when gate 1 PASSES (commit found); labels remaining bugs `needs-review` — no auto-close on ambiguous cases |

---

## Global Constraints

- Bash-5 only — all scripts use `#!/opt/homebrew/bin/bash`; never zsh, stock bash 3.2, or `mapfile`/`readarray` in the raw tool shell
- JS harness only — `.claude/workflows/*.js` is a bespoke dialect; no `schema: { type: 'string' }` in agent calls; `node --check` is the syntax gate
- NEVER push to `master`; NEVER merge — land ends at a merge-ready PR
- Worktree branch discipline — `wt/slot2` stays on `wt/slot2`; never switch/checkout
- `Package.swift` is unchanged — no dependency edits
- No Swift source changes — this plan is `.claude/`-only

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Gates run in `plan-implement.js`, not inside `phase-review` skill | The orchestrator knows the plan label and phase ID; the skill does not | (a) run gates inside phase-review; (b) run gates in plan-implement before calling phase-review | Chose (b) — completeness is an orchestration pre-condition, not a review finding |
| D2 | Commit grep pattern: `"Plan <label> · Phase <phase-id>"` | Must match what `plan-implement.js` writes as the commit subject | (a) grep by phase ID only; (b) grep by full canonical subject prefix | Chose (b) — unambiguous across all active plans; avoids phase-number collisions |

### D1 — Gates run in plan-implement.js, not inside phase-review

`phase-review` is a review dimension — it judges whether committed work is correct and complete. The question "does a commit for this phase exist at all?" is a pre-condition for running a review, not a review finding in its own right. By running the gates in `plan-implement.js` before dispatching the `phase-review` agent, we avoid spending LLM tokens on a review that is provably not ready, and we remove the completeness question from the skill's verdict criteria entirely. This also means that if the gates are later tightened or loosened, `phase-review` does not need to change.

### D2 — Commit grep pattern uses the full canonical subject prefix

`plan-implement.js` writes commit subjects in the form `Plan <label> · Phase <phase-id> — <title>`. Grepping for the prefix `Plan <label> · Phase <phase-id>` (with the middle dot `·`) is specific enough to be unambiguous across all active plans on the same branch. Grepping only by phase ID (e.g. `Phase 3`) would collide with commits from other plans that happen to share the same phase number.

---

## Architectural Notes

Both gate scripts use shell exit codes (0 = PASS, 1 = FAIL) as their API surface. `plan-implement.js` calls them via the Bash tool and reads the `KEY=value` output block to extract the COMMIT SHA or incomplete item list for the STOP reason. The scripts must be idempotent — running them twice on the same plan + phase must produce the same result.

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Eliminate false-positive STOP from LLM completeness judgment | 1, 2, 3 | Write gate scripts; wire into plan-implement.js | Manual smoke: run plan-implement on a known-complete phase; confirm no false STOP |
| Heal existing 17 P1 false-positive STOP bugs | 4, 5 | Write stop-review-sweep.js; run it | git-bug: all 17 bugs either closed or labelled `needs-review` after Phase 5 |
| phase-review no longer responsible for completeness | 3 | Update phase-review SKILL.md | SKILL.md inspection: pre-gating note present; `version:` and `date:` frontmatter added |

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
