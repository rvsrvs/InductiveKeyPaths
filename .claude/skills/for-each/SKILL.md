---
name: for-each
description: Iterate sequentially over a list of items — files, targets, phases — dispatching one subagent per item, waiting for each to return before starting the next. The orchestrating agent accumulates findings and maintains a durable checkpoint so interrupted loops resume from the last completed item. Complements parallel-agents (use that when items are independent and can all start at once).
---

# For-Each

## The mechanic

The orchestrating agent drives the loop. Each item gets its own subagent with a fresh context:

1. Dispatch one `Agent` tool call for item N
2. Wait for the subagent to return its findings
3. Record findings in the checkpoint
4. Dispatch the subagent for item N+1

The orchestrator accumulates results; each subagent handles exactly one item and returns structured output. Neither the orchestrator nor any subagent needs to hold the full item list in active context.

That's the entire mechanic. This skill is about when to apply it and how to structure the prompts.

## When to use

**Per-file review** — applying the same check to each file in a target:
- Checking every `.swift` file in a target against `coding-standards`, one file per subagent

**Per-item processing where order matters** — when a later item's handling may depend on what an earlier subagent revealed:
- Reviewing migration steps in sequence where step N affects what to look for in step N+1

**Fail-fast iteration** — when a finding from one subagent should prompt a decision before dispatching the next:
- Stop and report after the first violation, leaving the checkpoint in place for resumption

**Lists too long for a single context** — when fanning out all items in parallel would hit concurrency limits or make aggregation unwieldy

## When NOT to use

**Items are fully independent and can all start at once** — use `parallel-agents` instead. Parallel is faster; sequential dispatch is only necessary when you need each result before starting the next.

**Single item** — dispatch a subagent directly. No loop needed.

**Trivially short list (≤3 items)** — consider whether `parallel-agents` is simpler.

## Decision guide

```
Do you have N > 1 items to process with the same operation?
  No  → Dispatch a single subagent directly
  Yes → Must item N+1 wait for item N's result?
          No  → parallel-agents (all items at once, faster)
          Yes → for-each (this skill — sequential subagents)
```

---

## Checkpointing

Loops longer than ~5 items must use a checkpoint file. If the orchestrating agent's context is compacted mid-loop, the next run reads the checkpoint and resumes from the first incomplete item — no work is repeated.

### Checkpoint file location

`.claude/checkpoints/<loop-name>.md`

Name the file after the loop's purpose, e.g.:
- `.claude/checkpoints/package-review-InductiveKeyPath.md`
- `.claude/checkpoints/migration-sweep-Plan3.md`

The `checkpoints/` directory is created automatically on first write; do not create it in advance.

### Checkpoint file format

```markdown
# For-Each Checkpoint: <loop-name>

Started: <YYYY-MM-DD>
Items: <total count>

## Completed
- [x] item1 — <one-line finding summary or "none">
- [x] item2 — <one-line finding summary or "none">

## Remaining
- [ ] item3
- [ ] item4
```

### On start — check for an existing checkpoint

Before dispatching the first subagent, check whether `.claude/checkpoints/<loop-name>.md` exists:

- **No checkpoint:** proceed with the full item list.
- **Checkpoint found:** read it. Skip all `[x]` items. Resume from the first `[ ]` item. Announce: "Resuming from checkpoint — N items already complete, starting at `<next-item>`."

### After each subagent returns — update the checkpoint

After the subagent for item N returns, before dispatching the subagent for item N+1:
- Mark item N as `[x]` in the checkpoint with a one-line finding summary.

Writing the checkpoint **before** the next dispatch means an interruption at any point leaves the loop resumable.

### On completion — delete the checkpoint

After the final aggregated report is produced, delete the checkpoint:

```bash
rm .claude/checkpoints/<loop-name>.md
rmdir .claude/checkpoints 2>/dev/null || true
```

Do **not** delete the checkpoint on a fail-fast stop — leave it so the loop can resume after the violation is fixed.

---

## Loop structure

```
Checkpoint: .claude/checkpoints/<loop-name>.md  (new | resuming from item N)
Items: [item1, item2, item3, ...]  (N total)
Findings so far: []

— Dispatching subagent 1 of N: item1 —
[Agent tool call — prompt below]
← subagent returns: [result1]
[checkpoint updated: item1 ✓]

— Dispatching subagent 2 of N: item2 —
[Agent tool call]
← subagent returns: [result2]
[checkpoint updated: item2 ✓]

...

— Complete —
[aggregate all findings and report]
[checkpoint deleted]
```

Always announce the total count before the first dispatch so progress is visible.

---

## Subagent prompt structure

Each subagent prompt must be self-contained — it has no memory of the current conversation. Include:

1. **What to read** — exact file path or Xcode workspace-relative path
2. **What to check** — specific criteria or skill to apply
3. **What to return** — exact format (violation list, "none", etc.)
4. **What NOT to do** — no file edits unless explicitly required

### Template — per-file review subagent

```
Read <file.swift> using XcodeRead.

Check it against the project's coding-standards rules at [low | full] effort:
- Low: top violations from the quick-reference table + migration constraints
  (no deinit, no weak self in stored closures, no inheritance)
- Full: all rules including ownership defaults, ~Copyable defaults, async defaults,
  and test rules

Return a list of violations in this format:
  FILE: <path>:<line>
  RULE: <rule name>
  CODE: <offending line>
  FIX:  <suggested fix>

If no violations: return "none".

Do NOT edit any files.
```

---

## Fail-fast variant

Decide at the start whether to continue after a violation or stop:

```
— Dispatching subagent 1 of N: file1.swift —
← subagent returns: violation found
[checkpoint updated: file1.swift ✓]

STOP — violation found. Report:
  FILE: file1.swift:42  ...
Remaining items not dispatched: [file2.swift, file3.swift, ...]
Checkpoint left in place for resumption after fix.
```

---

## After the loop

1. Aggregate all subagent findings into a single report.
2. Report items processed, items with violations, items clean.
3. List any skipped items (fail-fast stop) explicitly.
4. Delete the checkpoint (unless stopped by fail-fast).

---

## What this is not

This skill does not replace `parallel-agents` (concurrent dispatch), `code-review` (structured review criteria), or `coding-standards` (rule content). It is a sequential dispatch pattern — use it to apply those tools to a list of items one subagent at a time.
