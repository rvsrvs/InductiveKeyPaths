---
name: plan-lifecycle
description: This skill should be used when the user asks about the current state of a plan, wants to start or resume a plan, or needs automatic routing from plan state to the matching sub-skill.
allowed-tools: [Bash, Skill]
metadata:
  tier: pack
  pack: plan-lifecycle
  invocation: explicit
---

# plan-lifecycle

Classify a plan's state and route to the matching sub-skill. All state detection
is performed by `scripts/detect-plan-state.sh` — no AI involvement in branching logic.
Post-cutover (Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag`, Phase 5)
`detect-plan-state.sh` routes through `.claude/scripts/plan-resolve.sh`: it derives the state from the
`kind:plan` bug's phase status labels when a plan-bug exists, and from the `plans/*.md`
checklist markers otherwise (the reversible file fallback, D9). Both paths emit the same
four states.

## Invocation

```text
/plan-lifecycle:plan-lifecycle <PLAN_NUMBER>
```

Example:

```text
/plan-lifecycle:plan-lifecycle 2.12
```

## Steps

0. Classify the plan state.

   ```bash
   STATE=$(bash "${CLAUDE_SKILL_DIR}/scripts/detect-plan-state.sh" "<PLAN_NUMBER>")
   ```

1. Route based on state.

   | State | Action |
   |---|---|
   | `MISSING` | Hard stop: report "Plan <N> does not exist. Create plans/Plan<N>.md first." |
   | `UNREVIEWED` | Invoke `/plan-lifecycle:plan-review <PLAN_NUMBER>` |
   | `IN_PROGRESS` | Invoke `/plan-lifecycle:plan-implement <PLAN_NUMBER>` (resumes from first incomplete phase) |
   | `COMPLETE` | Report: "Plan <N> is complete." Include the version tag if one is associated (check `git tag --list "0.<N>*"`). |

   For `COMPLETE`, run the tag lookup:

   ```bash
   git tag --list "0.${PLAN_NUMBER}*" | tail -1
   ```

   If a tag is found, report: "Plan <N> is complete (tagged <TAG>)."
   If no tag is found, report: "Plan <N> is complete (no release tag yet)."

## State detection rules

The script applies these rules in order (a "phase" is a `kind:plan` bug's phase status
label when a plan-bug exists, else a `plans/*.md` checklist item):

1. `MISSING` — no plan-bug for the label AND the resolved `plans/*.md` does not exist.
2. `UNREVIEWED` — the plan exists; no phase is complete.
3. `IN_PROGRESS` — at least one phase is complete and at least one is not.
4. `COMPLETE` — every phase is complete.

State detection is deterministic — a git-bug label read (or a grep fallback), not LLM
judgement.
