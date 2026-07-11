---
name: create-plan
description: Create a new PlanN.md for the InductiveKeyPath project. Invoke when the user asks to create or draft the next plan.
---

# Create Plan — InductiveKeyPath

This is the InductiveKeyPath project overlay for the global `create-plan` skill.

**First read the global skill at `~/.claude/commands/create-plan/SKILL.md`** for the base process (Steps 1–5, No Placeholders, Final Two Phases, Version Numbering). Then apply the additions below, which override or extend the global defaults.

## Step 1 — Read documents (InductiveKeyPath order)

Replace the generic Step 1 with this ordered list:

1. `VisionSupplement.md` — category-theoretic foundations; establishes what Q-properties each new type must satisfy
2. `Vision.md` — cross-plan constraints, canonical Swift API examples, Implementation Roadmap (tells you what comes next)
3. `GeneralizedAlgebraicDataTypes.md` — GADT limitations; shapes macro requirements
4. The immediately prior `PlanN-1.md` — completed phase structure, architectural notes, skill creation list
5. `CHANGELOG.md` — confirm which phases are already recorded as complete

## Plan template

Use `.claude/commands/create-plan/references/plan-template.md` (the project-local template) rather than the global one. It contains InductiveKeyPath-specific sections: the optics-hierarchy Delivered vs. deferred table, Vision.md correction steps in the Exports phase, and the Evolution series progress table.

## Project-specific naming rules

- Sum-type path namespace: `Prisms` — NOT `Cases` (that shadows `typealias Cases = Case<Self>`)
- PrismTypes struct suffix: `Node` (e.g., `DivisionNode`) — avoids `typealias Value = Division` self-referencing the struct
- Mixed-path operator suffix: `?` signals revisability (e.g., `>=~?`, `>~?`) — introduced as provisional in Plan 2; finalized in Plan 3

## Version table

| Plan | Version |
|---|---|
| Plan 1 | `0.1.0` |
| Plan 2 | `0.2.0` |
| Plan 3 | `0.3.0` |
| Plan 4 | `0.4.0` |
| Plan 5 | `0.5.0` |
| Plan 6 | `0.6.0` |

Phase 0 (if needed): housekeeping — uncommitted changes from prior plan, tag corrections.
