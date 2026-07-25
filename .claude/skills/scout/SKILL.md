---
name: scout
description: This skill should be used when designing a skill whose orchestrator reads ≥ 3 large reference documents before dispatching subagents, or when asked to implement or explain the Scout pattern.
---

# Scout

The Scout pattern keeps orchestrator context small by front-loading document reads into a single distilling subagent. The scout reads everything; the orchestrator receives only a compact brief and never accumulates the raw documents.

## When the Scout pattern applies

All three conditions must be true:

1. The orchestrator would read ≥ 3 large reference documents before dispatch
2. The content of those documents drives what to implement or check — not merely which file paths to pass to agents
3. A compact structured brief (goal, steps, constraints, commands) gives the orchestrator everything it needs downstream

**If only one or two documents are involved**, the overhead of a scout exceeds the benefit — read them directly.

**When N independent things need analysis**, use `parallel-agents` instead. The Scout is for information *distillation*, not parallel *distribution*.

**If the brief would be as long as the source**, the pattern doesn't help — the documents cannot be meaningfully distilled.

---

## The pattern

A scout is a single subagent dispatched before the main work begins. It reads a defined set of files and returns a compact structured brief. The orchestrator uses the brief exclusively — it does not read the source documents itself.

```text
Orchestrator
  │
  ├─ dispatch Scout ──► reads [file1, file2, file3, ...]
  │                     returns compact brief
  │
  ├─ uses brief for all downstream steps
  │
  └─ dispatches implementation / review agents
       (with brief-derived context, not raw documents)
```

---

## Scout agent prompt template

```markdown
> You are a [Domain] Scout. Read the listed documents and return a compact brief.
> Do not edit any files.
>
> Read:
> 1. [file path 1] — [what to extract from it]
> 2. [file path 2] — [what to extract from it]
> ...
>
> Return ONLY this structured brief — no preamble, no explanation:
>
> [FIELD_1]: <one sentence or verbatim excerpt>
> [FIELD_2]: <bullet list>
> ...
```

---

## Brief field design

| Content type | How to represent in the brief |
|---|---|
| Procedural steps to implement from | Verbatim copy — do not paraphrase |
| Constraint lists (rules, prohibitions) | Bullet summary |
| Single values (commands, paths, versions) | Inline value |
| Prerequisite status | yes / no + list of unchecked items |
| Narrative prose the orchestrator won't act on | Omit — don't include it |

If the orchestrator won't act on a field, don't put it in the brief.

---

## Invariants

1. The scout reads; it does not implement, edit, or propose changes.
2. The scout returns only the brief — no preamble, no summary of what it read.
3. The orchestrator uses the brief exclusively and does not re-read source documents.
4. If the brief is incomplete or malformed, re-dispatch the scout with the same prompt. Do not fall back to reading source documents directly.

---

## Adding a Scout to an existing skill

1. Identify every document the orchestrator currently reads inline before dispatch.
2. Check all three conditions above.
3. Define brief fields that cover everything downstream steps need — no more.
4. Replace the inline reads with a scout dispatch.
5. Update each downstream step to reference the brief field, not the source document.
6. Add: "If the brief is missing or malformed, re-dispatch the scout — do not read source documents directly."

---

## Existing implementations

| Scout | Skill | Reads | Brief highlights |
|---|---|---|---|
| Phase Scout | `phase-implement` | CLAUDE.md, reference docs, plan, CHANGELOG | STEPS (verbatim), CHECKLIST, PREREQUISITES, BUILD_COMMAND |
| Project Scout | `plan-create` | PROJECT.md, all reference docs, last plan, CHANGELOG | NAMING_CONVENTIONS, HARD_CONSTRAINTS, CURRENT_API_SURFACE |

Both scouts are embedded in their orchestrating skill. The brief format is defined by the orchestrating skill based on what its downstream steps need — there is no universal brief schema.

---

## What this is not

- **Not a runtime executor** — the scout agent prompt lives inside the orchestrating skill. This skill documents the pattern; it does not dispatch scouts on your behalf.
- **Not a replacement for `parallel-agents`** — parallel agents distribute analysis; a scout distills information. A skill can use both: a scout to gather context, then parallel agents to analyze it.
- **Not needed for single-file reads** — if the orchestrator reads one document, read it directly.
