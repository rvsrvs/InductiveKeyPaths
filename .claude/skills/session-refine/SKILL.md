---
name: session-refine
description: This skill should be used when the user asks to improve or tune the harness, after a plan phase completes and recurring friction was felt, or when learnings.md has grown and has not been pruned in a while.
allowed-tools: [Bash, Read, Agent, Skill, Workflow]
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
/session-refine [<session brief>] [--transcript <path>]
                [--session-id <uuid>] [--most-recent]
```

- `<session brief>` — optional free-text summary of friction, corrections, and
  recurring patterns noticed this session. If omitted, the synthesis agent works
  from the persistent record alone.
- `--transcript <path>` — path to the session's JSONL transcript file. Passed to
  `session-context-growth.sh` in Step 1. If omitted, the script auto-detects the
  current session.
- `--session-id <uuid>` — resolve `<uuid>.jsonl` from the Claude project directories
  and use it as the transcript for `session-context-growth.sh`. Mutually exclusive
  with `--transcript` and `--most-recent`.
- `--most-recent` — select the most recently modified session file that is **not**
  the current session. Use this when opening a fresh context to refine the session
  you just finished. Mutually exclusive with `--transcript` and `--session-id`.

---

## Pre-flight — verify the worktree branch

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase
```

If it exits non-zero, **HALT immediately and await instructions** — do not proceed.

---

## Invoke the Workflow (Gather + Synthesize)

**Dual-dispatch (Claude vs Grok)** — contract: `.grok/workflows/README.md`.

```bash
REPO=$(git rev-parse --show-toplevel)
# --print returns the bare 'claude' or 'grok' token (not 'HARNESS=…').
HARNESS=$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/detect-agent-harness.sh" --print) \
  || { echo "Set AGENT_HARNESS=claude|grok"; exit 2; }
```

| Host | Require | Invoke |
|---|---|---|
| `claude` | `.claude/workflows/session-refine.js` | Claude `Workflow` tool with `name: 'session-refine'` and args below |
| `grok` | `.grok/workflows/session-refine.rhai` | Grok `workflow` tool with `name: 'session-refine'` and args below |

Args (both hosts):

```text
{ sessionBrief: <user-supplied session brief> }
```

Omit `sessionBrief` from args if not supplied. Missing file for host → fail-closed.

---

## On Workflow Completion

The workflow returns a status object. Branch on `status`:

### `PROPOSALS_READY`

The workflow returns `proposals` (array) and `persistentRecord`.

**Step 1 — Present and confirm**

Display the proposal table to the user.

Default apply scope: **`confidence: high` items only, top 2 maximum**.

```text
Proposed CRUD operations (top items, high confidence only):

<table: op | target | content | citation | confidence>

Apply the top N high-confidence items? [Y/n]  (default: Y)
Alternatively, specify item numbers to apply or skip.
```

If the user confirms with no changes, proceed with the default scope.
If the user requests a different selection, apply the specified items.
If the user declines, stop and report which items were skipped.

**Step 2 — Apply**

Match each confirmed proposal's `op` to its handler and invoke it:

| `op` | Handler |
|---|---|
| `CAPTURE` | Invoke `/learning-capture "<content>" [tag]` |
| `NEW_MEMORY` | Write `memory/<slug>.md` with the structured content; append a pointer line to `memory/MEMORY.md` (both paths relative to git worktree root — skip if `memory/` is absent) |
| `NEW_SKILL` | Invoke `/skill-creator <skill-name>` with the use-case description as context |
| `SDO_FIX` | Edit the `description:` field in the skill's `SKILL.md` — triggering conditions only (SDO rule) |
| `LANG_GATE` | Invoke `/issue-create` with the gate-gap description from `content`; pass `--owner maintainer`, `--resolution-path "Extend language-gate hook: <description>"`, `--defer-horizon next-session`; note which hook file to extend |

After all apply operations complete, run `skill-signals.sh` for every skill whose
`description:` was touched (SDO_FIX) or newly created (NEW_SKILL):

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/skills/skill-review/scripts/skill-signals.sh" <skill-name>
```

Report what was applied and any items that were skipped or deferred.

### `AGENT_ERROR`

Report which agent failed (`status.failedAgent`: `gather` or `synthesis`). Both are load-bearing — offer Retry.

---

`scripts/session-refine-context.sh` — deterministic context gatherer (four sections)
`tests/run-tests.sh` — recurrence detection and section completeness tests

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `.claude/skills/skill-review/scripts/refresh-graph.sh session-refine`

## Post-completion audit (optional)

After this skill completes, run:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/scripts/session-subagent-audit.sh" \
  --since-minutes 90 --sidechains
```

to audit spawned subagent contexts and surface scriptability candidates.
