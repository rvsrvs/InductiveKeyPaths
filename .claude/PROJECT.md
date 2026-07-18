# InductiveKeyPath — Project Context

This file is the authoritative index for skills and agents working in this project.
Read it first at the start of any plan or phase work. It tells you what to read next.

---

## Purpose

InductiveKeyPath is a Swift library implementing typed optics — Lenses, Prisms, Traversals, and their compositions — expressed entirely through Swift's static type system, generics, and macros. No `Any`, no `@escaping`, no class inheritance. Development proceeds through a numbered sequence of plans, each delivering one tier of the optics hierarchy. The library is never "done"; each plan builds on the last.

---

## Reference Documents

Read in this order before any plan creation, plan review, or phase implementation work:

| # | File | Why |
|---|---|---|
| 1 | `VisionSupplement.md` | Category-theoretic foundations; Q-property requirements every new type must satisfy |
| 2 | `Vision.md` | Cross-plan constraints, canonical Swift API examples, naming conventions, Implementation Roadmap |
| 3 | `GeneralizedAlgebraicDataTypes.md` | GADT limitations in Swift that shape macro design requirements |
| 4 | Most recent `PlanN-1.md` | Completed phase structure, architectural decisions, skills created in the prior plan |
| 5 | `CHANGELOG.md` | Which phases are already recorded as complete |

Derive all naming conventions, operator reservations, and type-hierarchy rules from these documents. Do not encode project-specific vocabulary into skills — read it here.

---

## Plan and Phase Numbering

Both plans and phases use Dewey-decimal numbering. This allows ad-hoc interpolation of plans or phases discovered mid-stream without renumbering everything.

### Plan numbers → version tags

| Form | Example | Version tag | File |
|---|---|---|---|
| Integer | `3` | `0.3.0` | `Plan3.md` |
| Decimal sub-plan | `2.2` | `0.2.2` | `Plan2.2.md` |
| Letter suffix | `4a`, `4b` | `0.4.1`, `0.4.2` | `Plan4a.md` |

Rule: plan `N` → `0.N.0`; plan `N.M` → `0.N.M`; plan `Na` → `0.N.1`, `Nb` → `0.N.2`, etc.

### Phase numbers

Phases within a plan are also Dewey-decimal. A phase `1.2` is an interpolated step between Phase 1 and Phase 2 — added when a phase needs to be split after the plan was written.

Phase 0 (when present) is always housekeeping — uncommitted changes from the prior plan and tag corrections.

---

## Example executables

Run these as part of pre-commit validation (via the `git-commit` skill):

- `InductiveKeyPathExamples`
- `KeyPathAlgebraExamples`

---

## Skill Configuration

| Skill | Project-local setting |
|---|---|
| `plan-create` | Template: `.claude/skills/plan-create/references/plan-template.md` |
| `plan-review` | Evaluates `PlanN.md` for structural conformance before Phase 1 |
| `phase-implement` | Drives a single phase end-to-end including build, format, lint, code-review, commit |
| `phase-ledger` | Tracks and resumes multi-phase progress; invoke at start and after each commit |
| `plan-implement` | Drives all phases of a plan end-to-end via Workflow; per-phase review gate |
| `phase-review` | Verifies a committed phase delivered exactly what was planned (scope, completeness, test validity) |
