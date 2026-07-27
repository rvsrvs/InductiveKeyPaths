---
name: plan-implement
description: This skill should be used when a PlanN.md plan has remaining phases to implement end-to-end.
---

# Plan Implement

## Invocation

```text
/plan-implement <PLAN> [--end-phase N] [--pause-before-pr] [--pause-before-merge] [--resume wf_ID]
```

Examples:

```text
/plan-implement 2.5                           # all remaining phases
/plan-implement 2.5 --end-phase 3             # stop after Phase 3 committed
/plan-implement 2.5 --pause-before-pr         # stop before push/PR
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

Outputs (one shell-quoted variable per line): `PLAN`, `PLAN_FILE`, `VERSION`,
`END_PHASE`, `PAUSE_BEFORE_PR`, `PAUSE_BEFORE_MERGE`, `RESUME_RUN_ID`.

## Bug triage

Before launching the workflow, run:

```bash
git bug ls
```

Report any open bugs to the user as context. Open bugs do not block plan-implement — they are informational orientation for what is known-but-deferred as this plan begins.

## Invoke the Workflow

Load the variables:

```bash
REPO=$(git rev-parse --show-toplevel)
eval "$(bash "$REPO/.claude/skills/plan-implement/scripts/parse-args.sh" <args>)"
```

Invoke using the `Workflow` tool (a built-in Claude Code primitive that runs `.claude/workflows/*.js` scripts). See Claude Code's built-in `Workflow` and `AskUserQuestion` tool schemas for parameter details. Both are available as native tools in any Claude Code session.

```text
If RESUME_RUN_ID is non-empty:
  Workflow({name: 'plan-implement', args: {plan: PLAN, endPhase: END_PHASE,
           pauseBeforePR: PAUSE_BEFORE_PR, pauseBeforeMerge: PAUSE_BEFORE_MERGE},
           resumeFromRunId: RESUME_RUN_ID})
Otherwise:
  Workflow({name: 'plan-implement', args: {plan: PLAN, endPhase: END_PHASE,
           pauseBeforePR: PAUSE_BEFORE_PR, pauseBeforeMerge: PAUSE_BEFORE_MERGE}})
```

Print the workflow run ID prominently after launch so the user can use --resume
if the session remains active after an interruption.

## Dispatch

This skill dispatches agents only in the `STOPPED` handler below — a Scout subagent reads the plan file and git state to diagnose why a phase-review check blocked. The primary execution path runs via the `Workflow` tool, not `Agent`.

## On Workflow Completion

The workflow returns a status object. Handle each `status` value as follows.

### `DISCOVER_ERROR`

Report that the ledger or plan file could not be read. Ask the user to verify that
`PlanN.md` exists and that the plan identifier passed to `/plan-implement` is correct.
Do not proceed.

### `AGENT_ERROR`

Report which phase's subagent returned null (available in the return value's `phase`
field). Then call `AskUserQuestion` (a built-in Claude Code primitive that prompts the
user to choose from labelled options) with:

- **Retry** — "Re-run `/plan-implement PLAN`; the ledger will skip phases already committed."
- **Abort** — "Stop here. Investigate the failure and restart manually."

### `STOPPED`

A phase-review check blocked the phase. Proceed as follows:

1. Print the `phase` ID and every entry in `findings`, grouped by severity (`blocking` first, then `warning`).

2. Dispatch a Scout subagent via the `Agent` tool with this prompt.
   Before dispatching, substitute the actual phase number (from the `phase` field of
   the status object) for every occurrence of `[N]`, and the plan file name for `PlanN.md`.

   > "Read:
   > 1. `git log --oneline -5`
   > 2. `git diff HEAD --stat` (any uncommitted changes)
   > 3. `PlanN.md` — Phase [N]'s Steps and Checklist
   >
   > Return:
   > (a) whether Phase [N]'s Checklist is fully marked `[x]`
   > (b) files changed (from git log) vs. the Steps scope — any unexpected files?
   > (c) one-sentence summary of what most likely went wrong
   >
   > Do NOT edit any files."

3. Present the scout summary alongside the review findings.

4. Call `AskUserQuestion` with these options:

   - **Fix and continue** — "Fix the issue, then re-run `/plan-implement PLAN` to resume
     from this phase (ledger will skip prior phases)."
   - **Override (warning-only findings)** — "The finding is a false positive. Mark Phase [N]
     complete in the ledger manually, then re-run."
     *(Offer this option only when ALL blocking findings have been cleared — i.e. every
     remaining finding is a warning.)*
   - **Abort** — "Stop here. Investigate and restart manually."

### `COMPLETE`

Proceed to `## Final-phase push/PR/merge` below.

## Checkpoint/resume discipline

Plan-implement is a checkpoint/resume process (`coding-standards` →
`references/17-WorkflowRouteDiscipline.md`). Route-relevant progress is persisted in durable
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

## Final-phase push/PR/merge

The workflow's `COMPLETE` result includes `isFinalPhase` (boolean) and `completedPhases`
(list of phase IDs just committed).

**If `isFinalPhase` is false** — `--end-phase` was set, or the last completed phase was not
the plan's final "Commit & Tag" phase:

  Report the completed phase IDs. Tell the user to re-run `/plan-implement PLAN` to
  continue with the remaining phases. Stop — do not push or open a PR.

**If `isFinalPhase` is true:**

  **Mark the plan complete in `plans/INDEX.md` first — before the PR — so it lands in the
  same squash merge and never becomes a separate post-merge commit.** The tag link is
  deterministic (the tag name is `VERSION`; the tag itself is created on the master commit by
  `gh-pr-merge` after the merge, but its URL resolves once pushed):

  ```bash
  REPO=$(git rev-parse --show-toplevel)
  SLUG=$(git -C "$REPO" remote get-url origin | sed -E 's#.*github\.com[:/]([^/]+/[^/.]+)(\.git)?$#\1#')
  bash "$REPO/.claude/skills/plan-archive/scripts/plan-index.sh" \
      complete "$PLAN" "https://github.com/$SLUG/releases/tag/$VERSION"
  ```

  Then commit the INDEX update on the worktree branch (Markdown-only — no build/test gates):

  ```bash
  git add plans/INDEX.md
  git commit -m "plans/INDEX.md: mark Plan $PLAN complete"
  ```

  If `PAUSE_BEFORE_PR` is true (the user passed `--pause-before-pr`):
    Report: "All phases committed and INDEX marked complete. Run `/git-push` and `/gh-pr-create` when ready."
    Stop.

  Invoke `/git-push`.
  Invoke `/gh-pr-create`.

  If `PAUSE_BEFORE_MERGE` is true (the user passed `--pause-before-merge`):
    Report: "PR created: <URL>. Run `/gh-pr-review` and `/gh-pr-merge` when ready."
    Stop.

  Invoke `/gh-pr-review`.
  Fix any Must-fix violations (re-push, then re-run `/gh-pr-review`) until clean.
  Invoke `/gh-pr-merge`.
  (`gh-pr-merge` creates the annotated version tag on the master merge commit. It does **not**
  touch `plans/INDEX.md` — the INDEX row was already marked complete above and rode in with the
  squash, so there is no trailing archive commit.)

  After merging, run `git bug ls` and include the open bug count in the completion summary so the user can decide whether to address any before starting the next plan.
