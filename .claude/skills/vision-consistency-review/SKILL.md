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
> Execute every section below in order. For each checklist item, verify it directly — do not assume it passes because it was recently modified. Return a verdict per section with one row per item: `Item | Verdict | Expected | Actual | Likely cause`. For each FAIL, fill Expected (the canonical requirement from Vision.md / VisionSupplement.md / Evolution.md), Actual (what the code or DocC currently shows), and Likely cause. For PASS rows leave Expected/Actual/Likely cause as `—`. Do not propose fixes — report the Expected-vs-Actual evidence only.
>
> **1. GADT Protocol Completeness**
>
> Read `Sources/InductiveKeyPath/` and `Sources/InductiveCasePath/` and confirm these types exist and are public:
>
> - `InductiveKeyPath` namespace with nested `Leaf<Root, Value>` and `Branch<Root, Next, Tail>` structs conforming to `InductiveKeyPathElement`
> - `InductiveCasePath` namespace with nested `Leaf<Root, Value>` and `Branch<Root, Next, Tail>` structs conforming to `InductiveCasePathElement`
> - `InductiveKeyPathVisitor` protocol with `visitLeaf` and `visitBranch` requirements
> - `InductiveCasePathVisitor` protocol with `visitLeaf` and `visitBranch` requirements
> - `accept` protocol requirement on `InductiveKeyPathElement` and `InductiveCasePathElement`
> - `fold` as a protocol requirement (not a default extension) on both element protocols
> - `enum InductiveKeyPath.Match { case leaf; case branch }` — no type parameters, no associated values
> - `BorrowedInductiveKeyPathElement: ~Copyable, ~Escapable` and `BorrowedInductiveCasePathElement: ~Copyable, ~Escapable` (Plan 2.10 — both must carry ~Escapable)
> - `MutableBorrowedInductiveKeyPathElement: ~Copyable, ~Escapable` and `MutableBorrowedInductiveCasePathElement: ~Copyable, ~Escapable` (Plan 2.10 — mutable borrowed witnesses)
> - `withBorrowedWitness` and `withMutableBorrowedWitness` extensions on `InductiveKeyPathElement` and `InductiveCasePathElement` (Plan 2.10)
> - `@GADT(namespace:)` macro declared in `Sources/InductiveKeyPath/Macros.swift` and `Sources/InductiveCasePath/Macros.swift` with a required `namespace:` argument (Plan 2.13 redesign; the DocC must not describe the retired 0.2.10 deprecation-extension behavior)
> - `public protocol InductiveElement {}` and `public struct Inductive<each Index>` (carrying `any InductiveElement`) in `Sources/TypeFamilies/InductiveMarker.swift` (Plan 2.13)
> - `enum InductiveCasePath.Match { case leaf; case branch }` — same
> - `DependentTypes<D>: ~Copyable, ~Escapable` in `Sources/TypeFamilies/`
> - `CasePathable` with `AllCasePaths` and `allCasePaths` in `Sources/TypeFamilies/`
>
> Note (Plan 2.13): `@GADT` was **not** dogfooded onto the hand-written `Leaf`/`Branch` (Phase 3 NO-GO — `@BorrowedWitness` on the element protocols cannot be regenerated on a `@GADT`-emitted peer). The hand-written `InductiveKeyPath`/`InductiveCasePath` structs and element protocols above remain authoritative; the macro's generation is validated only by the `Chain`/`Tree` fixtures in `Sources/GADTExamples/`.
>
> Confirm these types do NOT exist (removed in Plan 2.8 or 2.9):
>
> - `LensTypes`, `PrismTypes`, `OpticPathTypes`, `OpticTypes` — prohibited (removed Plan 2.8)
> - `AnyInductiveKeyPath<Root, Value>` — removed in Plan 2.9
> - `AnyInductiveCasePath<Root, Value>` — removed in Plan 2.9
> - `Match<Root, Value>` with associated values — removed in Plan 2.9
>
> **2. Macro Output vs. Vision.md Canonical Examples**
>
> For `@Lens(keyPath:)`: expand on a test struct and confirm output matches Vision.md §"What the Macros Generate — @Lens(keyPath:)". Confirm the macro emits a single `extension S: DependentTypes` with `static let value = InductiveKeyPath.Branch(...)` or `InductiveKeyPath.Leaf(...)`. Confirm no nested structs, no `LensTypes` conformance.
>
> For `@Prism` on an enum: expand and confirm Layer 1 matches Vision.md §"@Prism — two-layer enum annotation". Confirm Layer 2 emits `{CaseName}Path: DependentTypes` structs directly on the enum extension (NOT a `Prisms` namespace, NOT `{CaseName}Node` structs). Confirm all three case shapes (single-value, multi-value tuple, zero-value Void) produce correct output.
>
> For `@Prism(casePath:)` on a struct: confirm a single `extension S: DependentTypes` with `static let value = InductiveCasePath.Leaf(...)`.
>
> **3. `componentKeyPaths` Alignment with P1–P8 / Q1–Q8**
>
> For InductiveKeyPath (P1–P8): verify P1 (composition: `branch.keyPath == step.appending(path: tail.keyPath)`), P3 (component count: leaf → 1, N-hop branch → N), P4 (extensional `~=`: same component sequence → equal hashValue).
>
> For InductiveCasePath (Q1–Q8): verify Q2 (component count: leaf → 1, two-hop branch → 2), Q3 (decomposition: leaf → `[name]`, branch → `[name] + tail.componentKeyPaths`), Q4 (extensional matching: same component sequence ↔ `~=`-equal).
>
> **4. Operator Naming Conventions**
>
> - Pure-lens operators on `InductiveKeyPathElement`: `>=~`, `<=~`, `>~`, `<~`, `~=`, `classify` (no `?` suffix)
> - Pure-prism operators on `InductiveCasePathElement`: same names (resolved via different conformance constraint)
> - Mixed operators: `>=~?`, `<=~?`, `>~?`, `<~?`, `~=?`, `classifyMixed` (`?` suffix)
> - No operator named `classify?` (Swift syntax error)
>
> Reference: `Sources/KeyPathAlgebra/OpticPathAlgebra.swift`, `Sources/CasePathAlgebra/PrismPathAlgebra.swift`, `Sources/OpticsAlgebra/`.
>
> **5. Vision.md Correctness Spot-Checks**
>
> - `Vision.md §"InductiveCasePath — Value-Level Prism Structure"` shows `{CaseName}Path: DependentTypes` (not `enum Prisms`) in the Layer 2 code block
> - Plan 2 roadmap entry says "`{CaseName}Path: DependentTypes` structs directly on the enum extension"
> - `\OrgUnit.Cases.division` references in `static let value` declarations are correct — `OrgUnit.Cases` is the `CasePathable` typealias, not a `Prisms` enum
> - Evolution.md contains "Protocol Stack Removal (0.2.8)" section with the full prohibition table
>
> **6. DocC Consistency**
>
> - `@Lens(keyPath:)` declaration in `Sources/KeyPathAlgebra/AttachedMacros.swift` has a doc comment describing the GADT output
> - `@Prism(casePath:)` declaration in `Sources/InductiveCasePath/Macros.swift` has a doc comment
> - `@GADT` declaration in both `Sources/InductiveKeyPath/Macros.swift` and `Sources/InductiveCasePath/Macros.swift` has a doc comment (Plan 2.10)
> - `@BorrowedWitness` doc comment mentions `~Escapable`, `MutableBorrowed<Protocol>`, and `withMutableBorrowedWitness` (Plan 2.10)
> - No stale `LensTypes`, `PrismTypes`, `OpticPathTypes`, `OpticTypes` references in doc comments

Report the agent's verdict to the user.

---

## Reference

A structured checklist for verifying the codebase against the canonical design
documented in `Vision.md` and `VisionSupplement.md`.

## Checklist

### 1. GADT Protocol Completeness

- [ ] `InductiveKeyPath.Leaf<Root, Value>` and `InductiveKeyPath.Branch<Root, Next, Tail>` exist and are public
- [ ] `InductiveCasePath.Leaf<Root, Value>` and `InductiveCasePath.Branch<Root, Next, Tail>` exist and are public
- [ ] `InductiveKeyPathVisitor` and `InductiveCasePathVisitor` protocols exist
- [ ] `accept` is a protocol requirement on `InductiveKeyPathElement` and `InductiveCasePathElement`
- [ ] `fold` is a protocol requirement (not a default extension) on both element protocols
- [ ] `InductiveKeyPath.Match` and `InductiveCasePath.Match` are parameter-free enums with `case leaf` and `case branch` only
- [ ] `DependentTypes<D>: ~Copyable, ~Escapable` in `Sources/TypeFamilies/`
- [ ] `CasePathable` with `AllCasePaths` and `allCasePaths` in `Sources/TypeFamilies/`
- [ ] `LensTypes`, `PrismTypes`, `OpticPathTypes`, `OpticTypes` do NOT exist anywhere in `Sources/`
- [ ] `AnyInductiveKeyPath` and `AnyInductiveCasePath` do NOT exist anywhere in `Sources/`
- [ ] `BorrowedInductiveKeyPathElement` and `BorrowedInductiveCasePathElement` are `: ~Copyable, ~Escapable` (Plan 2.10)
- [ ] `MutableBorrowedInductiveKeyPathElement` and `MutableBorrowedInductiveCasePathElement` exist (Plan 2.10)
- [ ] `withBorrowedWitness` and `withMutableBorrowedWitness` extensions exist on both element protocols (Plan 2.10)
- [ ] `@GADT(namespace:)` macro declared with a required `namespace:` argument in both `Macros.swift` files (Plan 2.13 redesign)
- [ ] `InductiveElement` protocol and `Inductive<each Index>` carrier exist in `Sources/TypeFamilies/InductiveMarker.swift` (Plan 2.13)

### 2. Macro Output vs. Vision.md Canonical Examples

For `@Lens(keyPath:)`:

- [ ] Expand on a test struct — output is a single `extension S: DependentTypes` with `static let value = InductiveKeyPath.Branch(...)` or `InductiveKeyPath.Leaf(...)`
- [ ] No nested structs generated
- [ ] No `LensTypes` or `OpticPathTypes` conformances emitted

For `@Prism` on an enum:

- [ ] Layer 1 (`CasePathable` + `AllCasePaths`) matches Vision.md §"@Prism — two-layer enum annotation"
- [ ] Layer 2 emits `{CaseName}Path: DependentTypes` structs directly on enum extension
- [ ] No `Prisms` namespace generated
- [ ] No `{CaseName}Node` structs generated
- [ ] All three case shapes produce correct output (single-value, multi-value tuple, zero-value Void)

For `@Prism(casePath:)` on a struct:

- [ ] Single `extension S: DependentTypes` with `static let value = InductiveCasePath.Leaf(...)`

### 3. `componentKeyPaths` Alignment with P1–P8 / Q1–Q8

- [ ] P1 — composition invariant: `branch.keyPath == step.appending(path: tail.keyPath)`
- [ ] P3 — component count: leaf → 1, N-hop branch → N
- [ ] P4 — extensional `~=`: same component sequence → `~=`-equal and equal hashValue
- [ ] Q2 — case path component count: leaf → 1, two-hop branch → 2
- [ ] Q3 — decomposition: leaf → `[name]`, branch → `[name] + tail.componentKeyPaths`
- [ ] Q4 — extensional matching: same component sequence ↔ `~=`-equal

### 4. Operator Naming Conventions

- [ ] Pure-lens operators: `>=~`, `<=~`, `>~`, `<~`, `~=`, `classify` (no `?` suffix)
- [ ] Pure-prism operators: same names on `InductiveCasePathElement` constraint
- [ ] Mixed operators: `>=~?`, `<=~?`, `>~?`, `<~?`, `~=?`, `classifyMixed` (`?` suffix)
- [ ] No operator named `classify?`

### 5. Vision.md Correctness Spot-Checks

- [ ] Vision.md Layer 2 shows `{CaseName}Path: DependentTypes` (not `Prisms` namespace)
- [ ] Plan 2 roadmap entry updated for `{CaseName}Path` structs
- [ ] `Evolution.md` contains "Protocol Stack Removal (0.2.8)" prohibition table

### 6. DocC Consistency

- [ ] `@Lens(keyPath:)` doc comment describes GADT `D` type output
- [ ] `@Prism(casePath:)` doc comment present and accurate
- [ ] `@GADT` doc comment present in both `InductiveKeyPath/Macros.swift` and `InductiveCasePath/Macros.swift`, describing the 0.2.13 scaffolding generation (Induction/Match/Visitor/structs) and the three-role naming (`Inductive`/`Induction`/namespace) — not the retired 0.2.10 behavior
- [ ] `@BorrowedWitness` doc comment mentions `~Escapable`, `MutableBorrowed<Protocol>`, and `withMutableBorrowedWitness` (Plan 2.10)
- [ ] No stale `LensTypes`/`PrismTypes`/`OpticPathTypes`/`OpticTypes` in doc comments

---

## Quick Commands

**List all public types in TypeFamilies:**

```bash
grep -rh "^public protocol\|^public struct\|^public enum\|^public class" \
    Sources/TypeFamilies/ | sort
```

**Confirm removed protocols are gone:**

```bash
grep -rn "LensTypes\|PrismTypes\|OpticPathTypes\|OpticTypes" Sources/
# Should return zero results
```

**Confirm no Prisms namespace generated:**

```bash
grep -rn "enum Prisms" Sources/
# Should return zero results
```

**Confirm {CaseName}Path pattern is present:**

```bash
grep -rn "Path: DependentTypes" Sources/ExampleModels/
```

**Check operator names:**

```bash
grep -rn "infix operator\|^public func >=~\|^public func <=~" Sources/KeyPathAlgebra/ Sources/CasePathAlgebra/
```

---

## Reference Documents

- `Vision.md` — canonical Swift examples for every API surface
- `VisionSupplement.md §§10–13` — Kleisli category, InductiveCasePath theory
- `GeneralizedAlgebraicDataTypes.md` — GADT workaround explanation
- `Evolution.md` — prohibition table for removed constructs
