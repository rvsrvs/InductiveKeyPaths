---
name: plan-implement
description: This skill should be used when asked to implement all remaining phases of a PlanN.md plan end-to-end.
---

# Plan Implement

Runs all remaining phases of a plan in a single automated loop.

## Invocation

```
/plan-implement <PLAN> [--end-phase N] [--pause-before-pr] [--pause-before-merge] [--resume wf_ID]
```

Examples:

```
/plan-implement 2.5                           # all remaining phases
/plan-implement 2.5 --end-phase 3             # stop after Phase 3 committed
/plan-implement 2.5 --pause-before-pr         # stop before push/PR
/plan-implement 2.5 --resume wf_abc123        # resume from workflow journal
```

## Parse args

```bash
bash .claude/skills/plan-implement/scripts/parse-args.sh <args>
```

Outputs (one shell-quoted variable per line): `PLAN`, `PLAN_FILE`, `VERSION`,
`END_PHASE`, `PAUSE_BEFORE_PR`, `PAUSE_BEFORE_MERGE`, `RESUME_RUN_ID`.

## Invoke the Workflow

<!-- Phase 2 fills this in -->

## On Workflow Completion

<!-- Phase 4 fills this in -->

## Final-phase push/PR/merge

<!-- Phase 5 fills this in -->

