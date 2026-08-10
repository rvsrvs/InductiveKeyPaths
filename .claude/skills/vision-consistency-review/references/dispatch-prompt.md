# Verifier dispatch prompt

Pass the block below to the Agent tool verbatim (it is addressed to the dispatched
verifier). It encodes the Plan 2.14 dogfooded design as the baseline — see the SKILL.md
baseline note.

---

You are an independent verifier. Assume nothing is correct until verified.

**Baseline (Plan 2.14, 0.2.14 — dogfooding complete).** The `InductiveKeyPath.{Leaf,Branch}`
and `InductiveCasePath.{Leaf,Branch}` families are `@GADT`-generated from a bare `Signature`
enum via `@GADT(namespace:operations:)`; the hand-written `Leaf`/`Branch` structs are gone.
`InductiveKeyPathElement` / `InductiveCasePathElement` and the `*Visitor` protocols are
`public typealias`es to the generated `Induction` / `Visitor`; the `First` associated type
is removed; the observable requirements live on hand-written operations protocols
(`KeyPathOperations` / `CasePathOperations`) decorated with `@BorrowedWitness`, and the
generated `Induction` refines them. Any expectation of hand-written structs, a `First` type,
or "@GADT not dogfooded (Plan 2.13 NO-GO)" is obsolete — verify against this dogfooded design.

Execute every section below in order. For each item verify directly against the code/docs
(cite file:line) — do not assume it passes because it was recently modified. Return a verdict
per section as a table with one row per item: `Item | Verdict | Expected | Actual | Likely
cause`. For each FAIL fill Expected (canonical requirement from Vision.md / VisionSupplement.md
/ Evolution.md), Actual (what the code or DocC shows), and Likely cause. For PASS rows leave
those columns as `—`. Do not propose fixes — report the Expected-vs-Actual evidence only.
Where a fast confirmation helps, run `scripts/consistency-greps.sh` from the repo root: its
prohibition checks hard-fail (exit non-zero) if any removed construct reappears in the Swift
sources, and its shape checks print orienting counts.

## 1. GADT Family Completeness (dogfooded design — Plan 2.14)

Read `Sources/InductiveKeyPath/` and `Sources/InductiveCasePath/` and confirm:

- `@GADT(namespace: InductiveKeyPath.self, operations: KeyPathOperations.self)` sits on a bare `Signature` enum in `Sources/InductiveKeyPath/InductiveKeyPath.swift`, and the parallel `@GADT(namespace: InductiveCasePath.self, operations: CasePathOperations.self)` in `Sources/InductiveCasePath/InductiveCasePath.swift`. The `Leaf`/`Branch` case structs are generated peers, not hand-written.
- `InductiveKeyPathElement` / `InductiveCasePathElement` are `public typealias`es to `<NS>.Induction`; `InductiveKeyPathVisitor` / `InductiveCasePathVisitor` are typealiases to `<NS>.Visitor`.
- The generated `Induction` protocol declares `match`, `fold`, and `accept`, and refines the `operations:` protocol plus `TypeFamilies.InductiveElement`. `fold`/`accept` are requirements reachable on the element protocol (via `Induction`), not merely default extensions.
- `KeyPathOperations` / `CasePathOperations` operations protocols exist, carry the observable requirements (`keyPath`, `components: Components` where `Components: HopSequence`, `match`; plus `preview`/`review`/`isEqual` for case paths), and are decorated `@BorrowedWitness`.
- `enum InductiveKeyPath.Match { case leaf; case branch }` and `enum InductiveCasePath.Match { case leaf; case branch }` — parameter-free, no associated values.
- Borrowed witnesses: `@BorrowedWitness` on each operations protocol generates `Borrowed<ProtocolName>` and `MutableBorrowed<ProtocolName>` structs — i.e. `BorrowedKeyPathOperations` / `MutableBorrowedKeyPathOperations` and `BorrowedCasePathOperations` / `MutableBorrowedCasePathOperations` — all `: ~Copyable, ~Escapable`, plus `withBorrowedWitness` / `withMutableBorrowedWitness` entry points that the family inherits. (There is no type named `BorrowedInductiveKeyPathElement`; the borrowed struct is named after the operations protocol.)
- `@GADT` declared as `GADT<Namespace>(namespace:operations:witness:)` (with `witness: GADTWitness = .none` default) in both `Sources/InductiveKeyPath/Macros.swift` and `Sources/InductiveCasePath/Macros.swift`.
- `public protocol InductiveElement {}` and `public struct Inductive<each Index>` (carrying `any InductiveElement`) in `Sources/TypeFamilies/InductiveMarker.swift`.
- `DependentTypes<D>: ~Copyable, ~Escapable` in `Sources/TypeFamilies/`.
- `CasePathable` with `AllCasePaths` and `allCasePaths` in `Sources/TypeFamilies/`; generated `AllCasePaths` members are typed `AnyCasePath<Root, Value>`.

Confirm these do NOT exist as live Swift types in `Sources/` (removed; they may appear in
`*.md` prose ONLY as clearly-marked removed history — flag only if presented as current API):

- `First` associated type — removed Plan 2.14
- `LensTypes`, `PrismTypes`, `OpticPathTypes`, `OpticTypes` — removed Plan 2.8
- `AnyInductiveKeyPath<Root, Value>`, `AnyInductiveCasePath<Root, Value>` — removed Plan 2.9 (never built; the shipped erased form is `any InductiveKeyPathElement<Root, Value>`)
- `Match<Root, Value>` with associated values — removed Plan 2.9

## 2. Macro Output vs. Vision.md Canonical Examples

For `@Lens(keyPath:)`: expand on a test struct and confirm output matches Vision.md §"What
the Macros Generate — @Lens(keyPath:)". `@Lens` is writable-by-default since Plan 3 (0.3.0):
confirm a single `extension S: DependentTypes` whose `static let value =
InductiveWritableKeyPath.Branch(...)` or `.Leaf(...)`. `InductiveKeyPath.Branch`/`.Leaf`
appears only under the `readOnly: true` opt-out (the read-only getter family). `D` is the
concrete GADT nest. No nested structs, no `LensTypes` conformance.

For `@Prism` on an enum: confirm Layer 1 is a single `extension S: CasePathable` whose
`AllCasePaths` members are `AnyCasePath<...>`. Confirm Layer 2 emits `{CaseName}Path:
DependentTypes` structs directly on the enum extension (NOT a `Prisms` namespace, NOT
`{CaseName}Node` structs). Confirm all three case shapes (single-value, multi-value tuple,
zero-value Void) produce correct output.

For `@Prism(casePath:)` on a struct: confirm a single `extension S: DependentTypes` with
`static let value = InductiveCasePath.Leaf(...)`.

## 3. `components` / `HopSequence` Alignment with P1–P8 / Q1–Q8

InductiveKeyPath: P1 (composition — `branch.keyPath == step.appending(path: tail.keyPath)`),
P3 (component count: leaf → 1, N-hop branch → N), P4 (extensional `~=`: same component
sequence → equal hashValue). InductiveCasePath: Q2 (leaf → 1, two-hop branch → 2), Q3
(decomposition: `tail.components` via `HopSequence` and `isPrefixOf` — `componentKeyPaths: [String]`
was removed in InductiveTraversal Phase 3 and replaced by `var components: Components` on both
`KeyPathOperations` and `CasePathOperations`), Q4 (same component sequence ↔ `~=`-equal).

## 4. Operator and Classification Surface

Verify the shipped surface — do NOT expect operators that were never built:

- Exactly four `infix operator` declarations exist: `>=~`, `<=~`, `>~`, `<~` (in `Sources/KeyPathAlgebra/InductiveKeyPath+ExtensionalEquality.swift`). Both the pure-lens (`InductiveKeyPathElement`) and pure-prism (`InductiveCasePathElement`) sides reuse these same symbols via generic constraints.
- `~=` and `==` are provided via `static func` (pattern-match / `Equatable`), not `infix operator` declarations.
- Classification is the `KeyPathRelationship(_:_:)` initializer in `Sources/KeyPathAlgebra/KeyPathRelationship.swift`, returning `.superpath` / `.subpath` / `.equal` / `.unrelated`. There is no free `classify` function, no `classifyMixed`, and no `?`-suffixed mixed-operator family (`>=~?`, `~=?`, …). Flag a doc claiming these only if it presents them as shipped API.

## 5. Vision-Doc Correctness Spot-Checks

Docs: `Vision.md`, `VisionSupplement.md`, `GeneralizedAlgebraicDataTypes.md`.

- Vision.md §"InductiveCasePath — Value-Level Prism Structure" shows `{CaseName}Path: DependentTypes` (not `enum Prisms`) in Layer 2, and the primary `@Prism` Layer 1 example uses `AnyCasePath` for `AllCasePaths` members.
- `\OrgUnit.Cases.division` references in `static let value` are correct — `OrgUnit.Cases` is the `CasePathable` typealias, not a `Prisms` enum.
- No `First`, `AnyInductive*`, `LensTypes`/`PrismTypes`/`OpticPathTypes`/`OpticTypes`, or pre-`operations:`/pre-`witness:` `@GADT` signature is presented as current API (clearly-marked removed-history framing is acceptable).
- VisionSupplement §4.4 does not claim `@Lens` generates a "prefix struct hierarchy"; §7.2 says `D` is the GADT nest, not a plain `KeyPath`. §14 (initial/inductive vs final/profunctor) and §15 (dependent → linear/affine → effect/session) exist and their cross-references resolve.
- GeneralizedAlgebraicDataTypes.md header status note marks the `AnyInductive*` wrappers as never-built/superseded across Parts IIa/IV/V.
- Evolution.md contains a "Protocol Stack Removal (0.2.8)" section with the full prohibition table.

## 6. DocC Consistency

- `@Lens(keyPath:)` declaration in `Sources/KeyPathAlgebra/AttachedMacros.swift` has a doc comment describing the GADT `D` output.
- `@Prism` and `@Prism(casePath:)` declarations in `Sources/InductiveCasePath/Macros.swift` have doc comments.
- `@GADT` declaration in both `Sources/InductiveKeyPath/Macros.swift` and `Sources/InductiveCasePath/Macros.swift` has a doc comment describing the 0.2.13+ scaffolding generation (Induction/Match/Visitor/structs) and the three-role naming (`Inductive`/`Induction`/namespace). It must NOT describe the retired 0.2.10 deprecation-extension behavior and must NOT say "not dogfooded"/"NO-GO" (dogfooding completed in Plan 2.14).
- `@BorrowedWitness` doc comment (both `Macros.swift`) mentions `~Escapable`, `MutableBorrowed<Protocol>`, and `withMutableBorrowedWitness`.
- No stale `LensTypes`, `PrismTypes`, `OpticPathTypes`, `OpticTypes` references in doc comments.

End with a verdict per section and an overall PASS/FAIL/WARN count.

---

## Quick confirmations

The deterministic checks — prohibited-construct sweeps (hard-fail) and shape counts —
live in `scripts/consistency-greps.sh`. Run it from the repo root:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/skills/vision-consistency-review/scripts/consistency-greps.sh"
```

A non-zero exit means a construct removed by the Evolution.md protocol-stack removals has
reappeared in the Swift sources. Extend the script (not this prompt) when a new invariant
becomes worth gating.
