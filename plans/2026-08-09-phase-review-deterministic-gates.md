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

### Goal

Confirm a clean tree and record the 17 P1 false-positive STOP bug IDs as the recovery target set.

### Prerequisites

None — this is the first phase.

> Judge: exempt — housekeeping phase has no testable unit.

### Steps

1. Run `git status` — confirm working tree is clean.
2. Run `plan-bug-enumerate.sh --kind bug`; filter to P1 bugs whose title contains "STOP" and "(completeness)". Record their IDs as the Phase 5 input list.
3. Confirm no leftover uncommitted work from prior plans on this branch.

### Checklist

- [x] Working tree clean
- [x] 17 P1 false-positive STOP bug IDs listed and recorded
- [x] No annotated release tag created in this phase

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

### Goal

Write a deterministic bash script that exits 0 when a phase's commit exists on the current branch, and 1 when it does not.

### Interfaces

- **Consumes:** `git log` on the current branch; plan label and phase ID as positional args
- **Produces:** `.claude/scripts/phase-commit-gate.sh` — exits 0 (PASS) / 1 (FAIL); emits `COMMIT=<sha>|MISSING` and `CLEAN=yes|no`

### Prerequisites

Phase 0 checklist all `[x]`.

> Judge: exempt — this phase writes a new bash script with no pre-existing test to turn RED.

### Steps

1. Write `.claude/scripts/phase-commit-gate.sh`:
   - Args: `<plan-label> <phase-id>`; fail with usage if either is absent
   - Run `git log --oneline --grep="Plan ${PLAN_LABEL} · Phase ${PHASE_ID}"` on `HEAD`
   - If no match: emit `COMMIT=MISSING`; exit 1
   - If match: emit `COMMIT=<sha>`; check `git status --porcelain`; emit `CLEAN=yes|no`; exit 0
   - Shebang: `#!/opt/homebrew/bin/bash`; `set -euo pipefail`; three-field executable header immediately after shebang:
     - `# when: pre-phase-review check needed to verify a plan phase's commit exists on the current branch`
     - `# usage: phase-commit-gate.sh <plan-label> <phase-id>`
     - `# approved: yes`

2. Write bats tests in `.claude/scripts/tests/phase-commit-gate.bats`:
   - Test: commit subject matches → exits 0, `COMMIT=<sha>`
   - Test: no matching commit → exits 1, `COMMIT=MISSING`
   - Test: missing args → exits 1, usage message

3. Run `shellcheck .claude/scripts/phase-commit-gate.sh`; fix all findings.

4. Run `/script-review` on the new script.

### Checklist

- [x] `.claude/scripts/phase-commit-gate.sh` exists and is executable
- [x] Exits 0 when commit found; exits 1 when not found
- [x] Emits `COMMIT=<sha>|MISSING` and `CLEAN=yes|no`
- [x] bats tests pass: commit-exists, no-commit, missing-args
- [x] `shellcheck` reports zero violations
- [x] `shfmt -w` applied; reformatted file staged
- [x] `/script-review` run; violations fixed
- [x] `build-executable-index.sh` run; `.claude/scripts/INDEX.md` regenerated and staged

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

### Goal

Write a deterministic bash script that exits 0 when all checklist items in a plan phase are marked complete (`[x]`, `[~]`, or `[!]`), and 1 when any bare `[ ]` items remain.

### Interfaces

- **Consumes:** plan file path and phase ID as positional args; reads the plan markdown file directly
- **Produces:** `.claude/scripts/phase-checklist-gate.sh` — exits 0 (PASS) / 1 (FAIL); emits `COMPLETE=yes|no` and a list of any incomplete items

### Prerequisites

Phase 1 checklist all `[x]`.

> Judge: exempt — this phase writes a new bash script with no pre-existing test to turn RED.

### Steps

1. Write `.claude/scripts/phase-checklist-gate.sh`:
   - Args: `<plan-file-path> <phase-id>`; fail with usage if either is absent or the file does not exist
   - Use awk to extract the checklist block for the target `## Phase <phase-id>` section (up to the next `## Phase` heading or end of file)
   - Count bare `- [ ]` items (not `[x]`, `[~]`, `[!]`)
   - Emit `COMPLETE=yes` + exit 0 if zero; `COMPLETE=no` + list the incomplete items + exit 1 if any
   - Shebang: `#!/opt/homebrew/bin/bash`; `set -euo pipefail`; three-field executable header immediately after shebang:
     - `# when: pre-phase-review check needed to verify all checklist items in a plan phase are marked complete`
     - `# usage: phase-checklist-gate.sh <plan-file-path> <phase-id>`
     - `# approved: yes`

2. Write bats tests in `.claude/scripts/tests/phase-checklist-gate.bats`:
   - Test: all items `[x]` → exits 0, `COMPLETE=yes`
   - Test: one bare `[ ]` → exits 1, `COMPLETE=no`, item listed
   - Test: `[~]` items only → exits 0, `COMPLETE=yes`
   - Test: plan file not found → exits 1, usage/diagnostic message
   - Test: phase section not found → exits 1, diagnostic message

3. Run `shellcheck .claude/scripts/phase-checklist-gate.sh`; fix all findings.

4. Run `/script-review` on the new script.

### Checklist

- [x] `.claude/scripts/phase-checklist-gate.sh` exists and is executable
- [x] Exits 0 when all items complete; exits 1 when any `[ ]` remain
- [x] Emits `COMPLETE=yes|no` and incomplete item list
- [x] `[~]` and `[!]` treated as complete (not blocking)
- [x] bats tests pass: all-complete, one-incomplete, tilde-complete, file-not-found, phase-not-found
- [x] `shellcheck` reports zero violations
- [x] `shfmt -w` applied; reformatted file staged
- [x] `/script-review` run; violations fixed
- [x] `build-executable-index.sh` run; `.claude/scripts/INDEX.md` regenerated and staged

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

### Goal

Wire both gate scripts into `plan-implement.js` as pre-checks before the `phase-review` agent call, and update `phase-review/SKILL.md` to document that completeness is pre-gated.

### Interfaces

- **Consumes:** `phase-commit-gate.sh` (Phase 1), `phase-checklist-gate.sh` (Phase 2), existing `plan-implement.js` (~line 365), existing `phase-review/SKILL.md`
- **Produces:** Updated `plan-implement.js` — both gates run before phase-review agent; updated `phase-review/SKILL.md` — pre-gating note added, `version:` and `date:` frontmatter fields added

### Prerequisites

Phase 2 checklist all `[x]`.

> Judge: exempt — this phase modifies a JS workflow and a markdown skill file; no pre-existing testable unit.

### Steps

1. In `plan-implement.js`, locate the block that calls the `phase-review` agent (around line 365). Immediately before it, add two sequential Bash-tool invocations:
   - Call `phase-commit-gate.sh <plan-label> <phase-id>`; parse exit code and `COMMIT=` output; if non-zero, call `stopWithTriage(p.id, [{ category: 'completeness', severity: 'blocking', description: 'phase-commit-gate: commit not found on this branch', file: \`plans/${planFile}\`, evidence: commitGateOutput }], handoff)` and return
   - Call `phase-checklist-gate.sh <plan-file> <phase-id>`; parse exit code and incomplete item list; if non-zero, call `stopWithTriage(p.id, [{ category: 'completeness', severity: 'blocking', description: 'phase-checklist-gate: unchecked checklist items remain', file: \`plans/${planFile}\`, evidence: checklistGateOutput }], handoff)` and return

2. In `phase-review/SKILL.md`:
   - Add `version: 1.1.0` and `date: 2026-08-09` fields to the frontmatter block
   - Add a "Pre-gating note" paragraph after the opening description: "Completeness (commit existence and checklist state) is verified deterministically by `plan-implement.js` before this skill is invoked. Do not produce `severity: blocking` findings for commit absence or unchecked checklist items."

3. Run `node --check .claude/workflows/plan-implement.js`; fix any syntax errors.

4. Run `/workflow-review` on `plan-implement.js`.

5. Run `/markdown-review` on `phase-review/SKILL.md`.

### Checklist

- [x] `plan-implement.js` runs `phase-commit-gate.sh` before phase-review; FAIL → `stopWithTriage(p.id, findings, handoff)` with `category: 'completeness'`
- [x] `plan-implement.js` runs `phase-checklist-gate.sh` before phase-review; FAIL → `stopWithTriage(p.id, findings, handoff)` with `category: 'completeness'`
- [x] `phase-review/SKILL.md` has `version: 1.1.0` and `date: 2026-08-09` frontmatter fields
- [x] `phase-review/SKILL.md` pre-gating note present
- [x] `node --check .claude/workflows/plan-implement.js` exits 0
- [x] `/workflow-review` run on `plan-implement.js`; violations fixed
- [x] `/markdown-review` run on `phase-review/SKILL.md`; violations fixed

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

### Goal

Write a recovery workflow that enumerates false-positive STOP bugs, runs `phase-commit-gate.sh` against each, and closes confirmed false-positives.

### Interfaces

- **Consumes:** `phase-commit-gate.sh` (Phase 1); open git-bug entries; optional `args.bugIds` — array of specific bug IDs to sweep (defaults to all open completeness-STOP bugs)
- **Produces:** `.claude/workflows/stop-review-sweep.js` — closes confirmed false-positives with SHA citation; labels ambiguous bugs `needs-review`

### Prerequisites

Phase 3 checklist all `[x]`.

> Judge: exempt — this phase writes a new workflow, validated by `/workflow-review` and `node --check`.

### Steps

1. Write `.claude/workflows/stop-review-sweep.js`:
   - **Phase "Enumerate":** if `args.bugIds` provided, use those; otherwise run `plan-bug-enumerate.sh --kind bug` and filter to bugs whose title contains "STOP" and "(completeness)"; parse `<plan-label>` and `<phase-id>` from each bug body
   - **Phase "Gate":** `pipeline(bugs, bug => agent(...))` — for each bug, invoke `phase-commit-gate.sh <plan-label> <phase-id>` via a Bash tool agent; return `{ bug, commit, passed }`
   - **Phase "Close":** for `passed=true` bugs, run `plan-bug-backfill-close.sh --one <id>` (uses `with_gitbug_lock` internally); add comment via `with_gitbug_lock git bug bug comment new <id> --message 'false-positive confirmed; commit at <sha>'` (agent must source `.claude/scripts/lib/gitbug-store-lock.sh` before any git-bug mutation); for `passed=false` bugs, run `with_gitbug_lock git bug bug label new <id> needs-review` (same sourcing required)
   - Include `export const meta` with `name: 'stop-review-sweep'`, `description`, `whenToUse`, and matching `phases` array

2. Run `node --check .claude/workflows/stop-review-sweep.js`.

3. Run `/workflow-review` on the new workflow.

4. Write `.grok/workflows/stop-review-sweep.rhai` — a stub Rhai mirror using the same structure as an existing `.grok/workflows/*.rhai` stub (e.g. `issue-triage.rhai`); it must carry `meta.name = "stop-review-sweep"` so `check-workflow-parity.sh` accepts the pair.

5. Update `.grok/workflows/README.md` — add a row for `stop-review-sweep` to the "Named workflows and args" table: `| stop-review-sweep | stop-review-sweep.js | stop-review-sweep.rhai | bugIds (optional string[]) |`.

### Checklist

- [x] `.claude/workflows/stop-review-sweep.js` exists
- [x] Phase "Enumerate" handles both `args.bugIds` and open-bug default
- [x] Phase "Gate" runs `phase-commit-gate.sh` per bug via agent
- [x] Phase "Close" uses `plan-bug-backfill-close.sh --one <id>` and `with_gitbug_lock` for all git-bug mutations; no raw `git bug bug status close` calls
- [x] `meta.whenToUse` field present in `export const meta`
- [x] `meta.phases` entries match `phase()` calls exactly
- [x] `node --check` exits 0
- [x] `/workflow-review` run; violations fixed
- [x] `.grok/workflows/stop-review-sweep.rhai` stub created with `meta.name = "stop-review-sweep"`
- [x] `.grok/workflows/README.md` Named-workflows table row added for `stop-review-sweep`
- [x] `check-workflow-parity.sh` exits 0

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

### Goal

Run `stop-review-sweep.js` against the 17 P1 false-positive STOP bugs from Phase 0, verify closures, and report the final count.

### Interfaces

- **Consumes:** `stop-review-sweep.js` (Phase 4); the 17 P1 bug IDs recorded in Phase 0
- **Produces:** Confirmed false-positive STOP bugs closed with SHA citation; remaining bugs labelled `needs-review`

### Prerequisites

Phase 4 checklist all `[x]`.

> Judge: exempt — this phase runs an existing workflow on live data.

### Steps

1. Invoke the sweep workflow with the 17 P1 bug IDs from Phase 0 as `args.bugIds`.
2. Review the sweep report: list of bugs closed (with confirming SHAs), bugs labelled `needs-review`, and any errors.
3. Spot-check 2–3 closed bugs: verify each cited SHA with `git log --oneline <sha>` and confirm it matches the expected plan + phase.
4. Report final count: N closed, M labelled `needs-review`.

### Checklist

- [x] Sweep workflow ran without error
- [x] All 17 P1 target bugs are either closed or labelled `needs-review`
- [x] Closed bugs each have a comment citing a confirming commit SHA
- [x] 2–3 closed bug SHAs spot-checked with `git log`
- [x] Final count reported: N closed, M `needs-review`

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

### Goal

Record what this plan delivered in CHANGELOG.md and run a context-review pass.

### Prerequisites

Phase 5 checklist all `[x]`.

> Judge: exempt — documentation and export phase.

### Steps

1. Add a CHANGELOG entry for this plan: summarise `phase-commit-gate.sh`, `phase-checklist-gate.sh`, the `plan-implement.js` wiring, the `phase-review/SKILL.md` update, and the `stop-review-sweep.js` recovery workflow and its results.
2. Run `/context-review`; resolve all Must-fix items before proceeding.
   - CLAUDE.md must remain a map (≤ 100 lines, no duplicated skill procedures).
   - All skill `description:` fields must be WHEN-only, third person, ≤ 500 chars.
3. Remove any stale skill references from CLAUDE.md introduced by this plan.
4. Verify `phase-review/SKILL.md` description field is WHEN-only, third person, ≤ 500 chars.

### Checklist

- [x] CHANGELOG entry added for all phases of this plan
- [x] CHANGELOG.md overall-progress table row updated for this plan
- [x] `run-linters.sh` run on changed markdown files; no new violations
- [x] `/code-review (low effort)` — N/A (no new Swift code; script/workflow gate reviews ran per-phase in Phases 1–4)
- [x] `/context-review` run; all Must-fix items resolved
- [x] `phase-review/SKILL.md` description field compliant (WHEN-only, third person, ≤ 500 chars)
- [x] No stale CLAUDE.md references introduced
- [x] `/markdown-review` run on CHANGELOG.md; violations fixed
- [x] DocC public symbol comments — N/A (`.claude/`-only plan; no Swift source changes)
- [x] CLAUDE.md overview table — N/A (no new user-facing skills added)
- [x] Evolution.md table — N/A (no Swift API changes)
- [x] Xcode / swiftformat / swiftlint gates — N/A (no Swift source changes)

---

## Phase `phase-7` — [x]

> **Depends on:** phase-6

### Goal

Create the plan-final commit on the feature branch.

### Prerequisites

Phase 6 checklist all `[x]`.

> Judge: exempt — commit-and-tag phase has no testable unit.

### Steps

1. `git status` — confirm working tree is clean (or only intentional final files).
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan 2026-08-09-phase-review-deterministic-gates · Phase 7 — Commit & Tag

   Adds deterministic commit-existence and checklist-completeness gates to
   plan-implement.js, replacing LLM completeness judgment with two bash
   scripts. Recovery sweep closes existing false-positive STOP bugs.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on the feature branch for the release.

### Checklist

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`
