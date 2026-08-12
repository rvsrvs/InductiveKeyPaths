---
name: plan-projection-sync-negative
description: This skill should be used when testing plan-projection-sync detection on the direct-write-then-regen-without-sync anti-pattern.
---

# Plan-Projection Sync Negative Fixture

A fixture that reproduces the anti-pattern: it hand-edits a projected plan file with the Edit
tool, then regenerates the projection, without ever pushing the edit into git-bug first.

## Step 1 — Hand-edit the checklist

Use the Edit tool to change the `[ ]` marker to `[x]` directly in `plans/my-plan.md`.

## Step 2 — Regenerate the projection

```bash
bash "$REPO/.claude/scripts/plan-project.sh" plan <PLAN_BUG_ID>
```

This overwrites `plans/my-plan.md` from git-bug, discarding the Step 1 edit.
