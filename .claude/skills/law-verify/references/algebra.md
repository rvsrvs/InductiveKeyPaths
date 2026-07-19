# Optic Algebra Laws

Verify path algebra operator results against the expected composition table
and catch subtle mismatches from misaligned `Hashable` implementations.

## The Operators

### Pure-lens operators (InductiveKeyPathElement × InductiveKeyPathElement)

| Operator | Returns | Meaning |
|---|---|---|
| `p >=~ q` | `Bool` | p's components are a prefix of q's — p is ancestor-or-equal |
| `p <=~ q` | `Bool` | q's components are a prefix of p's — p is descendant-or-equal |
| `p >~ q`  | `Bool` | p is a strict ancestor (prefix and shorter) |
| `p <~ q`  | `Bool` | p is a strict descendant |
| `p ~= q`  | `Bool` | Same component sequence, any Swift type |
| `classify(p, q)` | `KeyPathRelationship` | `.equal`, `.superpath`, `.subpath`, `.unrelated` |

### Pure-prism operators (InductiveCasePathElement × InductiveCasePathElement)

Same operator names and semantics; constraint uses `InductiveCasePathElement` instead of `InductiveKeyPathElement`.

### Mixed operators (mixed InductiveKeyPathElement and InductiveCasePathElement)

| Operator | Returns | Meaning |
|---|---|---|
| `p >=~? q` | `Bool` | Mixed-family superpath-or-equal |
| `p <=~? q` | `Bool` | Mixed-family subpath-or-equal |
| `p >~? q`  | `Bool` | Mixed-family strict superpath |
| `p <~? q`  | `Bool` | Mixed-family strict subpath |
| `p ~=? q`  | `Bool` | Mixed-family extensional equality |
| `classifyMixed(p, q)` | `KeyPathRelationship?` | `nil` if undetermined |

The `?` suffix signals these operators may be revised when future plans introduce
`AffineTypes`.

## How to Read `componentKeyPaths` Sequences

Every `InductiveKeyPathElement` and `InductiveCasePathElement` conformer exposes
`var componentKeyPaths: [String]`. Print them in a `RunCodeSnippet` to debug:

```swift
print(CompanyToHub.value.componentKeyPaths)
// ["division", "region", "hub"]  — three hops

print(OrgUnit.DivisionPath.value.componentKeyPaths)
// ["division"]  — one case hop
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
| `#inductive(\Company.division)` | `#inductive(\Company.division)` | `.equal` |
| `#inductive(\Company.division)` | `CompanyToHub.value` | `.superpath` |
| `CompanyToHub.value` | `#inductive(\Company.division)` | `.subpath` |
| `#inductive(\Company.division)` | `#inductive(\Company.division.region.hub)` | `.superpath` |
| `#inductive(\Company.division)` | `OrgUnit.DivisionPath.value` | `.unrelated` (different Root) |

## Catching False-Positive `.equal` from Misaligned Hashable

The most common algebra bug: two structurally distinct paths hash to the same
bucket and compare equal via `~=`. Check with:

```swift
// These should NOT be equal:
let a = OrgUnit.DivisionPath.value    // leaf for .division
let b = OrgUnit.ContractorPath.value  // leaf for .contractor
print(a ~= b)    // must be false
print(a == b)    // must be false

// Hash collision check:
print(a.hashValue == b.hashValue)  // false in a correct implementation
```

`InductiveCasePath` hashes from `componentKeyPaths`. If hashing from structural
placeholders, distinct leaf paths could collide.

## Verifying Mixed Operators Agree with Pure Operators

When `>=~?` is called with two `InductiveCasePathElement` arguments, it should return
the same result as `>=~`:

```swift
// Pure prism:
let a = OrgUnit.DivisionPath.value
let pureSame  = a >=~ a
// Mixed:
let mixedSame = a >=~? a
assert(pureSame == mixedSame)  // must agree
```

If they disagree, check whether Swift resolved the overload to the correct
specialization (pure operators are more specific).

## Locating the Relevant Tests

- Pure-lens algebra: `Tests/KeyPathAlgebraTests/KeyPathAlgebraTests.swift`
- Pure-prism algebra: `Tests/CasePathAlgebraTests/PrismAlgebraTests.swift`
- Mixed algebra: `Tests/OpticsAlgebraTests/MixedPathAlgebraTests.swift`
- `InductiveCasePath` components decomposition (Q2–Q3): `Tests/InductiveCasePathTests/InductiveCasePathTests.swift`

## Reference

- `VisionSupplement.md §13.3` — composition table
- `Sources/KeyPathAlgebra/OpticPathAlgebra.swift` — pure-lens operator implementations
- `Sources/CasePathAlgebra/PrismPathAlgebra.swift` — pure-prism operator implementations
- `Sources/OpticsAlgebra/` — mixed operator implementations
