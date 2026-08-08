---
name: session-refine
description: This skill should be used when the user asks to improve or tune the harness, after a plan phase completes and recurring friction was felt, or when learnings.md has grown and has not been pruned in a while.
allowed-tools: [Bash, Agent, Skill]
---

# session-refine

Cross-session harness synthesis: reads the persistent record and session context,
proposes targeted CRUD operations to memory and skill layers, and applies the
top confirmed items.

Distinct from `session-audit` (one-session behavior gaps) and `learning-capture`
(reactive single-lesson capture). This skill synthesizes across sessions to close
the recurrence loop that currently requires manual escalation.

## Invocation

```text
/session-refine [<session brief>]
```

- `<session brief>` — optional free-text summary of friction, corrections, and
  recurring patterns noticed this session. If omitted, the synthesis agent works
  from the persistent record alone.

---

## Step 1 — Gather the persistent record

Run the deterministic context script and capture its output:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/skills/session-refine/scripts/session-refine-context.sh"
```

The script emits four labelled sections:

| Section | Content |
|---|---|
| `=== LEARNINGS ===` | Full `learnings.md` with line numbers |
| `=== RECURRENCE TABLE ===` | Tag counts; each line prefixed `RECURRING` (≥ 2) or `NEW` |
| `=== MEMORY INDEX ===` | Full `memory/MEMORY.md` |
| `=== SKILL DESCRIPTIONS ===` | One line per skill: `<name>: <description>` |

Retain the full output — it is the synthesis agent's input in Step 2.

---

## Step 2 — Synthesize CRUD proposals

Dispatch a synthesis agent with the Step 1 output and the session brief.

> **Synthesis agent brief**
>
> You are a harness synthesis agent for the InductiveKeyPath project. Your job is to
> propose CRUD operations that improve the project's memory and skill layers based on
> recurring patterns, friction signals, and the persistent record below.
>
> Input provided:
>
> 1. The persistent record (four sections from `session-refine-context.sh`)
> 2. A session brief describing friction, corrections, and recurring patterns noticed
>    this session (may be empty)
>
> **CRUD schema** — propose only operations from this table:
>
> | `op` | Target | When to propose |
> |---|---|---|
> | `CAPTURE` | `learnings.md` (one-liner lesson) | A non-obvious lesson or correction recurred |
> | `NEW_MEMORY` | `memory/<slug>.md` + MEMORY.md pointer | A structured observation with Why/How-to-apply; too long for a one-liner |
> | `NEW_SKILL` | New skill stub via `skill-creator` | A recurring judgment task has no skill covering it |
> | `SDO_FIX` | `description:` field in an existing skill | A skill description contains a workflow summary, capability list, or nuance clause |
> | `LANG_GATE` | Issue + gate recommendation | A banned language (Python, zsh, bash3, Perl) appeared in generated scripts or workflow files more than once across sessions |
>
> **Required columns for every proposal:**
>
> | Column | Description |
> |---|---|
> | `op` | One of: `CAPTURE`, `NEW_MEMORY`, `NEW_SKILL`, `SDO_FIX` |
> | `target` | File path, skill name, or `learnings.md` |
> | `content` | The exact text to write or the description fix |
> | `citation` | Direct quote or file:line reference from the input that supports this proposal |
> | `confidence` | `high` or `med` (see rule below) |
>
> **Confidence assignment rule:**
>
> - `high` — requires a direct citation: a `RECURRING` tag in the recurrence table, an explicit
>   user correction, or a verbatim lesson from the session brief. No citation = not `high`.
> - `med` — plausible from context but no direct citation; inference from patterns.
> - Below `med` — silently drop; do not include in the proposal table.
>
> **CAPTURE vs NEW_MEMORY decision rule:**
>
> - **One-liner** (single action-oriented sentence, ≤ 120 characters, no Why/How-to-apply body
>   needed) → `CAPTURE` (goes into `learnings.md`)
> - **Structured body** (needs a Why section, a How-to-apply section, or is longer than one
>   sentence) → `NEW_MEMORY` (goes into `memory/<slug>.md` with a MEMORY.md pointer)
>
> **Language compliance sweep** — scan the LEARNINGS and MEMORY INDEX for any mention of
> banned language violations: Python scripts, zsh scripts, bash3 (`#!/bin/bash`) shebangs,
> Perl scripts, or workflow files with wrong extensions. For each violation pattern found:
>
> - If it appears once → `CAPTURE` (one-liner reminder in `learnings.md`).
> - If it appears in ≥ 2 sessions or recurs despite a prior CAPTURE → `LANG_GATE`: propose
>   filing an issue to tighten the matching pre-commit hook (`block-zsh-hazards.sh` for
>   zsh/bash3, scripting-language-policy guard for Python/Perl, a new gate for workflow
>   extensions). Include the specific gate recommendation in `content`.
> - Assign `confidence: high` when the citation is a `RECURRING` tag; `med` when inferred
>   from a single learning entry.
>
> Return a Markdown table with one row per proposal. Include only `confidence: high` and
> `confidence: med` rows. Order by confidence descending, then by actionability.

---

## Step 3 — Present and confirm

Display the synthesis agent's proposal table to the user.

Default apply scope: **`confidence: high` items only, top 2 maximum**.

Ask for confirmation before applying:

```text
Proposed CRUD operations (top items, high confidence only):

<table from synthesis agent>

Apply the top N high-confidence items? [Y/n]  (default: Y)
Alternatively, specify item numbers to apply or skip.
```

If the user confirms with no changes, proceed with the default scope.
If the user requests a different selection, apply the specified items.
If the user declines, stop and report which items were skipped.

---

## Step 4 — Apply

For each confirmed proposal, dispatch the handler matching its `op`:

| `op` | Handler |
|---|---|
| `CAPTURE` | Invoke `/learning-capture "<content>" [tag]` |
| `NEW_MEMORY` | Write `memory/<slug>.md` with the structured content; append a pointer line to `memory/MEMORY.md` |
| `NEW_SKILL` | Invoke `/skill-creator <skill-name>` with the use-case description as context |
| `SDO_FIX` | Edit the `description:` field in the skill's `SKILL.md` — triggering conditions only (SDO rule) |
| `LANG_GATE` | Invoke `/issue-create` with the gate-gap description from `content`; note which hook file to extend |

After applying all items:

1. If any `SDO_FIX` was applied, run `skill-signals.sh` to verify no blocking signals
   were introduced:

   ```bash
   REPO=$(git rev-parse --show-toplevel)
   /opt/homebrew/bin/bash "$REPO/.claude/skills/skill-review/scripts/skill-signals.sh" <skill-name>
   ```

2. Report what was applied and any items that were skipped or deferred.

---

`scripts/session-refine-context.sh` — deterministic context gatherer (four sections)
`tests/run-tests.sh` — recurrence detection and section completeness tests

`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`

## Post-completion audit (optional)

After this skill completes, run:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/scripts/session-subagent-audit.sh" \
  --since-minutes 90 --sidechains
```

to audit spawned subagent contexts and surface scriptability candidates.
