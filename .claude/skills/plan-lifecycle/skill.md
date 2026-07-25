---
name: plan-lifecycle
description: This skill should be used when the user asks about the current state of a plan, wants to start or resume a plan, or needs automatic routing from plan state to the appropriate sub-skill.
allowed-tools: [Bash, Skill]
---

# plan-lifecycle

Classify a plan's state and route to the appropriate sub-skill. All state detection
is performed by `scripts/detect-plan-state.sh` — no AI involvement in branching logic.

## Invocation

```text
/plan-lifecycle <PLAN_NUMBER>
```

Example:

```text
/plan-lifecycle 2.12
```

## Steps

0. Classify the plan state.

   ```bash
   REPO=$(git rev-parse --show-toplevel)
   STATE=$(bash "$REPO/.claude/skills/plan-lifecycle/scripts/detect-plan-state.sh" "<PLAN_NUMBER>")
   ```

1. Route based on state.

   | State | Action |
   |---|---|
   | `MISSING` | Hard stop: report "Plan <N> does not exist. Create plans/Plan<N>.md first." |
   | `UNREVIEWED` | Invoke `/plan-review <PLAN_NUMBER>` |
   | `IN_PROGRESS` | Invoke `/plan-implement <PLAN_NUMBER>` (resumes from first incomplete phase) |
   | `COMPLETE` | Report: "Plan <N> is complete." Include the version tag if one is associated (check `git tag --list "0.<N>*"`). |

   For `COMPLETE`, run the tag lookup:

   ```bash
   git tag --list "0.${PLAN_NUMBER}*" | tail -1
   ```

   If a tag is found, report: "Plan <N> is complete (tagged <TAG>)."
   If no tag is found, report: "Plan <N> is complete (no release tag yet)."

## State detection rules

The script applies these rules in order:

1. `MISSING` — `plans/Plan<N>.md` does not exist.
2. `UNREVIEWED` — plan file exists; zero checklist items have `[x]`.
3. `IN_PROGRESS` — at least one `[x]` exists and at least one `[ ]` or `[~]` exists.
4. `COMPLETE` — every checklist item is `[x]`; none are `[ ]` or `[~]`.

State detection is deterministic and grep-based — not LLM judgement.
