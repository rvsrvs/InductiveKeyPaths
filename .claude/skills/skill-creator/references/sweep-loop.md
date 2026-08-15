# Sweep loop — unit skill + outer turn protocol

Use this when writing a `*-sweep` skill that applies an existing **unit** skill
to every item in a deterministically enumerable set.

The unit skill (and its workflow, if it has one) owns the work. The sweep skill
owns visibility, resume, and “what is next.” Do not copy the unit’s protocol
into the sweep body.

## When a sweep skill is the right shape

A sweep skill is warranted when all of these hold:

- A unit skill already exists for one item (`issue-fix`, `skill-review`, …).
- The remaining-item set can be re-enumerated by a script every turn.
- Each item is itself a named workflow (or an equally heavy unit of work).
- Nested workflow launch is unavailable on at least one host (Grok Host N/A).

It is **not** warranted when:

- The user named one item — invoke the unit skill.
- Items are cheap, independent, and can fan out inside **one** workflow
  (`wiki-audit`).
- The work is a description-only pass (`sdo-audit`) or a generic Agent loop
  (`for-each`).

Do **not** add an enumerate-only workflow. Enumeration is a script.
`workflow-review` altitude flags a workflow that never fans out.

## Resume models

| Model | When | How remaining items disappear |
|---|---|---|
| **Consume** | The unit closes or deletes the item (`issue-fix`) | Re-enumerate. Done items are gone. No checkpoint. |
| **Checkpoint** | The unit only reports (`skill-review`) | Re-enumerate, subtract names in `.claude/checkpoints/<sweep>.md`. |

Interrupted consume-sweeps resume by re-invoking the skill. Interrupted
checkpoint-sweeps resume from the first name not marked done; delete the
checkpoint after the final summary. A missing checkpoint file is an empty
subtract (first turn), not an error.

## Every turn (harness-neutral)

Each response does exactly one unit of work:

1. If a unit workflow just completed, post its result from the host
   completion payload. Do not invent a result.
2. Run the enumerator script.
3. If nothing remains: post the aggregate summary, delete any checkpoint,
   stop.
4. Take the first remaining line.
5. Announce `**[item] K remaining (of T)**`.
6. Dual-dispatch the **unit** workflow (`.grok/workflows/README.md`).
7. **STOP.** Do not write further text. Do not call further tools.

The host completion (Claude task notification, Grok workflow completion)
triggers the next turn. The unit workflow returns a run id immediately —
anything written after launch fabricates a result.

Do not name a host-specific XML tag in the skill body. Describe the
completion event, not the envelope.

## Dual-dispatch the unit, not the sweep

| Host | Require | Invoke |
|---|---|---|
| `claude` | `.claude/workflows/<unit>.js` | Claude `Workflow` `{name:'<unit>', args}` |
| `grok` | `.grok/workflows/<unit>.rhai` | Grok `workflow` `{name:'<unit>', args}` |

Pass `skillDir` / `projectDir` from the **unit** skill’s directory
(`${CLAUDE_SKILL_DIR}/../<unit>` and `${CLAUDE_PROJECT_DIR}`). Missing file
for the host → fail-closed. Do not emulate the unit with ad-hoc subagents.

## Enumerator script

Ship `scripts/enumerate-<items>.sh` with the sweep. Re-run it every turn.

- Locate own resources with `BASH_SOURCE` (Bucket 2).
- Print a stable, machine-readable list (header lines + one item per line).
- Apply filters (`--priority`, `--changed`, `--name`) in the script, not in
  prose `awk`.
- Tests ship in the same commit (`tests/*.bats`).

The skill body calls `scripts/enumerate-<items>.sh`. It does not inline the pipeline.

## Graphy-ness exception

The outer loop stays in the skill because it must launch the unit workflow
and post conversation-visible results. That is a sequential-halt orchestrator
of a named workflow, not a `/workflow-promote` candidate. State the exception
in one sentence in the sweep body so `skill-review` does not treat the loop
as an undeclared promotion.
