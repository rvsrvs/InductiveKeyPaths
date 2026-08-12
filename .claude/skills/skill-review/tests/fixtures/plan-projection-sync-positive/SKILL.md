---
name: plan-projection-sync-positive
description: This skill should be used when testing plan-projection-sync detection on a correctly-ordered direct-write, sync, then regen sequence.
---

# Plan-Projection Sync Positive Fixture

A fixture that correctly interposes a git-bug sync call between a direct edit and a
projection regenerate, closing the race the anti-pattern fixture reproduces.

## Step 1 — Hand-edit the checklist

Use the Edit tool to change the `[ ]` marker to `[x]` directly in `plans/my-plan.md`.

## Step 2 — Push the edit into git-bug

```bash
bash "$REPO/.claude/scripts/plan-import.sh" import --file "plans/my-plan.md"
```

## Step 3 — Regenerate the projection

```bash
bash "$REPO/.claude/scripts/plan-project.sh" plan <PLAN_BUG_ID>
```

Step 2 means Step 3 regenerates from a git-bug state that already includes the Step 1 edit.
