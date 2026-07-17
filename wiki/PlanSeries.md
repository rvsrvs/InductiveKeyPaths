---
type: project
status: active
created: 2026-07-12
updated: 2026-07-15
started: 2026-07-12
source: memory-migration
---

# PlanSeries

Six-plan evolution of the InductiveKeyPath library toward `InductiveOptics`. Each plan adds one layer of the full optics hierarchy following the **two-tier pattern**.

---

## Two-tier pattern (applied to every plan)

1. **Protocol layer** — type-level algebra using normalized `components: [AnyKeyPath]` arrays and metatype operators. Zero runtime cost; relationships are compiler-verified facts about static types.
2. **Value-level inductive structure** — a `Next`-preserving enum (`.leaf`/`.branch`) for runtime path inspection, pattern matching, and composition.
3. **Macro** — generates both layers from a single annotation.

---

## Plan status

| Plan | Version | Status | Goal |
|---|---|---|---|
| Plan 1 | `0.1.0` | ✅ Complete | Prism Protocol Layer: `PrismTypes`, `CasePathable`, `AnyCasePath`, `Case<>` phantom. |
| Plan 2 | `0.2.0` | 🔄 Active | `InductiveCasePath` (value-level prism); `@Prism` macro; `InductiveCasePathElement`. |
| Plan 3 | `0.3.0` | Planned | `InductiveWritableKeyPath`; read-write lenses; `WritableLensTypes`; `@Lens` macro. |
| Plan 4 | `0.4.0` | Planned | `InductiveTraversal`; collection focus; `TraversalTypes`; `@Traversal` macro. |
| Plan 5 | `0.5.0` | Planned | `InductiveAffineTraversal`; mixed-path `then(_:)` composition; `AffineTypes` protocol. |
| Plan 6 | `0.6.0` | Planned | Full composition lattice (all 9 combos); GADT `IKPBranch`/`IKPLeaf`; package rename to `InductiveOptics`. |

---

## Plan 2 detail (active)

**Value-level additions:**
- `InductiveCasePath<Root, Next, Value>` — enum with `.leaf(CaseKeyPath)` and `.branch(caseKeyPath:child:)`
- `InductiveCasePathElement<Root, Value>` — base protocol parallel to `InductiveKeyPathElement`
- `componentKeyPaths: [AnyKeyPath]` on `InductiveCasePath`
- Mixed-path operators `>=~?`, `<=~?` (provisional; finalized Plan 5)

**`@Prism` macro:** generates `CasePathable` (Layer 1) + `InductiveCasePath` statics (Layer 2) + `{CaseName}Node: PrismTypes` structs (Layer 3). Handles single-value, multi-value (tuple), and zero-value (`Void`) case shapes.

**`VisionSupplement` additions:** §§10–13 — Kleisli ambient category, `InductiveCasePath` as free Kleisli morphism, Q1–Q8, mixed-path algebra.

---

Source files: `Vision.md` §"Implementation Roadmap", `Plan1.md`, `Plan2.md`, `GeneralizedAlgebraicDataTypes.md`.
