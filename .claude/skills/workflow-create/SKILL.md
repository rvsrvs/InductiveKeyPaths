---
name: workflow-create
description: This skill should be used when asked to create, draft, or scaffold a new workflow, or to turn a multi-agent orchestration idea into a `.claude/workflows/*.js` script.
allowed-tools: [Read, Write, Edit, Bash, Skill]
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

## Authoring loop

1. Confirm the work is workflow-shaped (above).
2. Draft the `meta` literal — `name`, `description`, `phases`. Pure literal only.
3. Pick the control-flow shape — `pipeline()` by default; `parallel()` only when a
   barrier is genuinely needed (see checklist).
4. Define a JSON Schema for every agent that must return structured data.
5. Write the body under `.claude/workflows/<name>.js`.
6. Run `/workflow-review` on the script and fix findings.
7. If the workflow needs a discoverable trigger, wrap it in a skill (see below).

## When NOT to use (mandatory output section)

Every workflow the authoring loop produces must ship with a **When NOT to use** section
(rec #6, `coding-standards` → `references/workflow/01-WorkflowRouteDiscipline.md` §17.6) — in the
`meta.description` or the wrapping skill body. Name the simpler alternative the workflow beats
and the case where the simpler form is better:

- **Simpler alternative:** a single skill (or a plain serial agent chain).
- **When the simpler form wins:** the work runs a single agent or a serial chain with no
  per-item concurrency — a skill is simpler and correct. Promote to a workflow only when work
  genuinely fans out. A `keep` recommendation from the decision-signal detector
  (`skill-review/scripts/decision-signals.sh`) belongs here.

## Project conventions

- Scripts live in `.claude/workflows/`; the file base name must equal `meta.name`.
- A workflow is invoked by name through the `Workflow` tool. The trigger skill — not the
  workflow — runs the worktree pre-flight gate before launching (see `plan-implement`).
- Pass parameters through `args`; never read ambient state a resume cannot reproduce.

**Checkpoint/resume discipline** (`coding-standards` →
`references/workflow/01-WorkflowRouteDiscipline.md`): persist every route-relevant field in durable state
(the workflow journal, or a committed artifact like the `phase-ledger` trace) so a resumed run
reconstructs its position without re-running agents. Forbidden non-deterministic APIs
(`Date.now`, `Math.random`, argless `new Date`) break this — see the authoring checklist.
`plan-implement` is the exemplar: its per-phase review gate is a human-in-the-loop interrupt and
its commit + ledger line is the durable checkpoint a resume reads.

## Wrapping a workflow in a trigger skill

A workflow is not discoverable on its own. To fire it from user intent, pair it with a
thin skill whose body invokes the `Workflow` tool by name and handles the returned status
object. `plan-implement` is the canonical exemplar: SDO trigger → pre-flight gate →
`Workflow({name, args})` → status handling → post-flight. To convert an existing skill
into this shape, use `/workflow-promote`.

## References

- `references/authoring-checklist.md` — the pre-ship checklist and the mistakes
  `/workflow-review` flags: `meta` purity, pipeline-vs-parallel, schemas, forbidden APIs,
  budget guards, worktree isolation cost.

## Exemplar

`.claude/workflows/plan-implement.js` — a real workflow with a `meta` literal, JSON
schemas, a justified `parallel()` barrier, and a serial phase loop.
