---
name: parallel-agents
description: This skill should be used when 2 or more research, review, or exploration tasks can run independently — questions whose answers do not depend on each other.
metadata:
  tier: core
  pack: core
  invocation: discovered
---

# Parallel Agents

## The mechanic

Multiple `Agent` tool calls in **one response** run concurrently.
One `Agent` call per response runs sequentially.

That's the entire mechanic. This skill is about when to apply it and how to write the prompts.

## When to use

**Research / exploration** — answering independent questions about the codebase or theory:

- "What does reference document A say about topic X?" alongside "What does reference document B say about X?"
- "What does PlanN.md say about a given interface?" alongside "How does the existing implementation handle it?"

**Review / audit** — checking multiple files against the same criteria:

- Running the project's fast-diagnostics tool on three recently modified source files simultaneously
- Checking five files for `swift:code-review` violations simultaneously

**Design alternatives** — exploring two competing approaches before committing:

- Prototype A in one agent, Prototype B in another; synthesize after both return

## When to use parallel-agents vs. alternatives

- If there is only 1 item to process, dispatch it directly without this skill.
- If item N+1's work depends on item N's results, use `core:for-each` instead.
- If a build error in one file might be causing errors in another, investigate with a single agent — parallel agents will chase symptoms rather than root causes.
- If two agents would edit the same file, run them sequentially — their changes will conflict.
- If the task is simple enough to fit in one response, answer directly.
- If all items feed into a single final synthesis, parallel-agents still applies — synthesize after all agents return.

## Decision guide

```text
Is this 2+ independent questions / files / topics?
  No  → Single agent or direct tool call
  Yes → Would fixing one likely fix the others?
          Yes → Single agent (related root cause)
          No  → Would agents edit the same files?
                  Yes → Sequential agents
                  No  → Dispatch in parallel
```

## Dispatch

Each agent prompt must be self-contained — it has no memory of the current conversation. Include:

1. **What to read** — exact file paths or Xcode workspace-relative paths
2. **What to look for** — specific question, symbol, or criterion
3. **What to return** — exact format (e.g. "return a bullet list of violations", "return the relevant excerpt and your interpretation")
4. **What NOT to do** — editing scope constraints, if relevant

### Template

```text
Read [FILE or SYMBOL] using XcodeRead / XcodeGrep.

Question: [specific, answerable question]

Return: [format — excerpt + interpretation | bullet list | yes/no + evidence]

Do NOT edit any files.
```

### Example — parallel theory check

```text
Agent 1:
Read <project reference document A> (path: <path from CLAUDE.md overview table>).
Find every statement about <topic X>.
Return: quoted excerpts with line references.
Do NOT edit any files.

Agent 2:
Read <project reference document B> (path: <path from CLAUDE.md overview table>).
Find every statement about <topic X>.
Return: quoted excerpts with line references.
Do NOT edit any files.
```

Dispatch both in one response. When they return, compare the excerpts yourself.

### Example — parallel diagnostics

```text
Agent 1:
Run the project's fast-diagnostics tool on <source file A>.
Return: all diagnostics, or "no issues".
Do NOT edit any files.

Agent 2:
Run the project's fast-diagnostics tool on <source file B>.
Return: all diagnostics, or "no issues".
Do NOT edit any files.
```

## After agents return

1. Read each summary — understand what changed or was found.
2. Check for conflicts — did agents touch the same symbol?
3. Synthesize yourself — do not dispatch a third agent to "combine the results" unless the synthesis is itself large and independent.
4. If an agent found violations or errors, fix them sequentially before moving on.

## What this is not

This skill does not replace the `plan-lifecycle:phase-ledger` skill (progress tracking), the `swift:code-review` skill (structured review), or the project's build command (authoritative build). It is a dispatch pattern — use it to run those tools on independent targets simultaneously.

When the orchestrator needs to *distill* multiple large reference documents into a compact brief before dispatch — rather than distribute independent analysis — use the `core:scout` pattern instead. Scout is for information gathering; parallel-agents is for work distribution.

## Post-completion audit (optional)

After this skill completes, run:

```bash
harness exec session-subagent-audit.sh \
  --since-minutes 90 --sidechains
```

to audit spawned subagent contexts and surface scriptability candidates.
