---
name: optic-algebra-checker
description: Use after adding algebra tests or operators, or when debugging unexpected relationship classifications. Checks algebra operator results (>=~, <=~, classify, classifyMixed) against VisionSupplement.md §13.3.
metadata:
  type: skill
---

# Optic Algebra Checker

Verify path algebra operator results against the expected composition table
and catch subtle mismatches from misaligned `Hashable` implementations.

## The Operators

### Pure-lens operators (LensTypes × LensTypes)

| Operator | Returns | Meaning |
|---|---|---|
| `L >=~ R` | `Bool` | L's components are a prefix of R's — L is ancestor-or-equal |
| `L <=~ R` | `Bool` | R's components are a prefix of L's — L is descendant-or-equal |
| `L >~ R`  | `Bool` | L is a strict ancestor (prefix and shorter) |
| `L <~ R`  | `Bool` | L is a strict descendant |
| `L ~= R`  | `Bool` | Same component sequence, any Swift type |
| `classify(L, R)` | `KeyPathRelationship` | `.equal`, `.superpath`, `.subpath`, `.unrelated` |

### Pure-prism operators (PrismTypes × PrismTypes)

Same operator names and semantics; `LensTypes` replaced by `PrismTypes`.

### Mixed operators (OpticPathTypes × OpticPathTypes)

| Operator | Returns | Meaning |
|---|---|---|
| `L >=~? R` | `Bool` | Mixed-family superpath-or-equal |
| `L <=~? R` | `Bool` | Mixed-family subpath-or-equal |
| `L >~? R`  | `Bool` | Mixed-family strict superpath |
| `L <~? R`  | `Bool` | Mixed-family strict subpath |
| `L ~=? R`  | `Bool` | Mixed-family extensional equality |
| `classifyMixed(L, R)` | `KeyPathRelationship?` | `nil` if undetermined |

The `?` suffix signals these operators may be revised when Plan 3 introduces
`AffineTypes`.

## How to Read `components` Arrays

Every optic node exposes `static var components: [AnyKeyPath]`. Print them
in a `RunCodeSnippet` to debug unexpected results:

```swift
print(CompanyToHub.Division.components)
// [KeyPath<Company, Division>]  — one hop

print(CompanyToHub.Division.Region.Hub.components)
// [KeyPath<Company, Division>, KeyPath<Division, Region>, KeyPath<Region, Hub>]

print(OrgUnit.Prisms.DivisionNode.components)
// [KeyPath<Case<OrgUnit>, Case<Division>>]  — one CaseKeyPath hop
```

## How to Interpret `KeyPathRelationship` Values

```swift
public enum KeyPathRelationship {
    case equal      // identical component sequences
    case superpath  // lhs.components is a proper prefix of rhs.components
    case subpath    // rhs.components is a proper prefix of lhs.components
    case unrelated  // no prefix relationship
}
```

`superpath` means "lhs is an ancestor" — lhs has FEWER components. This
matches the mathematical convention: the shorter path (closer to root) is
the superpath. Confirm with:

```swift
// A 1-hop path is a superpath of a 3-hop path with matching prefix:
classify(CompanyToHub.Division.self, CompanyToHub.Division.Region.Hub.self)
// → .superpath  (Division < Region < Hub in the component chain)
```

## Composition Table Reference

From `VisionSupplement.md §13.3`, the expected results for the example hierarchy:

| LHS | RHS | `classify` |
|---|---|---|
| `CompanyToHub` | `CompanyToHub` | `.equal` |
| `CompanyToHub` | `CompanyToHub.Division` | `.superpath` |
| `CompanyToHub.Division` | `CompanyToHub` | `.subpath` |
| `CompanyToHub.Division` | `CompanyToHub.Division.Region.Hub` | `.superpath` |
| `CompanyToHub.Division` | `OrgUnit.Prisms.DivisionNode` | `.unrelated` (different Root) |

For cross-family pairs with the SAME root and component sequence — e.g., a
`LensTypes` path and a `PrismTypes` path that happen to use the same steps —
the result is `.unrelated` because `KeyPath<A,B> != CaseKeyPath<A,B>` at the
`AnyKeyPath` equality level.

## Catching False-Positive `.equal` from Misaligned Hashable

The most common algebra bug: two structurally distinct paths hash to the same
bucket and compare equal via `~=`. Check with:

```swift
// These should NOT be equal:
let a = OrgUnit.Prisms.division    // leaf CaseKeyPath for .division
let b = OrgUnit.Prisms.contractor  // leaf CaseKeyPath for .contractor
print(a ~= b)    // must be false
print(a == b)    // must be false

// Hash collision check:
print(a.hashValue == b.hashValue)  // false in a correct implementation
```

`InductiveCasePath` hashes from `componentKeyPaths` (via `_InductiveKeyPathComponents`).
If hashing from structural placeholders (an earlier bug — see Phase 3 of Plan 2),
distinct leaf paths could collide. The Phase 3 fix replaced the structural hash with
the canonical-form hash.

## Verifying Mixed Operators Agree with Pure Operators

When `>=~?` is called with two `PrismTypes` arguments, it should return the same
result as `>=~`:

```swift
// Pure prism:
let pureSame  = OrgUnit.Prisms.DivisionNode.self >=~ OrgUnit.Prisms.DivisionNode.self
// Mixed:
let mixedSame = OrgUnit.Prisms.DivisionNode.self >=~? OrgUnit.Prisms.DivisionNode.self
assert(pureSame == mixedSame)  // must agree
```

If they disagree, check whether Swift resolved the overload to the correct
specialization (pure operators are more specific).

## Locating the Relevant Tests

- Pure-lens algebra: `Tests/KeyPathAlgebraTests/KeyPathAlgebraTests.swift`
- Pure-prism algebra: `Tests/KeyPathAlgebraTests/PrismProtocolTests.swift`
- Mixed algebra: `Tests/KeyPathAlgebraTests/MixedPathAlgebraTests.swift`
- `InductiveCasePath` components decomposition (Q2–Q3): `Tests/InductiveKeyPathTests/InductiveCasePathTests.swift`

## Report format

Report each mismatch as actionable side information a fix can consume directly, not as a
bare verdict:

```
FILE:     Sources/KeyPathAlgebra/OpticPathAlgebra.swift:34   (or the RunCodeSnippet context)
OPERATOR: classify(CompanyToHub.Division, CompanyToHub.Division.Region.Hub)
EXPECTED: .superpath   (Division is a proper prefix of Division.Region.Hub)
ACTUAL:   .unrelated
CAUSE:    components compared by == instead of prefix check (see composition table)
FIX:      use isPrefix(of:) on the components arrays in classify's prefix branch
```

If every operator result matches the composition table: "Algebra verified against §13.3."

## Reference

- `VisionSupplement.md §13.3` — composition table
- `Sources/KeyPathAlgebra/OpticPathAlgebra.swift` — pure-lens operator implementations
- `Sources/KeyPathAlgebra/PrismPathAlgebra.swift` — pure-prism operator implementations
- `Sources/KeyPathAlgebra/MixedPathAlgebra.swift` — mixed operator implementations
