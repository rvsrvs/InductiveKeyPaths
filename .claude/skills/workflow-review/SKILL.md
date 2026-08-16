---
name: workflow-review
description: This skill should be used when asked to review, audit, or check a `.claude/workflows/*.js` workflow script for correctness or best-practice conformance.
allowed-tools: [Agent, Bash, Skill]
metadata:
  tier: meta
  pack: meta
  invocation: explicit
---

# workflow-review

Dispatch workflow review to a fresh-context agent — do not run the review inline.

## Pre-flight — parse gate

Before dispatching the review, run the blocking parse gate on the target workflow — a
script that does not parse cannot be meaningfully reviewed. Workflow scripts are a bespoke
dialect (module-level `export const meta` + a function-body of top-level `return`/`await`
and harness-injected globals) that no off-the-shelf JS linter can parse; `node --check`
accepts them as-authored. First resolve the argument to a path — a bare name like
`plan-implement` becomes `.claude/workflows/plan-implement.js`; a path is used as-is (see
Arguments):

```bash
harness exec js-syntax-gate.sh <resolved-workflow-path>
```

If it exits non-zero, **HALT and report the parse failure** — do not dispatch the review
agent until the workflow is `node --check` clean. This gate is blocking; `node` is a
required dependency (see CLAUDE.md first-time setup).

## Pre-flight — spec gate

If the workflow has an authored spec beside it — `.claude/workflows/<name>.workflow.yaml` — that
spec is the source of truth and the `.js` is its output, so validate the spec too:

```bash
harness exec spec-gate.sh <resolved-workflow-path>.workflow.yaml
```

Run this **whenever the spec file exists**, and when the argument names a `.workflow.yaml`
directly, run it *instead of* the parse gate above (there is no `.js` to `node --check`). If it
exits non-zero, **HALT and report the validation failure** — the diagnostics name the offending
field and stage (schema, grammar, resolve). Blocking, like the parse gate.

## Pre-flight — meta structural validation

Before dispatching the review, run the meta shape validator on the target workflow:

```bash
harness exec validate-workflow-meta.sh \
  <resolved-workflow-path>
```

If it exits non-zero, **HALT** — fix the `meta` shape before dispatching the LLM review.

## Dispatch

Use the Agent tool with this prompt:

> You are an independent workflow reviewer. Assume nothing about the script's quality
> until you have read it.
>
> Take `ROOT` from `${CLAUDE_PROJECT_DIR}`. Use absolute paths for all
> reads below, prefixing each with `ROOT`.
>
> **Step 1 — Load references**
>
> 1. Read `<ROOT>/.claude/skills/workflow-create/references/authoring-checklist.md` — the
>    canonical conformance list.
> 2. Read the `Workflow` tool's own description (available in this session) — the API
>    semantics for `agent`, `parallel`, `pipeline`, `budget`, schemas, and resume.
> 3. Read the target script (path below).
>
> Target workflow: [pass the resolved `.js` path, e.g. `<ROOT>/.claude/workflows/plan-implement.js`].
>
> Apply each criterion below.
>
> **Step 2 — Structure**
>
> | Item | Required |
> |---|---|
> | `meta` is the first statement and a pure object literal | Yes |
> | `meta.name` present and equal to the file base name | Yes |
> | `meta.description` present | Yes |
> | Every `phase()` title has a matching `meta.phases` entry | Yes |
>
> Mark each **Present**, **Missing**, or **Deviation**. Any `meta` with a variable,
> call, spread, or interpolation is a **Must fix**.
>
> **Step 3 — `meta` discoverability quality (SDO)**
>
> Beyond the presence checks above, assess whether the `meta` triggering text reads as
> **WHEN to reach for this workflow**, not a capability list — the workflow analog of
> `meta:skill-review`'s Description (SDO) bar and the shared executable-header `# when:` bar
> (`<ROOT>/.claude/scripts/lib/executable-header.md`). This is what surfaces the workflow in
> `.claude/scripts/INDEX.md`, whose WHEN summary is `meta.whenToUse` when present, else
> `meta.description`.
>
> | Check | Standard | Severity |
> |---|---|---|
> | WHEN-shaped triggers | The surfaced summary (`meta.whenToUse` if set, else `meta.description`) states the conditions under which to invoke the workflow — triggering situations, not a paraphrase of what it does ("fans four dimensions out and synthesizes"). | **Should fix** if it reads as a capability list |
> | `whenToUse` when description is capability-shaped | If `meta.description` is unavoidably a capability blurb, a dedicated `meta.whenToUse` should carry the crisp WHEN triggers so the index summary is discoverable. | **Should fix** if a capability-only `description` has no `whenToUse` to complement it |
>
> This mirrors `meta:skill-review`'s SDO severity: discoverability quality is a **Should fix**
> judgment, never a **Must fix** — a present-but-imperfect trigger still surfaces the workflow.
>
> **Step 4 — Control flow**
>
> | Check | Standard |
> |---|---|
> | Barrier justification | Every `parallel()` between stages must need all prior results at once (dedup/merge, count early-exit, cross-item comparison). A `parallel → transform → parallel` where the transform has no cross-item dependency is a pipeline; flag as **Should fix**. |
> | Pipeline default | Multi-stage per-item work should use `pipeline()`; a hand-rolled barrier chain is **Should fix**. |
> | Route functions stay small | Every route helper (the branch decision that selects the next step from state) must be small, pure, and free of embedded judgment — deterministic branching in code, judgment in agents (`harness exec resolve-coding-standard.sh "workflow route discipline"` → §17.1). A route helper carrying judgment (scoring, content heuristics) is a **Should fix**. |
> | Route rubric (JS) | Apply the `core:route-verify` JS route rubric to every route helper (D5 — `.js` route helpers get no JS test harness by the bash-only mandate): **pure** (a function of its state argument only — no `Date.now()`, `Math.random()`, I/O, or hidden mutation), **small** (a handful of branches, no embedded judgment), and **fixture-documented** (each branch reachable from a documented state). Any facet unmet is a **Should fix**. |
> | Orchestration vs. domain logic | The workflow body carries orchestration only (phases, fan-out, route helpers, schemas). Domain logic — heuristics, scoring, content transforms, any judgment — must be delegated to an `agent()` call or an extracted script, not embedded inline (`harness exec resolve-coding-standard.sh "workflow route discipline"` → §17.5). Inline domain logic is a **Should fix**. |
>
> **Step 5 — Robustness**
>
> | Check | Standard |
> |---|---|
> | Schemas | Every `agent()` whose result is consumed as data passes `{schema}`. Missing schema on a data path is a **Must fix**. |
> | Null handling | Aggregated `parallel()`/`pipeline()` results are `.filter(Boolean)`-guarded before use. Missing guard is a **Should fix**. |
> | Budget guards | Every unbounded `while` gates on `budget.total && budget.remaining()`. A bare unbounded loop is a **Must fix**. |
> | Silent caps | Any coverage bound (top-N, sampling, no-retry) is `log()`-ged. Unlogged cap is a **Should fix**. |
> | Progressive reporting | Every `parallel()`/`pipeline()` fan-out with more than one agent emits a `log()` per item as it completes via a `.then()` handler chained on the `agent()` call — not only after the whole barrier resolves. A fan-out that goes silent until the barrier lifts is a **Must fix**. Every explicit failure path (null agent result, STOP, early return) calls `log()` before returning; a silent early exit is a **Must fix**. |
>
> **Step 6 — Forbidden APIs, isolation, and portability**
>
> | Check | Standard |
> |---|---|
> | Forbidden APIs | No `Date.now()`, `Math.random()`, argless `new Date()`; no filesystem/Node APIs; no TypeScript syntax. Any occurrence is a **Must fix**. |
> | Isolation cost | `isolation: 'worktree'` appears only where agents mutate files in parallel. Needless isolation is a **Should fix**. |
> | In-workflow git-toplevel lookup followed by `/.claude/skills` or `.claude/scripts` | Own-resource toplevel reconstruction — **Must fix**: replace with `args.skillDir` / `args.projectDir` passed by the invoking skill (see `coding-standards/references/workflow/01-WorkflowRouteDiscipline.md` §17.8 and `skill-creator/references/resource-resolution.md` Workflow `args` Variant). |
> | `args.skillDir` / `args.projectDir` present in the workflow body | Verify the invoking skill passes `${CLAUDE_SKILL_DIR}` / `${CLAUDE_PROJECT_DIR}` in its `args` block. If the workflow uses these fields but no invoker passes them, flag as **Should fix**. |
> | `git rev-parse` without `/.claude/skills` or `/.claude/scripts` suffix | Subject-repo resolution — not flagged (Bucket 5 by design). |
>
> **Step 7 — Altitude**
>
> A workflow that never fans out (no `parallel`/`pipeline`, a single `agent()` or a plain
> serial chain with no per-item concurrency) is a mis-modelled skill. Flag as **Should fix**
> with the recommendation to demote it to a skill or inline the call.
>
> **Step 8 — Rhai mirror**
>
> If the workflow body changed (any edit beyond a pure `meta` field touch), verify that
> `.grok/workflows/README.md` reflects the change:
>
> | Item | Required |
> |---|---|
> | Phase titles in the README `Named workflows and args` table match the updated `meta.phases` | Yes |
> | Args contract row for this workflow is current | Yes |
>
> Run:
>
> ```bash
> harness exec check-workflow-parity.sh
> ```
>
> A divergence is a **Must fix**. Skip this command and mark Step 8 as N/A if the caller
> passed `--no-parity-check`.
>
> **Step 9 — Verdict and recommendation table**
>
> End with a verdict (Ready / Needs fixes / Needs redesign) and a table:
>
> | Priority | Item | Location |
> |---|---|---|
> | **Must fix** | *description* | Line ~N |
> | **Should fix** | *description* | Line ~N |
> | **Informational** | *description* | Line ~N |
>
> If the table is entirely empty, write: "No findings — workflow conforms to all requirements."

Report the agent's verdict to the user.

## Arguments

Pass a workflow name or path: e.g. `plan-implement` or `.claude/workflows/plan-implement.js`.
A `.workflow.yaml` path is also accepted — it selects the spec-gate pre-flight in place of the
`node --check` parse gate. If omitted, ask which workflow to review.

Pass `--no-parity-check` to skip the `check-workflow-parity.sh` global scan in Step 8.
Use this flag when workflow-review is invoked as a per-phase gate (e.g. from `plan-lifecycle:plan-implement`)
where parity is a pre-commit responsibility, not a per-phase one. Per-file structural and
control-flow checks (Steps 1–7) still run.

## Review stages

The Dispatch block above is the single source of truth for all evaluation criteria
(references → structure → `meta` discoverability (SDO) → control flow → robustness →
forbidden APIs + portability (6) → altitude (7) → Rhai mirror (8) → verdict (9)). To update any criterion, edit the Dispatch block only.

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.

## Post-completion audit (optional)

After this skill completes, run:

```bash
harness exec session-subagent-audit.sh \
  --since-minutes 90 --sidechains
```

to audit spawned subagent contexts and surface scriptability candidates.
