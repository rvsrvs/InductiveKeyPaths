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

### Plan IDs and version tags

Plan IDs are Dewey-decimal **labels** only — they name the plan file and cross-references, nothing more. Interpolation (`2.2`, `4a`) is preserved.

| Form | Example | File |
|---|---|---|
| Integer | `3` | `Plan3.md` |
| Decimal sub-plan | `2.2` | `Plan2.2.md` |
| Letter suffix | `4a`, `4b` | `Plan4a.md` |

Version tags are **standard semver assigned at land**, decoupled from the plan ID (Plan 3.2, D1/D4). At creation a plan declares a **release kind** — `major`, `minor`, or `patch`; at land time the concrete version is computed from origin's current maximum semver tag plus that bump (`major → (X+1).0.0`, `minor → X.(Y+1).0`, `patch → X.Y.(Z+1)`). Because the version is read-then-bumped against live tags with a push-collision retry, parallel plans in separate worktrees land race-correctly regardless of merge order. The first plan to declare `major` cuts `1.0.0`.

The release kind's authority is the plan file's greppable header line `> **Release:** <kind>` (D2); it rides inside the squash-merged plan file, so the land-time tagger always sees the kind the author chose. `plans/INDEX.md` mirrors it for at-a-glance status but is never the source of truth.

**Legacy fallback (D3):** a plan with no `> **Release:** <kind>` header lands via the old derive-from-number path (`Plan N → 0.N.0`, `N.M → 0.N.M`, `Na → 0.N.1`). Plan 3.2 is the **last** plan tagged this way (`0.3.2`); Plan 4+ carry a `Release:` header and use the land-time path. Existing tags `0.1.0`–`0.3.2` keep their assigned versions — no back-migration.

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
| `plan-review` | Evaluates `PlanN.md` for structural conformance before Phase 1; flags a prose acceptance criterion that restates a `law-verify`/snapshot/example-checkable property (rich-reference dimension) |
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
