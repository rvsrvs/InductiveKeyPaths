---
name: workflow-create
description: This skill should be used when asked to create, draft, or scaffold a new workflow, or to turn a multi-agent orchestration idea into a `.claude/workflows/*.js` script.
allowed-tools: [Read, Write, Edit, Bash, Skill]
metadata:
  tier: meta
  pack: meta
  invocation: discovered
---

# workflow-create

Author a new `.claude/workflows/*.js` script — a deterministic orchestration the
`Workflow` tool runs (fan-out, pipeline, structured output, budgets, resume).

The canonical authoring API is the `Workflow` tool's own description, always loaded
when the `Workflow` tool is available. This skill does not restate it. It supplies the decision
to write a workflow at all, the project conventions, and the gotcha checklist.

## Is it workflow-shaped

Write a workflow only when the work is genuinely multi-agent orchestration:

- Fan-out over N independent items, or independent dimensions that can run in parallel.
- A find → verify → synthesize shape.
- Loop-until-dry or accumulate-to-target discovery.

If the work is single-agent, single-pass, or judgment/conversation, it belongs in a
**skill**. If it is deterministic single-threaded mechanics (grep, git, jq), it belongs
in a **script** — see the Repeatable-process principle in `CLAUDE.md`. A workflow that
never fans out is a mis-modelled skill.

## When NOT to use (mandatory output section)

Every workflow the authoring loop produces must ship with a **When NOT to use** section
(rec #6, `standards:coding-standards` → `references/workflow/01-WorkflowRouteDiscipline.md` §17.6) — in the
`meta.description` or the wrapping skill body. Name the simpler alternative the workflow beats
and the case where the simpler form is better:

- **Simpler alternative:** a single skill (or a plain serial agent chain).
- **When the simpler form wins:** the work runs a single agent or a serial chain with no
  per-item concurrency — a skill is simpler and correct. Promote to a workflow only when work
  genuinely fans out. A `keep` recommendation from the decision-signal detector
  (`harness exec decision-signals.sh`) belongs here.

## Pre-flight

Run `enforce-worktree-branch.sh --preflight` (`.claude/scripts/INDEX.md`). HALT on non-zero.

## Invoke the workflow

Gather `intent` (orchestration description, required) and `wrap` (create trigger skill,
optional bool, default false) from the user's request. Detect harness and invoke:

| Host | Require | Invoke |
|---|---|---|
| `claude` | `.claude/workflows/workflow-create.js` | `Workflow({name: 'workflow-create', args: {intent, wrap}})` |
| `grok` | `.grok/workflows/workflow-create.rhai` | Grok `workflow` tool with `name: 'workflow-create'` and args |

## Returned status

| status | Action |
|---|---|
| `NOT_WORKFLOW_SHAPED` | Report `reason`; the work belongs in a skill or script instead. |
| `REVIEW_FAILED` | List `findings`; fix the script and re-run. |
| `AGENT_ERROR` | Report which `phase` failed; offer Retry / Abort. |
| `COMPLETE` | Report `scriptPath` (and `skillPath` if wrapped). |

## Project conventions

- Scripts live in `.claude/workflows/`; the file base name must equal `meta.name`.
- A workflow is invoked by name through the `Workflow` tool. The trigger skill — not the
  workflow — runs the worktree pre-flight gate before launching (see `plan-lifecycle:plan-implement`).
- Pass parameters through `args`; never read ambient state a resume cannot reproduce.
- **Resolve directories through `args`, not `git rev-parse` inside the workflow.** For a skill's
  own resources pass `args.skillDir` (the invoking skill supplies `${CLAUDE_SKILL_DIR}`); for
  project files pass `args.projectDir` (`${CLAUDE_PROJECT_DIR}`). An in-workflow
  `.claude/skills…` path reconstructed from the git toplevel is the portability
  anti-pattern `meta:workflow-review` flags **Must-fix** — see `standards:coding-standards` →
  `references/workflow/01-WorkflowRouteDiscipline.md` §17.8 and the Workflow `args` Variant in
  `skill-creator/references/resource-resolution.md`.

**Checkpoint/resume discipline** (`standards:coding-standards` →
`references/workflow/01-WorkflowRouteDiscipline.md`): persist every route-relevant field in durable state
(the workflow journal, or a committed artifact like the `plan-lifecycle:phase-ledger` trace) so a resumed run
reconstructs its position without re-running agents. Forbidden non-deterministic APIs
(`Date.now`, `Math.random`, argless `new Date`) break this — see the authoring checklist.
`plan-lifecycle:plan-implement` is the exemplar: its per-phase review gate is a human-in-the-loop interrupt and
its commit + ledger line is the durable checkpoint a resume reads.

## Wrapping a workflow in a trigger skill

A workflow is not discoverable on its own. To fire it from user intent, pair it with a
thin skill whose body invokes the `Workflow` tool by name and handles the returned status
object. `plan-lifecycle:plan-implement` is the canonical exemplar: SDO trigger → pre-flight gate →
`Workflow({name, args})` → status handling → post-flight. To convert an existing skill
into this shape, use `/meta:workflow-promote`.

## References

- `references/authoring-checklist.md` — flat pre-ship checklist; one checkbox per rule.
- `references/authoring-rules.md` — rule rationale and code examples: `meta` purity,
  pipeline-vs-parallel, schemas, forbidden APIs, budget guards, worktree isolation cost.

## Exemplar

`.claude/workflows/plan-implement.js` — a real workflow with a `meta` literal, JSON
schemas, a justified `parallel()` barrier, and a serial phase loop.

---

`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
