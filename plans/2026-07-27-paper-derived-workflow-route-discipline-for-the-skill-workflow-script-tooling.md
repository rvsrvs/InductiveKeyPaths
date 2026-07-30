# Plan 3.3 — Paper-Derived Workflow-Route Discipline for the Skill/Workflow/Script Tooling

> **Landed:** 0.3.3
> **Version target:** `0.3.3`
> **Depends on:** `0.3.2` (Plan 3.2 implemented and tagged) — **hard dependency, SATISFIED**
> (OQ1 resolved: gapless sequence). `0.3.2` is tagged on `master` (Plan 3.2 landed via PR #58);
> current max tag is `0.3.2`, so Plan 3.3 tags `0.3.3` directly on top. Phase 0 re-confirms the
> tag as a guard.

---

## Overview

This is a tooling/meta plan: it modifies the `.claude/` skill, workflow, and script
infrastructure only — it touches no Swift and no library API. It imports seven transferable
ideas from Pearson et al., *"Graph-Based Agentic AI with LangGraph: Workflow Pathways for
Long-Running Stateful Business Processes"* (arXiv:2607.19297), reframing the paper's
"workflow-complexity fit" discipline for this project's two `detect → transform → audit`
chains (`skill-review → workflow-promote → workflow-review` for graphy work;
`skill-review → script-extract → script-review` for deterministic work). The recommendations
were derived and confirmed in the session that produced this plan. The paper itself is external
(not in the repo tree), but its transferable claims have been ingested into the project wiki
(Obsidian vault / GitHub wiki) as the provenance artifact, so every recommendation below traces
to an auditable source note. Provenance is tracked as git-bug `51366d1`; the standing process
concern it raised (research-derived plans need an in-repo provenance step) is a roadmap item,
not a Plan 3.3 blocker.

The through-line is the paper's §5.4 principle — *route functions stay small: branching lives
in code, judgment lives in agents* — which is this project's own Repeatable-process principle
with a sharper edge. The plan sharpens the principle, gives the promote/extract triggers
concrete "when-it-fits" signals, adds an executable **route-contract test** capability
(the paper's most novel idea, currently greenfield here), and codifies fail-closed loop
termination and checkpoint/resume as named patterns.

### Delivered vs. deferred

| | Plan 3.2 state (tooling) | Plan 3.3 end state |
|---|---|---|
| Repeatable-process principle | AI-vs-scripts split stated | + route-functions-small / branching-vs-judgment sharpening |
| Promote/extract triggers | "too graphy" / scriptability signal, prose judgment | + concrete decision-signal detection (script + bats) consumed by both triggers |
| Route contract testing | none (greenfield) | `route-verify` skill + bats-first harness; wired into `script-review` & `workflow-review` |
| Loop termination | "no silent caps" ethos | + fail-closed terminal-state + explicit retry-budget pattern |
| Checkpoint/resume | Workflow tool feature only | + documented discipline in `plan-implement`, `phase-ledger`, `workflow-create` |
| Swift library | shipped 0.3.1 | **unchanged** |

> The canonical Lens/Prism/Traversal rows of the plan-template Delivered-vs-deferred table are
> intentionally absent: this is a meta/tooling plan with no optic-API deliverables, so the rows
> track tooling capabilities instead. The Decision Log (D1–D5) likewise stands in for a titled
> "Architectural Notes" section, per the plan-create convention for tooling plans.

### Unchanged behaviors

Explicit regression contract — must be identical after this plan:

- All `Sources/`, `Package.swift`, and every `.swift` file — byte-for-byte unchanged; the
  package still builds with zero warnings.
- Every existing skill's `description:` still fires on the same triggers (no trigger removed or
  narrowed except the deliberate disambiguation of `route-verify` vs `script-review`/`verify`).
- The four workflow scripts (`plan-implement.js`, `plan-review.js`, `skill-review.js`,
  `wiki-audit.js`) still run and produce their existing verdicts.
- Every existing bats suite (`skill-signals.bats`, `plan-index.bats`, `plan-log.bats`,
  `capture.bats`, `markdown-review/tests/run-linters.bats`, `gh-pr-merge/tests/plan-final-tag.bats`,
  `git-commit/tests/markdown-gate.bats`, `parse-args.bats`, and the two
  `.claude/scripts/tests/*.bats` suites) still passes, and the plain-shell test scripts
  `wiki-lint/tests/preservation-test.sh` and `vision-consistency-review/tests/run-tests.sh`
  still pass (neither is a bats suite).
- `enforce-worktree-branch.sh` behavior and all git/PR skills unchanged.

---

## Non-Goals

- No Swift library changes — no edits to `Sources/`, `Package.swift`, or any `.swift` file.
- Does not implement Plan 3.2's phases (land-time versioning); that plan is a separate track.
- Does not build a graph/LangGraph runtime, agent engine, or state-machine executor — the
  paper's *concepts* transfer, its Python framework does not.
- Does not edit the Workflow *harness tool* itself (its built-in description); route/resume
  guidance lands in skill bodies and `references/`, not the tool.
- Does not add any non-bash scripting or JS unit-test infrastructure (bash-only mandate); JS
  workflow route contracts are verified by a review rubric, not executable tests.
- Does not retire or merge any existing skill.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| New `route-verify` skill trigger collides with `script-review` / `verify` (SDO overlap) | Med | Distinct WHEN triggers scoped to route/state-transition contracts; run `/skill-review` + `/context-review`; recovery: fold the harness into `script-review` and drop the standalone skill (Phase 3 fallback). |
| CLAUDE.md edit bloats standing context (map grows) | Med | Add only a one-line sharpening + a link (net growth ≤ 2 lines from its current 128); full vocabulary lives in a `coding-standards` reference; `/context-review` gate in Phase 6 blocks on Must-fix. |
| Decision-signal detector (rec #1) fires false positives, annoying authors | Med | Signals are advisory (warning, not blocking), mirroring `skill-signals.sh`; bats fixtures cover both true-positive and true-negative directions. |
| JS workflow route logic is not executably testable in this environment | High | Harness is bash-first (bats over extracted `scripts/*.sh` route functions); JS route contracts verified by a `workflow-review` rubric unless OQ2 confirms `node`. |
| Version gap: `0.3.2` (Plan 3.2) untagged when `0.3.3` is tagged | Low (resolved) | `0.3.2` is now tagged on `master` (PR #58), so the gap is closed. Phase 0 re-confirms the tag as a guard; OQ1 records the gapless decision; Phase 7 tags `0.3.3` on top of `0.3.2`. |

---

## Global Constraints

- **All scripting code is bash** — every deterministic mechanism script (under any skill's
  `scripts/` dir or `.claude/scripts/`) is a bash `.sh` file. No Python, Node, Ruby, or other
  scripting language is permitted for mechanism. Workflow orchestration `.js` files are the
  Workflow tool's own surface (not "scripting code") and remain the sole exception. This plan
  records the rule in CLAUDE.md and `coding-standards` (Phase 1).
- **Shell scripts** pass `shellcheck` with zero findings and are formatted with `shfmt`.
- **bats** suites for every new or changed script pass.
- **Skill/markdown changes** pass `markdown-review`; skill `description:` fields stay WHEN-only,
  third person, ≤ 500 chars (verified by `/context-review` in Phase 6).
- **Repeatable-process principle** — every deterministic step (signal detection, route-contract
  assertion) lives in a script, never in skill prose.
- **No Swift changes** — do not edit `Sources/`, `Package.swift`, or any `.swift` file; the
  package must still build unchanged.
- **Worktree discipline** — `enforce-worktree-branch.sh --preflight --rebase` before any work;
  resolve `.claude/` paths via `git rev-parse --show-toplevel`; stay on `wt/scratch`.
- **Code-review gate for bash/markdown-only phases** — every phase in this plan touches only
  bash and markdown, so `/script-review` (on changed scripts) plus `/markdown-review` (on
  changed markdown) is the intentional code-review gate; the absence of a Swift `/code-review`
  line is by design, not an omission.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Clean ledger, tag/version-gap check, gate acknowledgement |
| 1 | Principle & vocabulary lock | CLAUDE.md sharpening (rec #2) + canonical vocabulary reference + `workflow-review` mirror |
| 2 | Chain-trigger enhancements | Decision-signal detector script + bats (rec #1); when-NOT-to-use output sections (rec #6) |
| 3 | Route-contract harness + `route-verify` skill | Bats-first harness + new skill (rec #3); wired into `script-review` & `workflow-review` |
| 4 | Orchestration-vs-logic split | `workflow-create` + `workflow-review` separation-of-concerns rule (rec #5) |
| 5 | Loop & resume discipline | Fail-closed + retry-budget pattern (rec #4); checkpoint/resume discipline (rec #7) |
| 6 | Exports, Docs, CHANGELOG | PROJECT.md, `skill-graph` refresh, `/context-review`, CHANGELOG |
| 7 | Commit & Tag | `0.3.3` annotated tag |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Rec #3 ships as a new `route-verify` skill | Route-contract testing is greenfield; needs a discoverable home | (a) extend `script-review`; (b) new skill | New skill `route-verify`, mirroring `law-verify` |
| D2 | Canonical vocabulary lives in a `coding-standards` reference | CLAUDE.md must stay a lean map and not grow (it is already 128 lines) | (a) inline in CLAUDE.md; (b) new reference doc | New `references/workflow/01-WorkflowRouteDiscipline.md`; CLAUDE.md holds a one-line link |
| D3 | Decision-signals are advisory, not blocking | Author trust; false-positive risk | (a) blocking gate; (b) advisory warning | Advisory, mirroring `skill-signals.sh` |
| D4 | Contract tests assert routes/transitions, not answer quality | The paper's core testing idea | (a) test agent output; (b) test route labels/state | Assert route-function labels + state transitions over fixtures |
| D5 | Harness is bash-only; JS routes get a review rubric | JS workflow routing not executably testable here without `node` | (a) require node; (b) bash-only; (c) bash + JS-rubric | Bash bats harness + `workflow-review` rubric for JS (revisit on OQ2) |

### D1 — Rec #3 ships as a new `route-verify` skill

The paper's contract-test idea has no existing home. Folding it into `script-review` would
blur that skill's WHEN trigger (bash lint + review). A dedicated `route-verify` mirrors the
existing `law-verify` (which verifies optic laws against the implementation): `route-verify`
verifies route/state-transition contracts against the workflow/script implementation. If a
`/skill-review` + `/context-review` pass in Phase 3 finds an unresolvable trigger collision,
the fallback is to fold the harness into `script-review` and drop the standalone skill.

```markdown
name: route-verify
description: This skill should be used when a workflow's routing logic or an extracted
  script's decision function has been added or changed and its route/state-transition
  contracts need verifying against fixtures — asserting which branch runs for a given state,
  not the quality of any agent's answer.
```

### D2 — Canonical vocabulary lives in a `coding-standards` reference

`coding-standards/references/` already holds numbered topic docs (`01`…`16`, including
`05-ScriptDevelopment.md`). The paper-derived vocabulary — *decision signals*, *route
functions stay small*, *fail-closed termination*, *retry budget*, *orchestration vs. domain
logic*, *when-not-to-use* — lands in a new `17-WorkflowRouteDiscipline.md`, which every other
phase cites. CLAUDE.md gains only a one-line sharpening of the Repeatable-process principle
plus a pointer, keeping CLAUDE.md a lean map (net growth ≤ 2 lines from its current 128).

```markdown
> Route functions stay small: deterministic branching lives in code (scripts / workflow
> route helpers), judgment lives in agents. See `coding-standards` →
> `references/workflow/01-WorkflowRouteDiscipline.md`.
```

### D3 — Decision-signals are advisory, not blocking

`skill-review`'s existing `skill-signals.sh` emits advisory signals a reviewer weighs. The new
decision-signal detection follows suit: it prints signals (durable state across steps, explicit
branch dependence, repair-route-on-failure, human-review gate, audit-trail need) and a
recommendation, but never fails a build or blocks a commit. This matches the established
"plan-implement review blocking → warning not blocking" precedent.

### D4 — Contract tests assert routes/transitions, not answer quality

Per the paper §6, a route-contract test asserts, e.g., `route_after_validation(state) ==
"retry"` when `error` is set and attempts remain — a property of the deterministic routing
logic, independent of any LLM output. This is testable exactly because route functions are
small pure functions of state (D-through-line). Agent-output quality remains out of scope for
this harness.

### D5 — Harness is bash-only; JS routes get a review rubric

The harness is bash by mandate, not merely by convenience (Global Constraint: all mechanism
scripting is bash). Extracted `scripts/*.sh` decision functions (e.g. a `route_after_*` shell
function) are pure and bats-testable by sourcing the script and asserting the printed label for
a fixture. JS workflow route helpers inside `.claude/workflows/*.js` are orchestration, not
mechanism scripting, and are therefore **not** given a JS test harness — even if `node` is
available (OQ2) — because that would introduce a non-bash scripting surface. For JS route
helpers, `route-verify` supplies a `workflow-review` rubric (are route helpers pure, small,
fixture-documented?).

---

## Phase 0 — Housekeeping

### Goal

Confirm a clean ledger, enforce the `0.3.2` hard dependency (OQ1 resolved), acknowledge the
two accepted-and-deferred design bugs, and record the bash/markdown code-review gate before any
edits.

### Prerequisites

Plan 3.2 Phase (Commit & Tag) complete `[x]`; current max tag `0.3.2` (Plan 3.2 landed via PR #58).

### Steps

1. Run `git status` — confirm the working tree is clean except this plan file.
2. Run `git tag --list '0.3.*'` — confirm `0.3.2` (Plan 3.2) is tagged. Per OQ1 this is a
   **hard dependency, and it is satisfied** (`0.3.2` landed on `master` via PR #58). The check is
   a guard: in the unlikely event `0.3.2` is missing at implementation time, **HALT** and
   coordinate rather than tagging `0.3.3` against a missing base.
3. List open git-bug issues (`git bug bug status:open` — the subcommand is `git bug bug`, and
   `--status open` / a `status:open` query filter it; there is no `ls`). Two bugs already track
   this plan and are **accepted-and-deferred, not blockers**: `51366d1` (external-citation
   provenance — addressed by the wiki ingest, see Overview) and `25ad4c3` (OQ2 JS route-helper
   coverage — a standing tradeoff, see OQ2). Confirm no *new* conflicting bug has been filed
   against the seven recommendation areas beyond these two.
4. Note in the phase ledger that all Plan 3.3 phases use `/script-review` + `/markdown-review`
   as their code-review gate (no Swift).

### Checklist

- [x] Working tree clean (except `plans/Plan3.3.md`)
- [x] `0.3.2` tag confirmed present (hard dependency — already satisfied via PR #58); HALT-and-coordinate only if unexpectedly absent (OQ1)
- [x] Bugs `51366d1` and `25ad4c3` acknowledged as accepted-and-deferred; no *new* conflicting bug
- [x] Ledger notes the bash/markdown gate for this plan

---

## Phase 1 — Principle & vocabulary lock

### Goal

Lock the paper-derived vocabulary, sharpen the Repeatable-process principle, and record the
bash-only scripting mandate so every later phase cites a single canonical source (rec #2).

### Interfaces

- **Consumes:** `CLAUDE.md` §Repeatable-process principle; `coding-standards` references
  (`05-ScriptDevelopment.md`); `workflow-review` SKILL.md.
- **Produces:** `coding-standards/references/workflow/01-WorkflowRouteDiscipline.md` (canonical vocabulary:
  decision signals, route-functions-small, fail-closed, retry budget, orchestration-vs-logic,
  when-not-to-use); a one-line CLAUDE.md sharpening + link; the **bash-only scripting mandate**
  recorded in CLAUDE.md and `05-ScriptDevelopment.md`; a route-functions-small rule mirrored
  into `workflow-review`.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Create `coding-standards/references/workflow/01-WorkflowRouteDiscipline.md` defining each vocabulary
   term with a one-paragraph rationale and a short bash/JS example. This is the doc D2/D4/D5
   reference; keep it self-contained so later phases link rather than restate.
2. Add a one-line sharpening to the CLAUDE.md Repeatable-process principle and a pointer to the
   new reference (see D2 block). Do not expand CLAUDE.md beyond one sentence + one link.

   ```markdown
   > Route functions stay small: deterministic branching lives in code, judgment lives in
   > agents. See `coding-standards` → `references/workflow/01-WorkflowRouteDiscipline.md`.
   ```

3. Record the **bash-only scripting mandate** (Global Constraint) in two places: a one-line hard
   rule in CLAUDE.md's Repeatable-process principle, and a normative statement in
   `05-ScriptDevelopment.md` naming bash as the only permitted mechanism-scripting language and
   the Workflow `.js` orchestration files as the sole exception.

   ```markdown
   > Mechanism scripts are bash only (`.sh`). No Python/Node/Ruby for scripting. Workflow
   > orchestration `.js` files are the Workflow tool's surface, not mechanism scripts.
   ```

4. Mirror the route-functions-small rule into `workflow-review` as a review dimension (routing
   logic should be small, pure, and free of embedded judgment), citing the reference.
5. Cross-link `05-ScriptDevelopment.md` ↔ `17-WorkflowRouteDiscipline.md`.

### Checklist

- [x] `17-WorkflowRouteDiscipline.md` created; all six terms defined with examples
- [x] CLAUDE.md sharpening ≤ 1 sentence + 1 link; map does not grow (net ≤ 2 lines over its 128-line baseline)
- [x] Bash-only mandate recorded in CLAUDE.md and `05-ScriptDevelopment.md`
- [x] `workflow-review` gains the route-functions-small dimension, citing the reference
- [x] `05` ↔ `17` cross-links present
- [x] `markdown-review` run on all changed markdown; findings fixed

---

## Phase 2 — Chain-trigger enhancements

### Goal

Give the promote/extract triggers concrete "when-it-fits" decision signals (rec #1) and require
a "when NOT to use" section in their output (rec #6).

### Interfaces

- **Consumes:** `skill-review/scripts/skill-signals.sh` + `tests/skill-signals.bats`;
  `workflow-promote`, `script-extract`, `workflow-create` SKILL bodies;
  `17-WorkflowRouteDiscipline.md`.
- **Produces:** decision-signal detection (extension to `skill-signals.sh` or a sibling script)
  - bats coverage; consumption wiring in `workflow-promote` and `script-extract`; mandatory
  "when NOT to use" output sections in `workflow-create` and `script-extract` templates.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Extend `skill-signals.sh` (or add a sibling `decision-signals.sh` in the same `scripts/`
   dir) that scans a skill body for the five advisory signals from the reference: durable
   state across steps, explicit-branch dependence, repair-route-on-failure, human-review gate,
   audit-trail need. Output is advisory (D3): print signals + a recommendation, exit 0.

   ```bash
   # advisory only — never blocks
   detect_decision_signals "$skill_md" # -> prints matched signals + "consider: promote|extract|keep"
   ```

2. Add bats fixtures covering both a signal-rich skill (recommends promote/extract) and a
   signal-poor skill (recommends keep) — the true-positive and true-negative directions.
3. Wire `workflow-promote` and `script-extract` to run the detector and quote its advisory
   output in their assessment step, citing `17-WorkflowRouteDiscipline.md`.
4. Add a mandatory **"When NOT to use"** section to the output template of both
   `workflow-create` and `script-extract` (rec #6): every promotion/extraction must name the
   simpler alternative it beats and the case where the simpler form is better.

### Checklist

- [x] Decision-signal detector added; advisory-only (exit 0), never blocking
- [x] bats covers signal-rich and signal-poor fixtures; suite passes
- [x] `workflow-promote` and `script-extract` consume and quote the detector output
- [x] `workflow-create` and `script-extract` templates require a "When NOT to use" section
- [x] `shellcheck` clean; `shfmt` applied
- [x] `script-review` run on changed scripts; `markdown-review` on changed skills; findings fixed

---

## Phase 3 — Route-contract harness + `route-verify` skill

### Goal

Deliver an executable route-contract test capability (rec #3, greenfield) as a bats-first
harness driven by a new `route-verify` skill, wired into the review gates.

### Interfaces

- **Consumes:** extracted `scripts/*.sh` decision functions; `.claude/workflows/*.js` route
  helpers; `script-review`, `workflow-review` SKILL bodies; `17-WorkflowRouteDiscipline.md`;
  D1/D4/D5.
- **Produces:** `.claude/skills/route-verify/` (SKILL.md + `scripts/` harness + `tests/`);
  a documented fixture format (state → expected label); wiring into `script-review` (bash
  routes) and `workflow-review` (JS route rubric).

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Create the `route-verify` skill by invoking `/skill-creator` (the canonical skill-authoring
   entry point), giving it a WHEN-only description (D1 block) disambiguated from `script-review`
   (bash lint) and `verify` (multi-dimensional phase verdict): `route-verify` verifies
   *route/state-transition contracts against fixtures*. The `/skill-review` + `/context-review`
   pass in Step 5 validates the result; skill-creator is the authoring tool, those are the audit.
2. Build the bash-first harness: a script that sources a target `scripts/*.sh`, invokes its
   named route function with a fixture (state expressed as env vars or a small file), and
   asserts the printed label. Provide a documented fixture format.

   ```bash
   # fixture: state -> expected label
   assert_route "route_after_validation" "error= attempts=1" "execute"
   assert_route "route_after_validation" "error=E attempts=1" "retry"
   assert_route "route_after_validation" "error=E attempts=99" "fail"
   ```

3. Add a `tests/` bats suite proving the harness itself works on a checked-in sample route
   function (true-positive and mismatch-detected directions).
4. Wire `script-review` to invoke `route-verify` whenever a changed script contains a decision
   function; wire `workflow-review` to apply the JS route rubric (D5): route helpers must be
   pure, small, and fixture-documented.
5. Run `/skill-review` on `route-verify` and `/context-review` to confirm no trigger collision
   (Risk R1). If unresolvable, apply the D1 fallback (fold into `script-review`, drop the skill)
   and record it in the Decision Log.

### Checklist

- [x] `route-verify` skill created via `/skill-creator`; description WHEN-only, third person, ≤ 500 chars, disambiguated
- [x] Bash harness asserts route labels over a documented fixture format
- [x] `tests/` bats suite passes (asserts both match and mismatch detection)
- [x] `script-review` invokes `route-verify` on scripts with decision functions
- [x] `workflow-review` applies the JS route rubric
- [x] `/skill-review` + `/context-review` run; no unresolved collision (or D1 fallback recorded)
- [x] `shellcheck` clean; `shfmt` applied
- [x] `script-review` run; `markdown-review` on changed skills; findings fixed

---

## Phase 4 — Orchestration-vs-logic split

### Goal

Codify the paper's `graph.py`/`logic.py` separation (rec #5): workflow scripts express routing
and state; domain judgment is delegated to agents, not embedded inline.

### Interfaces

- **Consumes:** `workflow-create/references/authoring-checklist.md`; `workflow-review` SKILL
  body; `17-WorkflowRouteDiscipline.md`.
- **Produces:** a separation-of-concerns authoring rule in `workflow-create`; a matching review
  dimension in `workflow-review` that flags domain logic embedded in a workflow script.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Add to `workflow-create`'s authoring checklist: a workflow `.js` should contain orchestration
   only (phases, fan-out, route helpers, schemas); domain judgment belongs in `agent()` calls or
   extracted scripts, not inline in the script body.
2. Add a `workflow-review` dimension that flags a workflow embedding domain logic (heuristics,
   scoring, content transforms) inline rather than delegating, citing the reference.
3. Add one worked before/after example to `17-WorkflowRouteDiscipline.md` (or link an existing
   workflow) showing the split.

### Checklist

- [x] `workflow-create` authoring checklist gains the orchestration-vs-logic rule
- [x] `workflow-review` gains the embedded-domain-logic dimension
- [x] Reference doc has a before/after example of the split
- [x] `markdown-review` run on all changed markdown; findings fixed

---

## Phase 5 — Loop & resume discipline

### Goal

Name two patterns: fail-closed loop termination with an explicit retry budget (rec #4), and
checkpoint/resume discipline (rec #7).

### Interfaces

- **Consumes:** `verify`, `phase-review`, `law-verify` SKILL bodies; `plan-implement`,
  `phase-ledger` SKILL bodies; `workflow-create/references/authoring-checklist.md`;
  `17-WorkflowRouteDiscipline.md`.
- **Produces:** a fail-closed + retry-budget rule in the verification skills and the
  `workflow-create` loop-pattern reference; a checkpoint/resume discipline note in
  `plan-implement`, `phase-ledger`, and `workflow-create`.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Add the fail-closed pattern to `verify`, `phase-review`, and `law-verify`: an exhausted
   verification loop terminates in an explicit "unverified / blocked" verdict with a bounded
   retry budget, never a soft pass or a fabricated success. Cite the reference.
2. Add a loop-pattern note to `workflow-create`'s reference: `while`/loop-until stages carry an
   explicit budget and a fail-closed terminal branch (aligns with the Workflow tool's
   loop-until-dry / budget patterns).
3. Document checkpoint/resume discipline (rec #7): persist route-relevant fields in durable
   state so a resumed run reconstructs without re-running agents; note `plan-implement`'s
   per-phase review gate as a HITL interrupt and `phase-ledger` as the durable audit trace.
4. Ensure `phase-ledger`'s role as the resumable trace is explicit and cross-linked.

### Checklist

- [x] `verify`, `phase-review`, `law-verify` state the fail-closed + retry-budget terminal rule
- [x] `workflow-create` reference documents the budgeted, fail-closed loop pattern
- [x] Checkpoint/resume discipline documented in `plan-implement` and `phase-ledger`
- [x] `phase-ledger` framed as the durable audit/resume trace; cross-links present
- [x] `markdown-review` run on all changed markdown; findings fixed

---

## Phase 6 — Exports, Docs, CHANGELOG

### Goal

Finalise documentation, refresh the skill graph, run the context-efficiency audit, and record
the CHANGELOG entry.

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Update `.claude/PROJECT.md` skill-configuration table with the new `route-verify` skill and
   any changed skill roles.
2. Regenerate the skill dependency graph via `/skill-graph` (new `route-verify` node; new
   `script-review → route-verify` and review-gate edges).
3. Run `/context-review`; resolve all Must-fix items before proceeding.
   - CLAUDE.md must remain a lean map (no net growth beyond ~2 lines over its 128-line baseline; no duplicated skill procedures).
   - All skill `description:` fields must be WHEN-only, third person, ≤ 500 chars.
4. Add a CHANGELOG entry per phase completed in this plan.
5. Update the Evolution series progress table in CHANGELOG.md.

### Checklist

- [x] New skills created (invoked `/skill-creator` for `route-verify` in Phase 3); CLAUDE.md updated if needed
- [x] `.claude/PROJECT.md` lists `route-verify` and updated skill roles
- [x] `/skill-graph` regenerated; new node and edges present
- [x] `/context-review` run; all Must-fix items resolved
- [x] Stale skill references removed from CLAUDE.md
- [x] CHANGELOG entries added for all phases
- [x] Evolution table updated
- [x] All new public symbols have doc comments — **N/A** (no Swift; plan adds no public symbols)
- [x] CLAUDE.md overview-table reference docs updated — **N/A** (no API or reference-doc change this plan)
- [x] `markdown-review` run on all changed markdown; findings fixed

---

## Phase 7 — Commit & Tag

### Goal

Create the `0.3.3` release commit and annotated tag.

### Prerequisites

Phase 6 checklist all `[x]`; OQ1 resolved (version-gap ordering).

### Steps

1. `git status` — confirm the working tree is clean.
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan 3.3 · Phase 7 — Commit & Tag

   Import seven route-discipline recommendations from arXiv:2607.19297 into the
   skill/workflow/script tooling: sharpened Repeatable-process principle, concrete
   promote/extract decision signals, a route-contract test harness and route-verify skill,
   orchestration-vs-logic and when-not-to-use rules, and fail-closed / checkpoint-resume
   patterns. No Swift changes.

   Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>
   ```

4. Tag (adapt base per OQ1 resolution):

   ```bash
   git tag -a 0.3.3 -m "Plan 3.3 complete — paper-derived workflow-route discipline"
   git log --oneline -1
   ```

### Checklist

- [x] Working tree clean
- [x] Commit created with correct message format
- [x] Tag `0.3.3` on HEAD — **deferred to `gh-pr-merge` on `master`** (project rule: tags land on the master merge commit, never on a worktree branch; `phase-implement` Step 14)
- [x] `git describe --tags HEAD` == `0.3.3` — **deferred**: verified after the tag lands on the master merge commit, not on `wt/scratch`

---

## Open Questions

- **OQ1 — Version-gap ordering. RESOLVED & SATISFIED.** **Decision: gapless sequence — Plan 3.3
  hard-depends on Plan 3.2 landing and tagging `0.3.2` first.** This dependency is now met: Plan
  3.2 has been implemented and `0.3.2` is tagged on `master` (PR #58), so the current max tag is
  `0.3.2`. Phase 0 Step 2 re-confirms the tag as a guard; Phase 7 tags `0.3.3` on top of `0.3.2`.
  Recorded here so the dependency was settled before Phase 1 rather than at Phase 0 runtime.
- **OQ2 — JS route helper coverage.** The bash-only scripting mandate settles that no JS test
  harness will be added (D5), so JS workflow route helpers are verified only by the
  `workflow-review` rubric. Open sub-question: is that rubric sufficient, or should route logic
  that needs executable testing be *extracted to a bash helper* the workflow shells out to?
  Revisit if JS route bugs recur. **Tracked as git-bug `25ad4c3`** (standing tradeoff for future
  tooling plans, not a Plan 3.3 blocker).
- **OQ3 — Detector home.** Should decision-signal detection extend `skill-signals.sh` in place
  or ship as a sibling `decision-signals.sh`? Resolve in Phase 2 based on how cleanly the signal
  set composes with the existing scriptability signal.

---

## Implementation History

- `bea796f` Plan 3.3 — register reviewed plan (plan-review passed)
- `1a458ad` Plan 3.3 · Phase 0 — Housekeeping
- `e556b41` Plan 3.3 · Phase 1 — Principle & vocabulary lock
- `7fee54a` Plan 3.3 · Phase 2 — Chain-trigger enhancements
- `81bdaf7` Plan 3.3 · Phase 3 — Route-contract harness + route-verify skill
- `66f382a` Plan 3.3 · Phase 4 — Orchestration-vs-logic split
- `bd61fed` Plan 3.3 · Phase 5 — Loop & resume discipline
- `9e287d0` Plan 3.3 · Phase 6 — Exports, Docs, CHANGELOG
- `a1e97a6` Plan 3.3 · Phase 7 — Commit & Tag
- `7847698` plans/INDEX.md: mark Plan 3.3 complete
