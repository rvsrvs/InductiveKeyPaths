---
name: vision-consistency-review
description: This skill should be used when a phase has been committed and its types or protocol conformances need to be checked against the canonical optic design in Vision.md.
metadata:
  type: skill
allowed-tools: [Agent]
---

# Vision Consistency Review

Dispatch consistency verification to a fresh-context agent — do not run the checklist inline.

## Dispatch

Use the Agent tool with this prompt:

> You are an independent verifier. Assume nothing is correct until verified.
>
> Execute every section below in order. For each checklist item, verify it directly — do not assume it passes because it was recently modified. Return a verdict per section with PASS/FAIL for each item. Flag failures. Do not propose fixes.
>
> **1. Protocol Stack Completeness**
>
> Read `Sources/TypeFamilies/` and confirm these protocols exist and are public:
> - `OpticTypes<Root, Value>: ~Copyable, ~Escapable`
> - `OpticPathTypes: OpticTypes` with `Predecessor`
> - `LensTypes: OpticPathTypes` with `step: KeyPath<Predecessor, Value>` and `components: [AnyKeyPath]`
> - `PrismTypes: OpticPathTypes` with `caseStep: CaseKeyPath<Predecessor, Value>` and `components: [AnyKeyPath]`
> - `CasePathable` with `AllCasePaths` and `allCasePaths`
> - `InductiveCasePathElement<Root, Value>` with `isEqual(to:)`, `preview(_:)`, `review(_:)`
>
> Cross-check Vision.md §"The Four Protocols" — every item in the protocol stack diagram must have a corresponding `.swift` file.
>
> **2. Macro Output vs. Vision.md Canonical Examples**
>
> For `@Inductive`: expand `@Inductive(rootKeyPath: \Company.division.region.hub)` via Xcode and confirm output matches Vision.md §"@Inductive(rootKeyPath:)". Confirm nested struct names follow UpperCamelCase-of-key-path-component rule. Confirm root node has `components == []` and `value == \Root.self`.
>
> For `@Prism`: expand `@Prism` on a test enum and confirm Layer 1 matches Vision.md §"@Prism — three-layer enum annotation". Confirm Layer 2 uses `Prisms` namespace (NOT `Cases`). Confirm Layer 3 struct names carry the `Node` suffix. Confirm all three case shapes (single-value, multi-value tuple, zero-value Void) produce correct output.
>
> **3. `componentKeyPaths` Alignment with P1–P8 / Q1–Q8**
>
> For LensTypes (P1–P8): verify P1 (composition: `IKP.keyPath` == `step1 appending step2`), P3 (component count: leaf → 1, branch depth N → N), P4 (extensional `~=`: same component sequence → equal hashValue).
>
> For PrismTypes / InductiveCasePath (Q1–Q8): verify Q2 (component count: leaf → 1, two-hop branch → 2), Q3 (decomposition: leaf → `[ck]`, branch → `[ck] + child.componentKeyPaths`), Q4 (extensional matching: same component sequence ↔ `~=`-equal), Q7 (value coherence: Kleisli-composing components via `flatMap` equals `preview(root)`).
>
> Reference: `Tests/InductiveCasePathTests/InductiveCasePathTests.swift` (Q1–Q8 group).
>
> **4. Operator Naming Conventions**
>
> - Pure-lens operators: `>=~`, `<=~`, `>~`, `<~`, `~=`, `classify` (no `?` suffix)
> - Pure-prism operators: same names (resolved via `LensTypes` vs `PrismTypes` constraint)
> - Mixed operators: `>=~?`, `<=~?`, `>~?`, `<~?`, `~=?`, `classifyMixed` (`?` suffix)
> - `classifyMixed` is a plain function (no `?` in identifier)
> - No operator named `classify?` (would be a syntax error)
>
> Reference: `Sources/KeyPathAlgebra/OpticPathAlgebra.swift` and `MixedPathAlgebra.swift`.
>
> **5. Vision.md Correctness Spot-Checks**
>
> - `Vision.md §"InductiveCasePath — Value-Level Prism Structure"` shows `enum Prisms` (not `enum Cases`) in Layer 2
> - Plan 2 roadmap entry says "in the `Prisms` namespace" (not `Cases`)
> - `\OrgUnit.Cases.division` references in static `let` declarations are correct — `OrgUnit.Cases` is the `CasePathable` typealias (`Case<OrgUnit>`), not the `Prisms` enum
> - The `@Prism` example in `Vision.md §"What the Macros Generate"` shows all three layers
>
> **6. DocC Consistency**
>
> - `TypeFamiliesProtocolStack.md` Summary table includes `PrismTypes` and `InductiveCasePath`
> - `TypeFamilies.md` catalog has entries for `CasePathable`, `AnyCasePath`, `Case`, and `InductiveCasePathElement`
> - No dangling `@@` or `<!-- TODO -->` markers in DocC files

Report the agent's verdict to the user.

---

## Reference

A structured checklist for verifying the codebase against the canonical design
documented in `Vision.md` and `VisionSupplement.md`.

## When to Use

- Before marking any phase complete (especially phases that touch protocol conformances,
  macro output, or algebra operators)
- After refactoring or renaming types to confirm Vision.md examples still match
- When adding a new `LensTypes` or `PrismTypes` conformer
- When reviewing Plan N for cross-plan consistency before implementation

---

## Checklist

### 1. Protocol Stack Completeness

Read `Sources/TypeFamilies/` and confirm these protocols exist and are public:

- [ ] `OpticTypes<Root, Value>: ~Copyable, ~Escapable`
- [ ] `OpticPathTypes: OpticTypes` with `Predecessor`
- [ ] `LensTypes: OpticPathTypes` with `step: KeyPath<Predecessor, Value>` and `components: [AnyKeyPath]`
- [ ] `PrismTypes: OpticPathTypes` with `caseStep: CaseKeyPath<Predecessor, Value>` and `components: [AnyKeyPath]`
- [ ] `CasePathable` with `AllCasePaths` and `allCasePaths`
- [ ] `InductiveCasePathElement<Root, Value>` with `isEqual(to:)`, `preview(_:)`, `review(_:)`

Cross-check: Vision.md §"The Four Protocols" shows the hierarchy; every item in the
protocol stack diagram must have a corresponding `.swift` file.

### 2. Macro Output vs. Vision.md Canonical Examples

For `@Inductive`:

- [ ] Expand `@Inductive(rootKeyPath: \Company.division.region.hub)` via Xcode's
  "Expand Macro" and confirm the output matches Vision.md §"@Inductive(rootKeyPath:)"
- [ ] Confirm nested struct names follow UpperCamelCase-of-key-path-component rule
- [ ] Confirm root node has `components == []` and `value == \Root.self`

For `@Prism`:

- [ ] Expand `@Prism` on a test enum and confirm Layer 1 (CasePathable + AllCasePaths)
  matches the canonical output in Vision.md §"@Prism — three-layer enum annotation"
- [ ] Confirm Layer 2 uses `Prisms` namespace (NOT `Cases`)
- [ ] Confirm Layer 3 struct names carry the `Node` suffix
- [ ] Confirm all three case shapes produce correct output:
  - Single-value: `Value = TheAssociatedType`
  - Multi-value: `Value = (T1, T2)` tuple
  - Zero-value: `Value = Void`

### 3. `componentKeyPaths` Alignment with P1–P8 / Q1–Q8

**For LensTypes (P1–P8 invariants from Vision.md §"The Path Algebra"):**

- [ ] `P1` — composition: `IKP.keyPath` == `step1 appending step2`
- [ ] `P3` — component count: leaf → 1, branch depth N → N
- [ ] `P4` — extensional `~=`: two independently constructed paths with same
  component sequence compare `~=`-equal and have equal `hashValue`

**For PrismTypes / InductiveCasePath (Q1–Q8 from Plan 2):**

- [ ] `Q2` — component count: leaf → 1, two-hop branch → 2
- [ ] `Q3` — decomposition: leaf → `[ck]`, branch → `[ck] + child.componentKeyPaths`
- [ ] `Q4` — extensional matching: same component sequence ↔ `~=`-equal
- [ ] `Q7` — value coherence: Kleisli-composing components via `flatMap` equals `preview(root)`

Reference: `Tests/InductiveCasePathTests/InductiveCasePathTests.swift` (Q1–Q8 group)

### 4. Operator Naming Conventions

- [ ] Pure-lens operators: `>=~`, `<=~`, `>~`, `<~`, `~=`, `classify` (no `?` suffix)
- [ ] Pure-prism operators: same names (resolved via `LensTypes` vs `PrismTypes` constraint)
- [ ] Mixed operators: `>=~?`, `<=~?`, `>~?`, `<~?`, `~=?`, `classifyMixed` (`?` suffix)
- [ ] `classifyMixed` is a plain function (no `?` in identifier — Swift doesn't allow it)
- [ ] No operator named `classify?` (would be a syntax error)

Reference: `Sources/KeyPathAlgebra/OpticPathAlgebra.swift` and `MixedPathAlgebra.swift`

### 5. Vision.md Correctness Spot-Checks

- [ ] `Vision.md §"InductiveCasePath — Value-Level Prism Structure"` shows `enum Prisms`
  (not `enum Cases`) in the Layer 2 code block
- [ ] Plan 2 roadmap entry says "in the `Prisms` namespace" (not `Cases`)
- [ ] `\OrgUnit.Cases.division` references in static `let` declarations are correct —
  `OrgUnit.Cases` is the `CasePathable` typealias (`Case<OrgUnit>`), not the `Prisms` enum
- [ ] The `@Prism` example in `Vision.md §"What the Macros Generate"` shows all three layers

### 6. DocC Consistency

- [ ] `TypeFamiliesProtocolStack.md` Summary table includes `PrismTypes` and `InductiveCasePath`
- [ ] `TypeFamilies.md` catalog has entries for `CasePathable`, `AnyCasePath`, `Case`,
  and `InductiveCasePathElement`
- [ ] No dangling `@@` or `<!-- TODO -->` markers in DocC files

---

## Quick Commands

**List all public types in TypeFamilies:**
```bash
grep -rh "^public protocol\|^public struct\|^public enum\|^public class" \
    Sources/TypeFamilies/ | sort
```

**Check for `Cases` namespace (should not appear as a generated enum):**
```bash
grep -rn "enum Cases {" Sources/
# Should return zero results in generated/macro output
```

**Verify @Prism expands to Prisms namespace:**
```bash
grep -rn "enum Prisms" Sources/ExampleModels/
# Should show the generated Prisms enum for OrgUnit and NetworkError
```

**Check operator names:**
```bash
grep -rn "infix operator\|^public func >=~\|^public func <=~" Sources/KeyPathAlgebra/
```

---

## Reference Documents

- `Vision.md` — canonical Swift examples for every API surface
- `VisionSupplement.md §§10–13` — Kleisli category, InductiveCasePath theory
- `GeneralizedAlgebraicDataTypes.md` — GADT workaround explanation (context for `Next == Never`)
- `Plan2.md §Architectural Notes A–G` — design decisions for Plan 2 naming
