# Completion Handler Reference

Handler details for `plan-implement`'s `## On Workflow Completion` and
`## Final-phase land prep → PR → STOP` sections.

## `DISCOVER_ERROR`

Report that the ledger or plan file could not be read. Ask the user to verify that
`PlanN.md` exists and that the plan identifier passed to `/plan-implement` is correct.
Do not proceed.

## `AGENT_ERROR`

Report which phase's subagent returned null (available in the return value's `phase`
field). Then call `AskUserQuestion` (a built-in Claude Code primitive that prompts the user to choose from labelled options) with:

- **Retry** — "Re-run `/plan-implement PLAN`; the ledger will skip phases already committed."
- **Abort** — "Stop here. Investigate the failure and restart manually."

## `STOPPED`

A phase-review check blocked the phase:

1. Print the `phase` ID and every entry in `findings`, grouped by severity (`blocking`
   first, then `warning`). Print the `handoff` field verbatim under the header
   **"Agent final message:"** — this is the implement agent's last reported state and is
   typically the most diagnostic text explaining why the commit was not reached (e.g.
   context exhaustion mid-phase, a build failure that consumed the agent's budget, or an
   incomplete Step 13).

2. Dispatch a Scout subagent via the `Agent` tool. Before dispatching, substitute the
   actual phase number (from the `phase` field of the status object) for every occurrence
   of `[N]`, and the plan file name for `PlanN.md`:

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

4. Invoke `/learning-capture` with a one-sentence description of what went wrong
   (e.g. "phase-implement completed but no commit landed — stash recovery needed
   when impl agent returns before Step 13"). This records the stop-cause as a
   lesson before the user decides how to proceed, so the lesson is captured even
   if the user chooses Abort. Tag: `process`.

5. Call `AskUserQuestion` with these options:

   - **Fix and continue** — "Fix the issue, then re-run `/plan-implement PLAN` to resume
     from this phase (ledger will skip prior phases)."
   - **Override (warning-only findings)** — "The finding is a false positive. Mark Phase [N]
     complete in the ledger manually, then re-run."
     *(Offer this option only when ALL blocking findings have been cleared — i.e. every
     remaining finding is a warning.)*
   - **Abort** — "Stop here. Investigate and restart manually."

## `COMPLETE`

Proceed to [Final-phase routing](#final-phase-routing) below.

## Final-phase routing

The workflow's `COMPLETE` result includes `isFinalPhase` (boolean) and `completedPhases`
(list of phase IDs just committed).

**Claude never merges and never pushes `master`.** The `--pause-before-merge` flag is
**inert** — if passed, note it and continue.

**If `isFinalPhase` is false** — `--end-phase` was set, or the last completed phase was not
the plan's final "Commit & Tag" phase:

  Report the completed phase IDs. Tell the user to re-run `/plan-implement PLAN` to
  continue with the remaining phases. Stop — do not push or open a PR.

**If `isFinalPhase` is true:**

  Run the master-safe PR preparation (see `land-prep.md` for what it does and
  the stop-message template):

  ```bash
  bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-land-prep.sh" \
      --plan <PLAN> --final-phase <N>
  ```

  Record the emitted `PLAN_LABEL=` and `PROSPECTIVE_VERSION=` — the bot needs both for
  `plan-tag-on-merge.sh`. Do **not** fabricate a version elsewhere.

  If `PAUSE_BEFORE_PR` is true (the user passed `--pause-before-pr`):
    Report: "All phases committed; land-prep squashed the branch. Run `/git-push` and `/gh-pr-create` when ready."
    Stop.

  Invoke `/git-push`.
  Invoke `/gh-pr-create`.
  Invoke `/gh-pr-review`.
  Fix any Must-fix violations (re-run `plan-land-prep.sh` if needed, re-push, then re-run
  `/gh-pr-review`) until clean.

  Then **STOP** at the merge-ready PR — use the message template in `land-prep.md`.

  Run `plan-bug-enumerate.sh --kind bug` and include the open bug count in the completion
  summary (see `land-prep.md` for the bug-enumerate note).
