---
name: plan-implement
description: This skill should be used when a PlanN.md plan has remaining phases to implement end-to-end.
---

# Plan Implement

## Invocation

```text
/plan-implement <PLAN> [--end-phase N] [--pause-before-pr] [--resume wf_ID]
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

## Pre-flight — date-slug hard-gate (`SOURCE=gitbug`)

After parse-args yields `PLAN` (or when `PLAN` is known), for **date-slug** labels only run:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-assert-gitbug.sh" "$PLAN"
```

| Exit | Action |
|---|---|
| **0** | Continue |
| **1** | **HALT** — malformed label / resolve failure; fix environment or label |
| **2** | **HALT** — `SOURCE=file` or empty `PLAN_BUG_ID`; run `plan-import` / re-create gate; do **not** continue on `SOURCE=file` for a new date-slug |
| other | **HALT** |

**Dewey / intentional legacy `SOURCE=file`:** skip this hard gate (reversible fallback).
Do **not** pass `--allow-file`. See Plan `2026-08-02-hard-gate-new-plans-into-git-bug-store` D3.

## Parse args

Inspect the parsed values:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/skills/plan-implement/scripts/parse-args.sh" <args>
```

`<args>` may omit `PLAN` when **exactly one** open `kind:plan` bug exists — the script
defaults to that slug and prints `PLAN_DEFAULT=<slug>` on stderr. Zero open plans →
require an explicit PLAN; multiple open plans → list them and exit 2.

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

This skill dispatches agents only in the `STOPPED` handler below — a Scout subagent reads the plan file and git state to diagnose why a phase-review check blocked. The primary execution path runs via the `Workflow` tool, not `Agent`.

## On Workflow Completion

The workflow returns a status object. Handle each `status` value as follows.

### `DISCOVER_ERROR`

Report that the ledger or plan file could not be read. Ask the user to verify that
`PlanN.md` exists and that the plan identifier passed to `/plan-implement` is correct.
Do not proceed.

### `AGENT_ERROR`

Report which phase's subagent returned null (available in the return value's `phase`
field). Then present **one** User-question UX pause (`coding-standards` →
`references/context/03-UserQuestionUX.md` — Claude Code `AskUserQuestion` when available):

- **Retry (Recommended)** — Re-run `/plan-implement PLAN`; ledger skips committed phases.
- **Abort** — Stop; investigate and restart manually.
- **Other**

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

4. Present **one** User-question UX pause (options + Recommended + Other):

   - **Fix and continue (Recommended)** — Fix, then re-run `/plan-implement PLAN` (ledger skips
     prior phases).
   - **Override (warning-only)** — Only when **all** remaining findings are warnings: mark Phase
     [N] complete in the ledger, then re-run. **Omit this option** if any blocking finding remains.
   - **Abort** — Stop; investigate and restart manually.
   - **Other**

### `COMPLETE`

Proceed to `## Final-phase land prep → PR → STOP` below.

**Expected process noise (land-phase checklist):** a final-phase phase-review may
`FAIL` completeness because the plan checklist marks post-merge work (annotated tag,
INDEX fill, maintainer merge) as `[x]` before those happen. That is **master-safe land
contract**, not a product defect — agent STOPs at merge-ready PR; tag/INDEX run only
after the maintainer merges (`tag-after-merge.sh`). Do not re-open implementation phases
solely for that FAIL class when artifacts for phases 1…N-1 are present and the land
commit / PR exist.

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

The workflow's `COMPLETE` result includes `isFinalPhase` (boolean) and `completedPhases`
(list of phase IDs just committed).

**Claude never merges and never pushes `master`.** Claude's landing responsibility ends at a
merge-ready PR; the maintainer merges, and only then does the bot push the annotated tag ref
(`plan-tag-on-merge.sh`). The `--pause-before-merge` flag is therefore **inert** — there is no
merge step in Claude's path to pause before. If it was passed, note it was ignored and continue.

**If `isFinalPhase` is false** — `--end-phase` was set, or the last completed phase was not
the plan's final "Commit & Tag" phase:

  Report the completed phase IDs. Tell the user to re-run `/plan-implement PLAN` to
  continue with the remaining phases. Stop — do not push or open a PR.

**If `isFinalPhase` is true:**

  Run the master-safe PR preparation on the branch — it computes the **prospective version**
  (max origin tag + the plan's `> **Release:** <kind>` bump, knowable before the merge because
  origin's tags do not change while a PR is open), stamps `Landed:`, appends implementation
  history, and squashes the branch into one reviewable commit (**does not** stage
  `plans/INDEX.md` — INDEX is filled post-merge):

  ```bash
  bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-land-prep.sh" \
      --plan <PLAN> --final-phase <N>
  ```

  Record its emitted `PLAN_LABEL=` and `PROSPECTIVE_VERSION=` — the bot needs both for
  `plan-tag-on-merge.sh` after the maintainer merges. Do **not** fabricate a version anywhere
  else; the prospective version is the single source, and `plan-tag-on-merge.sh` asserts the
  actual equals it at tag time.

  If `PAUSE_BEFORE_PR` is true (the user passed `--pause-before-pr`):
    Report: "All phases committed; land-prep squashed the branch. Run `/git-push` and `/gh-pr-create` when ready."
    Stop.

  Invoke `/git-push`.
  Invoke `/gh-pr-create`.
  Invoke `/gh-pr-review`.
  Fix any Must-fix violations (re-run `plan-land-prep.sh` if needed, re-push, then re-run
  `/gh-pr-review`) until clean.

  Then **STOP** at the merge-ready PR:

  > Review clean → **ready for your merge.** PR: <URL>. Prospective version: <X.Y.Z>.
  > Claude does not merge and does not push `master`. After you squash-merge, tell me "merged"
  > and the bot will run `plan-tag-on-merge.sh` (`gh-pr-merge` Step 4) to push only the
  > annotated tag ref on the merge commit.

  Run `plan-bug-enumerate.sh --kind bug` (the kind-scoped bug view — a plan item never appears
  in it, D6) and include the open bug count in the completion summary so the user can decide
  whether to address any before merging.
