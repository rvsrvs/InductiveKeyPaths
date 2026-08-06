# session-refine — Design Spec

**Date:** 2026-08-06
**Status:** Draft — pending plan-create

---

## Problem

The project has two harness-improvement primitives that each cover a narrow scope:

- **`learning-capture`** — reactive, one lesson at a time, user-triggered.
- **`session-audit`** — detects missed skill invocations and raw-bash patterns *within one session*; recommends handoffs but touches no files.

The gap: no skill synthesizes *across* sessions to detect patterns in what has been repeatedly learned or what friction has recurred, and then proposes durable harness state changes automatically. Lessons accumulate in `learnings.md` without being promoted; skill descriptions grow stale; recurring friction is re-noticed rather than fixed.

Prime Agent's `/refine` command — which reads a full session trajectory and applies minimal CRUD edits to its harness state — is the inspiration. The implementation here must adapt that idea to Claude Code's constraints: no trajectory file access, local filesystem, bash-5 + agent, git as the durable store.

---

## Scope

**In scope (v1):**

- Memory layer: new `learning-capture` entries, new `memory/` file entries
- Skill layer: SDO description tweaks (`description:` field only), new skill stubs via `skill-creator`

**Explicitly out of scope (v1):**

- CLAUDE.md edits (too high blast radius; recurrence signal is the right gate, but that should be a separate escalation step)
- Workflow script creation (delegate to `workflow-create` / `workflow-promote`)
- Persistent cross-session proposal queue (see § Future: celld v2)

---

## Design

### Identity

```yaml
name: session-refine
description: >
  This skill should be used when the user asks to improve or tune the harness,
  after a plan phase completes and recurring friction was felt, or when
  learnings.md has grown and has not been pruned in a while.
allowed-tools: [Bash, Agent, Skill]
```

**Boundary with `session-audit`:**

| | session-audit | session-refine |
|---|---|---|
| Scope | One session's behavior | Cross-session harness state |
| Input | Commit log + skill invocations | learnings.md + memory + session context |
| Output | Gap table → handoff suggestions | CRUD proposal table → auto-apply |
| Touches files? | No | `description:` fields only (SDO_FIX) |
| CLAUDE.md edits | No | No (v1) |

### Invocation

```text
/session-refine [--since <ref>]
```

`--since` scopes the git log for session context (default: branch divergence from `origin/master`).

---

### Step 1 — Gather the persistent record (script)

Run `scripts/session-refine-context.sh`. It emits four sections to stdout:

**LEARNINGS** — full `learnings.md` content with line numbers.

**RECURRENCE TABLE** — tag-grouped count of `learnings.md` entries. Lines sharing the same `[tag]` are counted; any tag with ≥ 2 entries is flagged `RECURRING`. This is fully deterministic: `grep -oP '\[.*?\]' | sort | uniq -c | sort -rn`. No NLP.

**MEMORY INDEX** — `memory/MEMORY.md` content.

**SKILL DESCRIPTIONS** — the `description:` line from every `.claude/skills/*/SKILL.md` (one line per skill, prefixed with the skill name).

---

### Step 2 — Synthesize CRUD proposals (judgment agent)

Dispatch a single fresh-context agent with:

- Full output from Step 1
- A brief of the current session's work (provided by the invoking Claude from its context window: what was attempted, what friction occurred, what corrections happened)

The agent must produce a **typed CRUD table** using exactly this schema. Any row that cannot be assigned `confidence: high` or `confidence: med` is dropped — not listed:

```text
op         | layer  | target                        | content / rationale             | confidence | recurrence
-----------|--------|-------------------------------|--------------------------------|------------|----------
CAPTURE    | memory | [tag] one-line lesson         | why it's non-obvious           | high/med   | new/recurring
NEW_MEMORY | memory | memory/slug.md                | full memory body (type + why)  | high/med   | new/recurring
NEW_SKILL  | skill  | skill-name                    | one-sentence trigger condition  | high/med   | —
SDO_FIX    | skill  | skill-name: old description   | replacement description         | high/med   | —
```

**Op definitions:**

- `CAPTURE` — a `learning-capture` call with specific lesson text and tag; writes to `learnings.md`
- `NEW_MEMORY` — create a new `memory/<slug>.md` file (with correct frontmatter and type) and add a pointer to `MEMORY.md`; used for user/feedback/project/reference memories that are richer than a one-liner
- `NEW_SKILL` — stub a new skill via `skill-creator` with a pre-written trigger description
- `SDO_FIX` — tighten an existing skill's `description:` field (triggering conditions only; the SDO rule)

`CAPTURE` vs `NEW_MEMORY`: if the insight fits on one action-oriented line, use `CAPTURE`. If it needs a structured body (Why: / How to apply: fields, or type: feedback/project/reference), use `NEW_MEMORY`.

**Confidence assignment rule:** `confidence: high` requires the agent to cite either (a) a specific friction moment from the session context brief, or (b) a `RECURRING` tag signal from the script output. `confidence: med` for plausible-but-unconfirmed. Low-confidence proposals are silently dropped.

---

### Step 3 — Present and confirm

Display the CRUD table. Ask: "Apply top items? (y to apply all high-confidence, n to skip, or specify row numbers)"

Default application: `confidence: high` items only, top 2 maximum.

---

### Step 4 — Apply

For each approved item:

| op | action |
|---|---|
| `CAPTURE` | Invoke `/learning-capture "<content>" [tag]` |
| `NEW_MEMORY` | Write `memory/<slug>.md` with correct frontmatter; append pointer line to `memory/MEMORY.md` |
| `NEW_SKILL` | Invoke `/skill-creator` with the trigger description pre-filled as the starting brief |
| `SDO_FIX` | Edit the target `SKILL.md`'s `description:` field in-place |

`SDO_FIX` and `NEW_MEMORY` are the only direct file edits in this skill. `SDO_FIX` blast radius is one line in one file; `NEW_MEMORY` adds one file and one line.

---

### File layout

```text
.claude/skills/session-refine/
├── SKILL.md
└── scripts/
    └── session-refine-context.sh
```

No `references/` at v1 — the agent brief is inlined in `SKILL.md`. If the agent prompt grows beyond ~400 words, extract to `references/synthesis-agent-brief.md`.

---

## Future: celld v2

The v1 design loses all CRUD proposals when the session ends. A rejected proposal in session 12 is invisible in session 20 — the skill re-proposes it, or never gets a second chance. The recurrence counter also works on a flat file (`learnings.md`), which degrades as the file grows.

[celld](https://github.com/denoland/celld) — Ryan Dahl's self-hosted Durable Objects — is the right architecture for fixing this. Each Durable Object is a named, single-threaded cell with its own SQLite database, replicated to an S3-compatible bucket. A `session-refine` cell, addressed by project name, would hold:

- **Proposal queue** — all proposals ever generated, with status (`pending`, `applied`, `rejected`, `superseded`)
- **Recurrence counters** — updated on every run; no flat-file line-counting
- **Apply history** — what was applied in which session, with the session context that motivated it

This would make `session-refine` a true cross-session, queryable harness improvement loop rather than a stateless per-session synthesizer. The cell's SQLite replaces `learnings.md` as the recurrence signal source; `learnings.md` would be demoted to a human-readable projection of the cell's state.

**Prerequisites before v2 is worth building:**

1. celld is stable enough for local dev use (it is early-stage as of 2026-08-06)
2. The project has a clear S3-compatible bucket available (e.g. Tigris, R2, or local MinIO)
3. The session-refine v1 has been used enough to identify which proposals keep recurring — confirming the cross-session persistence problem is real

The gakonst framing is correct: durable execution removes orchestration loops. In this context, "the loop" is the repeated re-discovery of the same friction across sessions. celld would close that loop.
