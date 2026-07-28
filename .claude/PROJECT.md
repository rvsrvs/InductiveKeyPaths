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
| 4 | Most recent prior plan file | Completed phase structure, architectural decisions, skills created in the prior plan |
| 5 | `CHANGELOG.md` | Which phases are already recorded as complete |

Derive all naming conventions, operator reservations, and type-hierarchy rules from these documents. Do not encode project-specific vocabulary into skills — read it here.

---

## Plan and Phase Numbering

Plan **labels** are date-prefixed slugs; **phases** stay Dewey-decimal (interpolatable). A label names the plan file and its cross-references — nothing more. It is deliberately unlike a semver so `0.3.7` is unambiguously a version everywhere it appears (Plan 3.8, D1).

### Plan labels (date-slug form)

A new plan is `plans/YYYY-MM-DD-<kebab-title>.md`, where the date is the plan's creation date (`date -u +%F`) and the title is the H1 lowercased with non-alphanumerics collapsed to single hyphens. The grammar the resolvers enforce is:

```text
^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+$
```

| Property | How the form delivers it |
|---|---|
| Chronological ordering | leading `YYYY-MM-DD` sorts lexically |
| Collision-resistance | date + title; a genuine same-day, same-title clash appends `-2`, `-3`, … (D5) |
| Readability | kebab title |
| Cannot be mistaken for a version | nothing in the form resembles `X.Y.Z` |

Labels never interpolate: a split becomes a **new** dated slug carrying a `> **Refines:** <label>` header rather than a renumber.

### Version tags and the label↔version binding

Version tags are **standard semver assigned at land**, decoupled from the label (Plan 3.2). At creation a plan declares a **release kind** — `major`, `minor`, or `patch` — via the greppable header line `> **Release:** <kind>` (D2); it rides inside the squash-merged plan file, so the land-time tagger always sees the kind the author chose. At land the concrete version is computed from origin's current maximum semver tag plus that bump (`major → (X+1).0.0`, `minor → X.(Y+1).0`, `patch → X.Y.(Z+1)`). Because the version is read-then-bumped against live tags with a push-collision retry, parallel plans in separate worktrees land race-correctly regardless of merge order. The first plan to declare `major` cuts `1.0.0`.

The binding "this label shipped as this version" is stamped into **two immutable places at land** (Plan 3.8, D2), and these are the **source of truth**:

1. **`> **Landed:** X.Y.Z`** — stamped into the plan file header directly beneath `> **Release:** <kind>` (plan→version). The `Release:`→`Landed:` pair reads as an audit trail: "declared a patch, shipped as `0.3.7`."
2. **`plan: <label>`** — a line added to the annotated git tag message (version→plan).

Both are greppable in git history in either direction. `plans/INDEX.md`'s Version column mirrors the binding for at-a-glance status but is **never** the source of truth.

### Dewey labels — deprecated, still resolving

The legacy Dewey label form (`PlanN.md`, e.g. `Plan3.md`, `Plan2.2.md`, `Plan4a.md`) is **deprecated** but continues to resolve: every resolver is **dual-form** (Plan 3.8, D3), branching on mutually-exclusive anchored regexes — Dewey `^[0-9]+(\.[0-9]+)*$` **or** the date-slug grammar above. Historical plan files on this branch were retrofitted to date-slugs (D4), **including the former `Plan3.8.md` boundary (D6, later reversed) — no plan file retains a Dewey name.** The dual-form resolvers remain solely so historical Dewey labels still resolve — most importantly the `plan: Plan3.8` trailer on the immutable `0.3.8` tag, which is never rewritten.

Removing the Dewey branch is out of scope for Plan 3.8 and assigned to a named follow-on **Dewey-removal plan**, whose entry condition is: Plans 3.6 and 3.7 have landed **and** the filename retrofit is complete **and** a grep sweep finds no live Dewey reference. (Legacy semver fallback: a plan with no `> **Release:** <kind>` header lands via the old derive-from-number path, `Plan N → 0.N.0`; Plan 3.2 is the last plan tagged that way, `0.3.2`. Existing tags `0.1.0`–`0.3.2` keep their assigned versions — no back-migration.)

### Phase numbers

Phases within a plan are also Dewey-decimal. A phase `1.2` is an interpolated step between Phase 1 and Phase 2 — added when a phase needs to be split after the plan was written.

Phase 0 (when present) is always housekeeping — uncommitted changes from the prior plan and tag corrections.

---

## Example executables

Run these as part of pre-commit validation (via the `git-commit` skill):

- `InductiveKeyPathExamples`
- `KeyPathAlgebraExamples`

---

## Mechanism scripts

Deterministic checks live under `.claude/scripts/` (the repo's mechanism-script home, per the
repeatable-process principle). Beyond the pre-existing `enforce-worktree-branch.sh` and
`parse-plan-id.sh`, Plan 3.6 added two doc-integrity guards (bash 5, `bats`-tested under
`.claude/scripts/tests/`):

| Script | Role |
|---|---|
| `check-doc-links.sh` | Fails on any dangling relative `*.md` link across tracked markdown; blocking after a redirect stub is placed |
| `check-agents-claude-sync.sh` | Fails when the worktree→branch table or hard-constraint markers drift between `AGENTS.md` and the canonical `CLAUDE.md` |

---

## Skill Configuration

| Skill | Project-local setting |
|---|---|
| `plan-create` | Template: `.claude/skills/plan-create/references/plan-template.md`; prefers code-based acceptance criteria (`law-verify`/snapshot/`Vision.md` example) over prose restating a testable property; template carries an optional "Verified by" reference line |
| `plan-review` | Evaluates a plan file for structural conformance before Phase 1; flags a prose acceptance criterion that restates a `law-verify`/snapshot/example-checkable property (rich-reference dimension) |
| `phase-implement` | Drives a single phase end-to-end including build, format, lint, code-review, commit |
| `phase-ledger` | Tracks and resumes multi-phase progress; invoke at start and after each commit |
| `plan-implement` | Drives all phases of a plan end-to-end via Workflow; per-phase review gate |
| `phase-review` | Verifies a committed phase delivered exactly what was planned (scope, completeness, test validity) |
| `route-verify` | Verifies route/state-transition contracts against fixtures — which branch a route function emits for a given state, not agent-answer quality (mirrors `law-verify`) |
| `context-review` | The `/doctor` analog; Agent F classifies each standing rule `load-bearing`/`soften-to-principle`/`delete-as-obvious` (bounded by the protected-invariants allowlist), and an optional rightsizing mode quotes `scripts/context-size.sh` line/token estimates + poses the 80%-cut question |
| `skill-creator` | Authors WHEN-only descriptions; prefers an expressive `description:` + clear parameter/field naming over embedded usage examples (interface-over-examples); carries a verification-loop placement lens + five-step loop-creation checklist + `/verify`-first anti-proliferation nudge, all citing `coding-standards` → `references/19-VerificationLoops.md` |
| `skill-review` | Audits skills for SDO conformance; carries a should-fix interface-over-examples signal flagging example blocks a clearer interface/description would replace; also carries an advisory verification-trigger reliability finding for embedded-check skills (control flow reaches the check + description surfaces it), citing ref 19's Embedded pattern |
| `learning-capture` | Records a correction for later sessions; escalates a recurrence to a prose hard-rule and, when the lesson is an enforceable check, to a verification loop routed by judgment (deterministic → `/script-extract`, judgment → a verification skill placed via ref 19) |
| `coding-standards` | Reference series lives under `references/NN-*.md`; topic references run through `19-VerificationLoops.md` (deployment-pattern taxonomy: standalone / embedded / chained / PR-wide + escalation signal, Plan 3.5), with the trailers pinned last at `97-References` / `98-Appendices` / `99-RevisionHistory` (moved from `14/15/16`, Plan 3.5) |
