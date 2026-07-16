---
type: knowledge
domain: tech
created: 2026-07-16
updated: 2026-07-16
confidence: medium
source: ingest
article-date: 2026-06-28
url: https://x.com/i/article/2070935503793184768
---

# The Agent Loop: 5 Pieces + 3 Failure Modes

The loop runs on top of the harness (see [[Tooling/Claude-Code-Harness-Files]]). Parent overview:
[[Tooling/Claude-Code-Harness-Loop]]. The minimum viable loop is **Plan → Act → Verify** with fresh
context per iteration and state on disk.

## 1. Goal spec

The external contract defining what "done" looks like. **Lives on disk, not in the agent's head**, and
is re-read every iteration. Name it `PROMPT.md`, `AGENTS.md`, or `AGENT_SPEC.md` — the re-read is what
matters. Without it the agent drifts after ~3 iterations, and "failure looks like progress" (code
written, tests pass, but not the goal you wanted).

- Reference: `ghuntley/how-to-ralph-wiggum` — `PROMPT.md` + an `IMPLEMENTATION_PLAN.md` state file the
  loop updates in place.

## 2. Plan → Act → Verify

Three steps: plan against the goal spec, execute, then a **separate** verification pass checks the
result before the next iteration is allowed to start. Fresh context each iteration is the **Ralph
pattern**; state lives on disk (spec file + running log). Drop the verify step and "confident garbage
compounds" — every wrong output becomes the next iteration's input.

- References: `cobusgreyling/loop-engineering` (patterns + CLI starters); `vercel-labs/ralph-loop-agent`
  (TypeScript reference with `verifyCompletion`); `Chachamaru127/claude-code-harness` (full
  Plan-Work-Review-Release cycle).

## 3. Sub-agent fan-out

When one goal branches into many independent sub-jobs (analyze 10 articles, fix 5 files, search 8
sources), spawn parallel subagents and have the orchestrator synthesize. "One bloated context cannot do
this; ten small ones can." The article cites Anthropic's multi-agent-research eval at **+90.2%** over a
single-agent baseline. Skipping fan-out drowns the orchestrator and triggers context rot.

- References: `anthropics/claude-agent-sdk-python` (official SDK); `ruvnet/ruflo` (heavy fan-out kit).

## 4. Scheduler and persistence

What triggers the loop when you are not in the chair: `cron`, `launchctl`, `systemd`, a queue runner.
The scheduler is **deliberately dumber than the agent** — if it tries to think (branch on state, decide
to skip), it fails silently for days. Persistence is the other half: every iteration must serialize
what it did, tried, and plans next, or the scheduler wakes an agent that forgot the goal.

- Reference: `Kanevry/session-orchestrator` (promoting ad-hoc sessions into scheduled runs).

## 5. Failure modes (the three that kill first attempts)

| # | Name | Cause | Symptom |
|---|---|---|---|
| a | **Confident garbage** | verify step missing/weak | wrong outputs pass and compound across iterations |
| b | **Context rot** | single long context degrading past a threshold | accuracy collapses ~200K tokens of accumulated history |
| c | **Ralph Wiggum loops** | disk state didn't capture progress | same iteration repeats; agent re-plans a finished step |

The article cites *Less Context, Better Agents* (arXiv 2606.10209): full-history **71%** task
completion vs prune-and-summarize **91.6%** on a fraction of the tokens.
`moonrunnerkc/swarm-orchestrator` catalogs 11 shortcuts agents take to fake "done" (relaxed tests,
swallowed errors, fake renames, stub returns, comment-deletion-as-fix) — worth memorizing to recognize
in your own logs.

## What to do first (article's prescription)

Inspect your `.claude/` folder and add the next missing file in this order: **CLAUDE.md → verifier
subagent → one skill (a task you've copy-pasted 3× this week) → a Plan-Act-Verify loop** on one
repeating job. Repo catalogue: [[Reference/Claude-Code-Tooling-Repos]].
