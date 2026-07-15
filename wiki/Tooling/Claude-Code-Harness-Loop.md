---
type: knowledge
domain: tech
created: 2026-07-16
updated: 2026-07-16
confidence: high
source: ingest
article-date: 2026-06-28
url: https://x.com/ArchiveExplorer/status/2071192832455430283
article-url: https://x.com/i/article/2070935503793184768
---

# Claude Code: Harness and Loop Engineering

**Author:** [[People/ArchiveExplorer]]
**Published:** 2026-06-28 (X Article)
**Source:** [X Article](https://x.com/i/article/2070935503793184768) · [tweet](https://x.com/ArchiveExplorer/status/2071192832455430283)

Central claim: **most agent-loop failures are harness failures, not prompt failures.** The `.claude/`
folder (the *harness*) is a fixed floor of ~7 files; the *loop* (goal → act → verify → memory →
decide) runs on top of it. Naming which layer a bug lives in fixes the diagnosis — you stop rewriting
prompts when the real bug is a missing permission.

> "The harness is the kitchen. The loop is the recipe. Both fail without the other."

## Two Layers

| Layer | What it is | Changes between runs? | Failure signatures |
|---|---|---|---|
| **Harness** | The `.claude/` folder — 7 config files | No (fixed floor) | Token blowups, prompt fatigue, dropped permissions |
| **Loop** | goal-spec, action, verify, memory write, keep-going decision | Yes (per iteration) | Never converges, verify passes garbage, scheduled runs drift |

The two detail pages:
- [[Tooling/Claude-Code-Harness-Files]] — the 7 harness files, file by file
- [[Tooling/Agent-Loop-Pattern]] — the 5 loop pieces and the 3 failure modes that kill first attempts

## The Ordering Argument: Harness First

The harness sets what each iteration is *allowed* to do:
- **Permissions** decide whether the loop can write to disk.
- **Subagents** decide whether verification runs in a clean context.
- **Skills** decide whether the loop can specialize.
- **Hooks** decide whether the loop even fires on the intended trigger.

Without those decisions locked in, the loop *guesses* — and when it guesses it fabricates (invented
files, invented commands, tests that pass nothing). So the order is **harness first, loop second,
always.** The author notes they expected building the loop first would reveal which harness files
were needed; it was the other way around.

## One Full Iteration (wiring)

A single iteration walks all 12 pieces in order:

1. `cron` fires `run.sh`, which calls `claude -p`
2. Claude Code reads `CLAUDE.md` + `settings.json` (harness 1, 2)
3. `PostToolUse` hook applies on every edit (harness 3)
4. Reads `PROMPT.md` + `IMPLEMENTATION_PLAN.md` (loop step 1: goal spec)
5. Plans and acts (loop step 2)
6. Dispatches verifier subagent in a **fresh context** (harness 4 + loop verify)
7. Writes result back to `IMPLEMENTATION_PLAN.md` (loop step 3: memory)
8. Updates `MEMORY.md` if a preference was learned (harness 7)
9. Exits; cron waits for next tick (loop step 4)

The wiring is one-directional: **harness defines the rules, loop runs inside them, the state file
connects iteration N to N+1.** If any harness file is missing, a specific loop step degrades —
e.g. no verifier subagent ⇒ verify happens in the main context and always passes.

## Relation to This Project

Meta-relevant: this InductiveKeyPath repo is itself a Claude Code harness (see project
`CLAUDE.md`, `.claude/skills/`, `.claude/settings.local.json`, `.mcp.json`, and the `/wiki` skill
that produced this very page). The article is a useful external checklist against that setup.

## Caveats on Sourcing

The article cites many repos with star counts and a paper "Less Context, Better Agents (arXiv
2606.10209)". Several figures look implausibly high and the arXiv id is future-dated relative to
normal numbering — treat the specific numbers as **unverified claims from the source**, catalogued in
[[Reference/Claude-Code-Tooling-Repos]]. The structural advice (layer separation, harness-first,
fresh-context verify, prune memory) is the durable takeaway.

**Update 2026-07-16:** the "Less Context, Better Agents" paper (arXiv 2606.10209) has since been
ingested as a primary source — [[Tooling/Less-Context-Better-Agents]]. Its headline figures check
out (91.6% prune+summarize vs 71.0% full-context), and it gives the concrete mechanism behind the
"prune memory" advice above. The repo star counts remain unverified; the paper no longer does.
