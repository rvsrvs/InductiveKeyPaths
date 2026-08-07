---
name: plan-implement
description: This skill should be used when a PlanN.md plan has remaining phases to implement end-to-end.
---

# Plan Implement

## Invocation

```text
/plan-implement <PLAN> [--end-phase N] [--pause-before-pr] [--resume wf_ID]
```

Example:

```text
/plan-implement 2.5 --resume wf_abc123        # resume from workflow journal
```

## Pre-flight — verify the worktree branch

Before parsing args or launching the workflow, run the branch-discipline gate. `--rebase`
also rebases the worktree branch onto the latest `origin/master`:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase
```

If it exits non-zero, **HALT immediately and await instructions** — do not parse args,
dispatch the workflow, or touch any file. A non-zero exit means the tree is detached/on the
wrong branch, or the rebase onto master failed (dirty tree, fetch failure, or conflicts — the
rebase is aborted and the tree restored). Do not attempt to resolve it yourself. This ensures
the plan's phases run on the branch that owns them, current with master. (In the primary clone
the gate reports N/A and passes.)

## Parse args

Inspect the parsed values:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/skills/plan-implement/scripts/parse-args.sh" <args>
```

Outputs (one shell-quoted variable per line): `PLAN`, `PLAN_FILE`,
`END_PHASE`, `PAUSE_BEFORE_PR`, `PAUSE_BEFORE_MERGE`, `RESUME_RUN_ID`.
`PAUSE_BEFORE_MERGE` is retained for backward-compatible arg parsing but is now
**inert** — Claude never merges, so its final-phase path always STOPs at a
merge-ready PR (there is no merge step to pause before). No `VERSION` is emitted:
the concrete release version is computed at land from the plan's `> **Release:**
<kind>` header (Plan 3.2 land-time versioning), not from the plan label.

## Bug triage

Before launching the workflow, run the kind-scoped, ref-based bug enumeration (a
bug view, never a plan view — the delineation contract, D6; `git bug ls`'s bleve
index is stale/incomplete on git-bug 0.10.1, so it is never used for a listing):

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug
```

Report any open bugs to the user as context. Open bugs do not block plan-implement — they are informational orientation for what is known-but-deferred as this plan begins.

## Invoke the Workflow

Load the variables:

```bash
REPO=$(git rev-parse --show-toplevel)
eval "$(bash "$REPO/.claude/skills/plan-implement/scripts/parse-args.sh" <args>)"
```

**Dual-dispatch (Claude vs Grok)** — contract: `.grok/workflows/README.md`.

```bash
HARNESS=$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/detect-agent-harness.sh" --print) \
  || { echo "Set AGENT_HARNESS=claude|grok"; exit 2; }
```

| Host | Require | Invoke |
|---|---|---|
| `claude` | `.claude/workflows/plan-implement.js` | Claude `Workflow` tool with `name: 'plan-implement'` and args below |
| `grok` | `.grok/workflows/plan-implement.rhai` | Grok `workflow` tool with `name: 'plan-implement'` and args below |

Args (both hosts):

```text
If RESUME_RUN_ID is non-empty (Claude journal / host resume if supported):
  {plan: PLAN, endPhase: END_PHASE, pauseBeforePR: PAUSE_BEFORE_PR,
   pauseBeforeMerge: PAUSE_BEFORE_MERGE, resumeFromRunId: RESUME_RUN_ID}
Otherwise:
  {plan: PLAN, endPhase: END_PHASE, pauseBeforePR: PAUSE_BEFORE_PR,
   pauseBeforeMerge: PAUSE_BEFORE_MERGE}
```

Missing file for host → fail-closed. Print the workflow run ID after launch for `--resume`
when the host supports journal resume.

## Dispatch

This skill dispatches agents only in the `STOPPED` handler (`references/completion-handlers.md`) — a Scout subagent reads the plan file and git state to diagnose why a phase-review check blocked. The primary execution path runs via the `Workflow` tool, not `Agent`.

## On Workflow Completion

The workflow returns a status object. Handle each `status` value per
`references/completion-handlers.md` — `DISCOVER_ERROR`, `AGENT_ERROR`, `STOPPED`
(including the Scout subagent prompt), and `COMPLETE` handlers are defined there.

## Checkpoint/resume discipline

Plan-implement is a checkpoint/resume process (`coding-standards` →
`references/workflow/01-WorkflowRouteDiscipline.md`). Route-relevant progress is persisted in durable
state so a resumed run reconstructs without re-running agents:

- **Per-phase review gate = HITL interrupt.** Each phase's post-flight review is a
  human-in-the-loop checkpoint: the `STOPPED` handler pauses the run for a verdict rather than
  routing past a blocked phase. Resume continues from the interrupt, not the plan start.
- **Commit + `phase-ledger` = the durable audit/resume trace.** A committed phase plus its
  ledger line is the checkpoint. Both cross-session resume (ledger auto-skip) and same-session
  resume (workflow journal) read this trace; neither re-implements a committed phase. See the
  `phase-ledger` skill for the trace format.

## Resume

**Cross-session:** Re-run `/plan-implement PLAN`. The ledger auto-skips every phase
already committed — the run picks up at the first incomplete phase.

**Same-session:** Re-run `/plan-implement PLAN --resume wf_ID`, where `wf_ID` is the
run ID printed at launch. The workflow journal replays completed agent calls instantly,
then runs only the remaining work live.

## Final-phase land prep → PR → STOP

See "Final-phase routing" in `references/completion-handlers.md`. The land-prep script
invocation, stop-message template, and bug-enumerate note are in `references/land-prep.md`.

---

`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.

## Post-completion audit (optional)

After this skill's workflow completes, run:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/scripts/session-subagent-audit.sh" \
  --since-minutes 90 --sidechains
```

to audit spawned subagent contexts and surface scriptability candidates.
