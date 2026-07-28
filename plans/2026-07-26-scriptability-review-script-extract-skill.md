# Plan 2.16 — Scriptability Review + `script-extract` Skill

> **Landed:** 0.2.16
> **Version target:** `0.2.16`
> **Depends on:** `0.2.15`

---

## Overview

This is a tooling/skills plan with no Swift library changes. It closes the last open
half of CLAUDE.md's repeatable-process principle. Today the skill suite can detect and
transform in **one** direction — a skill that has grown "too graphy" is flagged by
`skill-review`'s graphy-ness signal and promoted to a workflow by `workflow-promote`,
then audited by `workflow-review`. There is no mirror for the opposite smell: a skill
whose prose has grown "too deterministic" — a `step1→step2→step3` run of pure mechanism
that CLAUDE.md already says belongs in a script — has **no detector and no transformer**.
Plan 2.16 adds both halves: a **scriptability** signal inside `skill-review` (the dual of
graphy-ness) and a new **`script-extract`** transformer skill (the dual of
`workflow-promote`) that hands off to the already-existing `script-review` auditor. The
machinery is then dogfooded on the seven git skills, extracting three confirmed
candidates whose inline mechanism is a live violation of the principle.

### Delivered vs. deferred

| Capability | Plan 2.15 state | Plan 2.16 end state |
|---|---|---|
| Determinism detector (skill → script) | absent | scriptability signal in `skill-review` Complexity dimension |
| Determinism transformer (skill → script) | absent | `script-extract` skill, dual of `workflow-promote` |
| Script auditor | `script-review` exists | unchanged; `script-extract` hands off to it |
| Parallelism detector/transformer | graphy-ness + `workflow-promote` | unchanged (regression contract) |
| git-skill inline mechanism | inline bash in `git-commit`, duplicated pre-flight | extracted to `scripts/` + shared `cli-preflight.sh` |

### Unchanged behaviors

Explicit regression contract — the following must behave identically after this plan:

- `workflow-promote`, `workflow-review`, and the graphy-ness signal in `skill-review` — untouched in behavior; scriptability is added *alongside* graphy-ness, not in place of it.
- `script-review` — its audit logic and blocking gates are unchanged; `script-extract` is a new caller, not a modification.
- `git-commit`, `git-push`, and `gh-pr-merge` — their observable end-to-end behavior (same commits, same pre-flight gates, same tags, same re-staging semantics) is byte-for-byte equivalent before and after extraction; only the *location* of the mechanism moves from prose/inline-bash into a script.
- `skill-review` fast mode and deep mode both still run and produce the same verdict shape (scriptability is an added finding type, not a new output contract).

---

## Non-Goals

- No Swift library, macro, or public-API changes — `Sources/` is untouched.
- No new `Package.swift` dependencies; the CLI-first decision order uses only already-installed tools (`markdownlint-cli2`, `vale`, `git`, `gh`).
- Not a rewrite of the git skills — only the three confirmed extractions are performed; other steps stay as prose.
- Does not extend `script-extract` to non-skill prose (e.g. plan bodies) — skills only.
- Does not touch the MCP-backed steps (`BuildProject`, `RunAllTests`) — those are explicitly out of scriptability scope.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| An extraction subtly changes a git-skill's behavior (e.g. `git-commit` 8–9 re-staging semantics, or vale exit-code handling). | Med | Each dogfood phase re-runs the affected skill end-to-end on a real dirty tree and diffs the observable result before commit; gate on `/script-review` (shellcheck + tests) per phase. |
| Scriptability signal over-fires, flagging judgment-laden steps as extractable. | Med | Encode the three disqualifiers (MCP-tool steps, interleaved judgment, user-consent gates) as explicit subtractions in the signal and in `references/`; test the signal against a known judgment-heavy skill and assert zero false positives. |
| `cli-preflight.sh` couples `git-commit` and `git-push` such that a change for one breaks the other. | Low | Keep the shared script parameterized and side-effect-free (report-only, exit codes); both callers pass their own context; add a test invoking it in isolation. |
| Scope creep — extracting more than the three confirmed candidates. | Med | Non-Goals fixes the extraction set; any newly surfaced candidate is logged via `/log-bug`, not implemented in this plan. |

---

## Global Constraints

Project-wide invariants every phase must respect (adapted for a tooling/skills plan):

- **Repeatable-process principle** — deterministic steps belong in `scripts/`; CLI-first decision order (existing brew CLI → else `scripts/<name>.sh`). This plan operationalizes it; it must not violate it.
- **Worktree discipline** — every phase begins with the mandatory pre-flight gate (`enforce-worktree-branch.sh --preflight --rebase`); HALT on non-zero.
- **SDO compliance** — the new `script-extract` skill's `description:` must be WHEN-only, third person, ≤ 500 chars; body < 2,000 words; deterministic logic in `scripts/`, format specs in `references/`.
- **Script hygiene** — every new/modified bash script passes `shellcheck` (zero errors/warnings), `shfmt`, uses `set -euo pipefail`, derives `REPO` via `git rev-parse`, and has test coverage under the skill's `tests/`.
- **No `Package.swift` changes** without explicit user approval (none expected).
- **Behavior-preserving extraction** — extraction moves mechanism, never changes it.
- **Review gate for bash-only phases** — for phases that produce or modify only bash scripts (the dogfood Phases 2–4), `/script-review` is the designated code-review gate (it runs shellcheck, shfmt, structure, and tests); an explicit `code-review` line is intentionally omitted. Phases that touch Swift or non-trivial non-bash code (Phases 1, 6) additionally carry the `code-review` skill gate.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Confirm 2.15 landed/tagged, clean tree, read learnings |
| 1 | `script-extract` skill | Transformer skill (dual of `workflow-promote`): CLI-first decision order, core signal + 3 disqualifiers in `references/`, trim-to-invoke, hands off to `/script-review` |
| 2 | Dogfood #1 — `git-commit` 8–9 | Extract inline markdown-lint + vale bash to a script (live principle violation, done first) |
| 3 | Dogfood #2 — `gh-pr-merge` | Extract plan-final detection + Dewey version-tag derivation to a script |
| 4 | Dogfood #3 — shared `cli-preflight.sh` | `.claude/scripts/cli-preflight.sh` for the duplicated `git-commit`/`git-push` CLI pre-flight |
| 5 | Scriptability detector | Add scriptability as a sibling signal to graphy-ness in `skill-review`'s Complexity dimension |
| 6 | Exports, Docs, CHANGELOG | Update CLAUDE.md repeatable-process section, CHANGELOG entry, context-review |
| 7 | Commit & Tag | `0.2.16` annotated tag on the master merge commit |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Scriptability lives as a sibling signal inside `skill-review`'s Complexity dimension | The dual of graphy-ness must live where graphy-ness lives so both smells are reported together | (a) new top-level dimension; (b) sibling signal in Complexity | Sibling signal in Complexity — matches graphy-ness placement, one review reports both directions |
| D2 | Build the transformer before the detector | We already know the extraction candidates, so the transformer delivers value immediately | (a) detector first; (b) transformer first | Transformer first — dogfood on known candidates, then wire detector to surface future ones |
| D3 | Each git-skill extraction is its own phase with its own `script-review` gate | Behavior-preservation risk is per-skill; a coarse combined phase widens the review/rollback surface | (a) one combined "apply to git skills" phase; (b) one phase each | One phase each — self-contained dogfood + independent rollback unit |
| D4 | `script-extract` reuses `workflow-promote`'s wrap-recipe as its structural template | The two skills are duals; symmetry of structure lowers maintenance cost and reviewer surprise | (a) bespoke structure; (b) mirror wrap-recipe | Mirror wrap-recipe — `script-extract` gets an analogous `references/extract-recipe.md` |

### D1 — Scriptability as a sibling signal in the Complexity dimension

`skill-review`'s Complexity dimension already emits the graphy-ness promotion finding
("Steps N–M fan out / orchestrate agents — promote to a workflow"). Scriptability is its
exact mirror ("Steps N–M are a repeatable process — extract to `scripts/`"). Placing both
in one dimension means a single review pass reports *both* directions a skill can drift,
and the two signals share the same section-walking machinery in `scripts/skill-signals.sh`.
A new top-level dimension would duplicate that walk and split a symmetric concern across two
report sections.

```text
Complexity dimension findings:
  graphy-ness  → AGENT_DISPATCH_HITS + LOOP_LANGUAGE_HITS + FANOUT_HELPER_REFS  → "promote to workflow"
  scriptability → contiguous pure-mechanism run − {MCP steps, judgment, consent} → "extract to scripts/"
```

### D2 — Transformer before detector

The three extraction candidates are already identified (from the 2026-07-26 git-skill
eval), so `script-extract` has real work to do the moment it exists — value lands in
Phase 2. Building the detector first would only re-derive candidates we already have, and
would ship a signal with nothing to act on it. Transformer-first also means the detector in
Phase 5 can be validated against the extractions Phases 2–4 already performed (the skills it
scans should now report *clean*).

### D3 — One phase per git-skill extraction

Behavior-preservation is the dominant risk and it is per-skill: `git-commit` 8–9's re-staging
semantics, `gh-pr-merge`'s Dewey derivation, and the shared pre-flight each fail
independently. Isolating each into its own phase gives each its own end-to-end re-run and
`/script-review` gate, and keeps a broken extraction from blocking the others.

### D4 — Mirror the wrap-recipe

`workflow-promote` carries a `references/wrap-recipe.md` describing the skill→workflow wrap
model with `plan-implement` as the canonical before/after. `script-extract` is its dual, so
it gets an analogous `references/extract-recipe.md` describing the skill→script extraction
model, with `git-commit` 8–9 as the canonical before/after once Phase 2 completes.

---

## Phase 0 — Housekeeping

### Goal

Confirm Plan 2.15 landed and is tagged `0.2.15`, the working tree is clean, and the
implementation learnings have been read before Phase 1 begins.

### Prerequisites

Plan 2.15 Phase 9 (Commit & Tag) complete `[x]`; `plans/INDEX.md` shows 2.15 `complete`.

### Steps

1. Run the mandatory worktree pre-flight gate:

   ```bash
   bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase
   ```

   HALT on non-zero.
2. Run `git status` — confirm the tree is clean (no leftover Plan 2.15 files). Stage and commit any strays as `Plan 2.16 · Phase 0 — Housekeeping`.
3. Confirm `0.2.15` is tagged on master: `git tag --list 0.2.15` and `plans/INDEX.md` row shows `complete` with the tag link.
4. Read `.claude/learnings.md` before starting implementation.

### Checklist

- [x] Worktree pre-flight gate exits 0
- [x] Working tree clean
- [x] `0.2.15` tag present and `plans/INDEX.md` shows 2.15 complete
- [x] `.claude/learnings.md` read

---

## Phase 1 — `script-extract` Skill

### Goal

Create the `script-extract` transformer skill — the dual of `workflow-promote` — that turns
a deterministic run of skill-prose steps into a script and trims the skill body to invoke it.

### Interfaces

- **Consumes:** `workflow-promote`'s `references/wrap-recipe.md` (as structural template); `script-review` skill (handoff target); CLAUDE.md repeatable-process principle (decision order).
- **Produces:** `.claude/skills/script-extract/SKILL.md`; `.claude/skills/script-extract/references/extract-recipe.md`; a `description:` frontmatter registering the skill.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Scaffold the skill via `/skill-creator` at `.claude/skills/script-extract/`. Frontmatter `name: script-extract`; `description:` WHEN-only, third person, ≤ 500 chars — e.g. "This skill should be used when a skill's prose contains a deterministic step-flow that should be extracted to a script, when `skill-review` flags a scriptability finding, or when promoting mechanism out of a skill body into `scripts/`."
2. Author the body as the mirror of `workflow-promote`: identify the **extraction unit** (a maximal contiguous run of pure-mechanism steps), apply the **CLI-first decision order** (existing brew CLI → else write `scripts/<name>.sh`), trim the skill body to *invoke* the script, then hand off to `/script-review`.
3. Encode the **core signal** and the **three disqualifiers** in `references/extract-recipe.md`:
   - Core signal: a `step1→step2→step3` deterministic prose flow (deterministic CLI/git + deterministic branching).
   - Subtract before recommending: (a) MCP-tool steps (`BuildProject`, `RunAllTests`) — bash can't invoke them; (b) interleaved judgment — the script becomes the *gate around* judgment, not a replacement; (c) user-consent gates (e.g. `git-push` main-branch guard).
4. Write the extraction recipe with a placeholder for the `git-commit` 8–9 before/after (filled in Phase 2, closing the loop like `wrap-recipe.md`'s `plan-implement` example).
5. Keep the body < 2,000 words; the deterministic recipe detail lives in `references/`, not the body.

### Checklist

- [x] `.claude/skills/script-extract/SKILL.md` created; `description:` WHEN-only, third person, ≤ 500 chars
- [x] `references/extract-recipe.md` documents core signal + three disqualifiers + CLI-first decision order
- [x] Body < 2,000 words; no deterministic recipe duplicated into the body
- [x] `/skill-review` (fast) run on `script-extract`; findings resolved
- [x] `/markdown-review` clean on new markdown
- [x] `code-review` skill (low effort) run on any bash; violations fixed

---

## Phase 2 — Dogfood #1: `git-commit` Steps 8–9

### Goal

Extract `git-commit`'s inline markdown-lint (`--fix` + re-stage) and vale prose-check bash
(Steps 8–9) into a script invoked by the skill — resolving the live repeatable-process
violation — with byte-for-byte identical observable behavior.

### Interfaces

- **Consumes:** `script-extract` skill (Phase 1); `script-review` skill.
- **Produces:** `.claude/skills/git-commit/scripts/markdown-gate.sh` (or similarly named); trimmed `git-commit` SKILL.md Steps 8–9 that invoke it; completed `git-commit` before/after in `extract-recipe.md`.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Run `/script-extract` against `git-commit` Steps 8–9. CLI-first check: no single brew CLI covers markdownlint-fix + re-stage + vale together → write a script.
2. Author `scripts/markdown-gate.sh`: run `markdownlint-cli2 --fix` on staged markdown, re-stage repaired files, run `vale` with the vendored `.vale/styles/`, preserve the exact exit-code semantics the inline prose had (fail-closed on lint errors, vale advisory vs. blocking per current behavior).
3. Trim `git-commit` SKILL.md Steps 8–9 to a single invocation of `scripts/markdown-gate.sh` with a one-line description of the gate.
4. Add a test under `.claude/skills/git-commit/tests/` exercising the script on a fixture with a fixable lint violation and a vale finding; assert re-staging and exit code.
5. Re-run `git-commit` end-to-end on a real dirty tree; confirm the commit, staging, and gate outcomes are identical to pre-extraction.
6. Fill the `git-commit` 8–9 before/after example in `extract-recipe.md`.

### Checklist

- [x] `scripts/markdown-gate.sh` created; `set -euo pipefail`, `REPO` via `git rev-parse`, errors to stderr
- [x] `git-commit` Steps 8–9 trimmed to invoke the script; no inline lint/vale bash remains in SKILL.md
- [x] Test added under `git-commit/tests/`; passes
- [x] End-to-end `git-commit` re-run confirms identical observable behavior
- [x] `extract-recipe.md` before/after example completed
- [x] `/script-review` run on the new script; all blocking gates pass (shellcheck, shfmt, structure, tests)
- [x] `/markdown-review` clean on changed skill markdown

---

## Phase 3 — Dogfood #2: `gh-pr-merge` Plan-Final + Version-Tag

### Goal

Extract `gh-pr-merge`'s plan-final phase detection and Dewey version-tag derivation from
skill prose into a script that reports its verdict for the skill to act on.

### Interfaces

- **Consumes:** `script-extract` skill; `script-review` skill; `.claude/PROJECT.md` (Dewey rules), `plans/PlanM.md` (max-phase lookup).
- **Produces:** `.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh`; trimmed `gh-pr-merge` detection/derivation steps that invoke it.

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Run `/script-extract` against `gh-pr-merge`'s plan-final detection + version-tag derivation steps. Note the disqualifier boundary: the actual `git tag`/merge action and any user-consent remain in the skill; only the *deterministic derivation* (parse PR title → locate `plans/PlanM.md` → find max phase → is-final? → derive `0.M.0`/`0.M.N` tag) is extracted.
2. Author `scripts/plan-final-tag.sh`: input the PR title (or plan id); output a machine-readable verdict (`IS_PLAN_FINAL=…`, `VERSION_TAG=…`) on stdout. `parse-plan-id.sh` is reusable **only** for the id→file step (Dewey id → `PlanM.md`); it does **not** parse a PR title of the form `Plan M · Phase N — <Title>`, so the title-parsing step is new work — do not expect to reuse it there.
3. Trim the `gh-pr-merge` steps to invoke the script and consume its verdict; the merge/tag actions stay in the skill (they are the judgment/consent gate the script wraps).
4. Add a test under `gh-pr-merge/tests/` covering: a mid-plan phase (not final), a plan-final phase, and a Dewey sub-plan (e.g. `2.16` → `0.2.16`).
5. Re-run the derivation against a known past PR (e.g. the 2.15 final) and confirm it reproduces `0.2.15`.

### Checklist

- [x] `scripts/plan-final-tag.sh` created; deterministic derivation only, actions left in skill
- [x] Emits machine-readable `IS_PLAN_FINAL` / `VERSION_TAG`; reuses `parse-plan-id.sh` for the id→file step only (title parsing is new)
- [x] `gh-pr-merge` steps trimmed to invoke + consume verdict; merge/tag/consent unchanged
- [x] Test covers mid-plan, plan-final, and Dewey sub-plan cases; passes
- [x] Reproduces `0.2.15` on the 2.15 final PR
- [x] `/script-review` run; all blocking gates pass
- [x] `/markdown-review` clean on changed skill markdown

---

## Phase 4 — Dogfood #3: Shared `cli-preflight.sh`

### Goal

Extract the CLI pre-flight logic duplicated between `git-commit` and `git-push` into a single
shared `.claude/scripts/cli-preflight.sh`, covering only the CLI-runnable checks
(examples/format/lint) — **not** build/test, which are MCP-backed and stay in the skills.

### Interfaces

- **Consumes:** `script-extract` skill; `script-review` skill; the pre-flight prose in `git-commit` and `git-push`.
- **Produces:** `.claude/scripts/cli-preflight.sh`; `git-commit` and `git-push` both invoke it in place of their duplicated inline pre-flight.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Run `/script-extract` against the duplicated pre-flight in `git-commit` and `git-push`. Identify the shared, CLI-only subset: examples build, `swiftformat` check, `swiftlint` — explicitly **excluding** `BuildProject`/`RunAllTests` (MCP disqualifier, stay in-skill).
2. Author `.claude/scripts/cli-preflight.sh` in the *shared* `.claude/scripts/` dir (not a skill-local `scripts/`), since two skills consume it. Parameterize any per-caller differences; keep it report-only with exit codes, no side effects beyond formatting.
3. Replace the duplicated inline pre-flight in both `git-commit` and `git-push` with a call to `cli-preflight.sh`; leave the MCP build/test steps as prose in each skill.
4. Add a test under a suitable `tests/` location invoking `cli-preflight.sh` in isolation on a clean and a dirty fixture.
5. Re-run both `git-commit` and `git-push` end-to-end; confirm the pre-flight gate behaves identically for both.

### Checklist

- [x] `.claude/scripts/cli-preflight.sh` created in the shared scripts dir; report-only, parameterized
- [x] Covers examples/format/lint only; `BuildProject`/`RunAllTests` remain in-skill prose
- [x] `git-commit` and `git-push` both invoke the shared script; duplication removed
- [x] Test invokes the script in isolation (clean + dirty fixtures); passes
- [x] Both skills re-run end-to-end; identical pre-flight behavior confirmed
- [x] `/script-review` run; all blocking gates pass
- [x] `/markdown-review` clean on changed skill markdown

---

## Phase 5 — Scriptability Detector in `skill-review`

### Goal

Add a **scriptability** signal to `skill-review`'s Complexity dimension — the dual of
graphy-ness — that emits "Should fix: Steps N–M are a repeatable process; extract to
`scripts/`" findings, so future extraction candidates are surfaced automatically.

### Interfaces

- **Consumes:** `skill-review`'s existing Complexity dimension, `scripts/skill-signals.sh`, `references/criteria.md`; `script-extract` skill (the recommended remedy).
- **Produces:** a scriptability signal in `skill-signals.sh`; a scriptability sub-section in `criteria.md`; updated `skill-review` body wiring the finding into the Complexity dimension.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Add the scriptability computation to `scripts/skill-signals.sh` alongside the graphy-ness signals: detect a maximal contiguous run of pure-mechanism steps, then subtract the three disqualifiers (MCP-tool references, interleaved-judgment markers, user-consent phrases). Emit a count/range under a non-colliding name (e.g. `SCRIPTABILITY_RUN`). Note: `skill-signals.sh` already has a block labelled `# --- Body content: repeatable-process (scriptability) ---` emitting the raw body-content counts `SHELL_FENCE_BLOCKS`, `SHELL_COMMAND_LINES`, `REPEATABLE_TOOL_HITS`; the new contiguous-run-minus-disqualifiers signal is distinct from those — keep it clearly separated and do not reuse those names.
2. Wire the signal into the Complexity dimension in `skill-review`'s SKILL.md so the finding reads "Should fix: Steps N–M are a repeatable process; extract to `scripts/` (run `/script-extract`)", mirroring the graphy-ness "promote to workflow" finding.
3. Document the scriptability criterion in `references/criteria.md` as a sibling to graphy-ness, including the three disqualifiers and the link to `script-extract`.
4. Validate against a **positive** fixture (a skill still containing an un-extracted mechanism run) and a **negative** fixture (a judgment-heavy skill) — assert the signal fires on the former and stays silent on the latter (no false positives).
5. Confirm the skills extracted in Phases 2–4 now report **clean** scriptability (closes the transformer→detector loop from D2).

### Checklist

- [x] Scriptability signal added to `skill-signals.sh` under a non-colliding name (e.g. `SCRIPTABILITY_RUN`), distinct from the existing `SHELL_FENCE_BLOCKS`/`SHELL_COMMAND_LINES`/`REPEATABLE_TOOL_HITS`; three disqualifiers subtracted
- [x] Finding wired into `skill-review` Complexity dimension; recommends `/script-extract`
- [x] `criteria.md` documents scriptability as a sibling to graphy-ness
- [x] Positive fixture fires; negative (judgment-heavy) fixture stays silent
- [x] Phases 2–4 skills now report clean scriptability
- [x] `/script-review` run on the modified `skill-signals.sh`; blocking gates pass
- [x] `/skill-review` (fast) run on the modified `skill-review`; findings resolved
- [x] `/markdown-review` clean on changed markdown

---

## Phase 6 — Exports, Docs, CHANGELOG

### Goal

Update CLAUDE.md's repeatable-process section to reference the new detector/transformer
pair, record CHANGELOG entries, and pass `/context-review`.

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Update CLAUDE.md's **Repeatable-process principle** section to name the now-complete
   detection/transformation pair: scriptability signal (`skill-review`) → `script-extract`
   → `script-review`, as the determinism mirror of graphy-ness → `workflow-promote` →
   `workflow-review`. Keep CLAUDE.md a map — reference the skills, do not inline their
   procedures.
2. Run `/skill-graph` to regenerate the skill invocation graph so the new `script-extract`
   node and `skill-review → script-extract` edge appear.
3. Run `/context-review`; resolve all Must-fix items (CLAUDE.md ≤ its line budget, no
   duplicated skill procedures; all `description:` fields WHEN-only, third person, ≤ 500 chars).
   This subsumes the stale-reference sweep: `/context-review` audits CLAUDE.md for drift, so
   confirm no reference points at mechanism this plan moved (git-commit 8–9 inline lint/vale,
   the duplicated pre-flight) and that the new `script-extract` skill is reflected.
4. Add a CHANGELOG entry for each phase completed in this plan (0–7).
5. Update the Evolution series progress table in CHANGELOG.md.
6. Confirm `plans/INDEX.md` already lists 2.16 (registered by `plan-create`); mark it complete
   only at plan close per the archive flow.

### Checklist

- [x] CLAUDE.md repeatable-process section names the scriptability → `script-extract` → `script-review` pair; remains a map
- [x] `/skill-graph` regenerated; `script-extract` node + edge present
- [x] `/context-review` run; all Must-fix items resolved
- [x] Stale skill references removed from CLAUDE.md (no reference to moved mechanism; `script-extract` reflected) — covered by `/context-review`
- [x] CHANGELOG entries added for all phases
- [x] Evolution table updated
- [x] `/markdown-review` clean on CLAUDE.md and CHANGELOG.md
- [x] `code-review` skill (low effort) run on any changed bash; violations fixed

---

## Phase 7 — Commit & Tag

### Goal

Create the `0.2.16` release commit and annotated tag on the master merge commit.

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. `git status` — confirm the working tree is clean.
2. Stage any files not yet committed.
3. Land the branch and open the plan-final PR per the git/PR flow (`/gh-pr-create` →
   `/gh-pr-review` → `/gh-pr-merge`). The tag lands on the **master merge commit**, not the
   worktree branch.
4. Commit/merge message:

   ```text
   Plan 2.16 · Phase 7 — Commit & Tag

   Adds the determinism mirror of the workflow-promotion machinery: a scriptability
   signal in skill-review and a script-extract transformer skill, dogfooded on the
   git skills (git-commit 8–9, gh-pr-merge plan-final/version-tag, shared cli-preflight).

   Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>
   ```

5. Tag on the master merge commit:

   ```bash
   git tag -a 0.2.16 -m "Plan 2.16 complete — scriptability review + script-extract skill"
   git describe --tags HEAD   # confirm 0.2.16
   ```

6. Run `/plan-archive` to mark 2.16 complete in `plans/INDEX.md` with the PR and tag links.

### Checklist

- [x] Working tree clean
- [ ] Plan-final PR merged to master via `/gh-pr-merge`
- [x] Commit created with correct message format
- [ ] Tag `0.2.16` on the master merge commit
- [ ] `git describe --tags HEAD` == `0.2.16`
- [ ] `plans/INDEX.md` marked complete with PR + tag links via `/plan-archive`

---

## Open Questions

None outstanding. The three extraction candidates, the detector placement (D1), the build
order (D2), and the per-phase extraction structure (D3) were confirmed during the interview.
Any additional scriptability candidate surfaced while implementing is logged via `/log-bug`
for a follow-up plan, per Non-Goals.

---

## Implementation History

- `c466e2a` Plan 2.16 — register plan and apply plan-review fixes
- `17c6057` Plan 2.16 · Phase 0 — Housekeeping
- `c56ff26` Plan 2.16 · Phase 1 — script-extract Skill
- `d07349d` Plan 2.16 · Phase 2 — Dogfood #1: git-commit Steps 8–9
- `79256cb` Plan 2.16 · Phase 3 — Dogfood #2: gh-pr-merge Plan-Final + Version-Tag
- `82dacdc` Plan 2.16 · Phase 4 — Dogfood #3: Shared cli-preflight.sh
- `090e185` Plan 2.16 · Phase 5 — Scriptability Detector in skill-review
- `58eea57` Plan 2.16 · Phase 6 — Exports, Docs, CHANGELOG
- `a1816a5` Plan 2.16 · Phase 7 — Commit & Tag
- `d14ef8f` plans/INDEX.md: mark Plan 2.16 complete
