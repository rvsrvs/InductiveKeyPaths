---
name: lens-law-verifier
description: Use after adding or modifying an InductiveKeyPath construction, a LensTypes node struct, or the @Inductive macro output. Verifies P1–P8 formal properties.
metadata:
  type: skill
---

# Lens Law Verifier

Verify the eight formal properties (P1–P8) that any correct `InductiveKeyPath`
or `LensTypes` implementation must satisfy.

## Reference

Full derivations in `VisionSupplement.md §9`. The properties below are the
Swift-level statements.

---

## The Eight Properties

### P1 — Functoriality (composition invariant)

For every `.branch(keyPath: kp, child: tail)` value `p`:

```swift
p.keyPath == kp.appending(path: tail.keyPath)!
```

The accumulated `keyPath` is the composition of all hops. This mirrors the
functor law: the free category must map concatenation of generators to
composition of morphisms.

### P2 — Component sequence length

`p.componentKeyPaths.count` equals the number of **non-identity** hops in `p`.
Identity hops (`\.self`) are cut-eliminated and contribute zero to the count.

```swift
let leaf = InductiveKeyPath(keyPath: \Company.division)
leaf.componentKeyPaths.count == 1   // one non-identity hop

let identity = InductiveKeyPath(keyPath: \Company.self)
identity.componentKeyPaths.count == 0  // identity cut-eliminated
```

### P3 — Component sequence decomposition

| Case | `componentKeyPaths` |
|---|---|
| `.branch`, non-identity `kp` | `[kp] + tail.componentKeyPaths` |
| `.branch`, identity `kp` (\.self) | `tail.componentKeyPaths` |
| `.leaf`, non-identity `kp` | `[kp]` |
| `.leaf`, identity `kp` (\.self) | `[]` |

### P4 — Extensional matching (quotient property)

If `p.componentKeyPaths == q.componentKeyPaths` for any two `InductiveKeyPath`
values (possibly different `Next` types):

```swift
p ~= q                       // extensional equality: true
p.hashValue == q.hashValue   // Hashable aligned with ~=
```

**Note**: `p == q` is *intensional* — same concrete type, same structure. Cross-`Next`
equality is accessed only via `~=`. `AnyHashable(p) == AnyHashable(q)` is NOT
guaranteed for different `Next` types; use `~=` explicitly.

### P5 — Partial order reflexivity

```swift
p.isSuperpath(of: p)  // true
p.isSubpath(of: p)    // true
p >=~ p               // true  (extensional superpath-or-equal)
p <=~ p               // true  (extensional subpath-or-equal)
```

### P6 — Partial order: proper prefix implies strict superpath

If `p.componentKeyPaths` is a proper prefix of `q.componentKeyPaths`:

```swift
p.isSuperpath(of: q)  // true  — p is higher up the chain
q.isSubpath(of: p)    // true  — q extends p
q.isSuperpath(of: p)  // false — antisymmetry
p.isSubpath(of: q)    // false — antisymmetry
p >~ q                // true  — strict superpath
```

### P7 — Value coherence with component application

For any `root: Root`, applying the component key paths sequentially via
`KeyPath.appending` yields the same result as `root[keyPath: p.keyPath]`:

```swift
// Single-hop:
root[keyPath: p.keyPath] == root[keyPath: p.componentKeyPaths[0] as! KeyPath<Root, Value>]

// Multi-hop — fold componentKeyPaths via appending:
let composed = componentKeyPaths.dropFirst().reduce(componentKeyPaths[0]) { acc, next in
    (acc as AnyKeyPath).appending(path: next)!
}
root[keyPath: p.keyPath] == root[keyPath: composed as! KeyPath<Root, Value>]
```

### P8 — Leaf termination coincides with one syntactic hop

`Next == Never` (the `.leaf` case) if and only if `p` was constructed from a
single generating morphism. Identity leaves are still leaves:

| Construction | `Next` | `componentKeyPaths.count` |
|---|---|---|
| `.leaf(\Company.division)` | `Never` | 1 |
| `.leaf(\Company.self)` | `Never` | 0 (identity, cut-eliminated) |
| `.branch(kp, tail)` | Some type T | ≥ 1 (if non-identity kp) |

---

## How to Verify via RunCodeSnippet

Use `RunCodeSnippet` in the context of a file that imports `KeyPathAlgebra`.
Replace `Company`, `Division`, etc. with types from the project under test.

```swift
// Setup
let leaf  = InductiveKeyPath(keyPath: \Company.division)
let two   = InductiveKeyPath(\Company.division, \Division.region)
let three = InductiveKeyPath(\Company.division, InductiveKeyPath(\Division.region, \Region.hub))

// P1 — composition
print("P1:", three.keyPath == (\Company.division).appending(path: two.keyPath.appending(path: \Region.hub)!) ? "✓" : "✗")

// P2 — component count
print("P2 leaf:", leaf.componentKeyPaths.count == 1 ? "✓" : "✗")
print("P2 two:",  two.componentKeyPaths.count  == 2 ? "✓" : "✗")

// P3 — decomposition
print("P3 leaf:", leaf.componentKeyPaths == [\Company.division] as [AnyKeyPath] ? "✓" : "✗")

// P4 — extensional equality and hash alignment
let leaf2 = InductiveKeyPath(\Company.self, InductiveKeyPath(keyPath: \Company.division))
print("P4 ~=:",   leaf ~= leaf2 ? "✓" : "✗")
print("P4 hash:", leaf.hashValue == leaf2.hashValue ? "✓" : "✗")

// P5 — reflexivity
print("P5:", leaf.isSuperpath(of: leaf) && leaf.isSubpath(of: leaf) ? "✓" : "✗")

// P6 — proper prefix
print("P6 super:", leaf.isSuperpath(of: two) ? "✓" : "✗")
print("P6 sub:",   two.isSubpath(of: leaf)   ? "✓" : "✗")
print("P6 strict:", (leaf >~ two) && !(two >~ leaf) ? "✓" : "✗")

// P7 — value coherence
let co = Company(division: Division(region: Region(hub: Hub(city: "NYC"))))
let val = co[keyPath: two.keyPath]
let manual = co[keyPath: \Company.division][keyPath: \Division.region]
print("P7:", val == manual ? "✓" : "✗")

// P8 — leaf termination
print("P8 leaf count:", leaf.componentKeyPaths.count == 1 ? "✓" : "✗")
```

---

## Verifying LensTypes Conformers

For `LensTypes` nodes (generated by `@Inductive`), the same properties hold at
the type level. Use metatypes instead of values:

```swift
// P3 — components decomposition for a 3-hop hierarchy
CompanyToHub.Division.Region.Hub.components
// == [\Company.division, \Division.region, \Region.hub]

// P5 — reflexivity via operators
CompanyToHub.Division.self >=~ CompanyToHub.Division.self   // true
CompanyToHub.Division.self <=~ CompanyToHub.Division.self   // true

// P6 — proper prefix
CompanyToHub.Division.self >=~ CompanyToHub.Division.Region.Hub.self  // true (superpath)
CompanyToHub.Division.Region.Hub.self <=~ CompanyToHub.Division.self  // true (subpath)

// P8 — leaf vs. non-leaf
CompanyToHub.Division.Region.Hub.Next.self == Never.self  // true (leaf)
CompanyToHub.Division.Next.self == Region.self            // true (non-leaf)
```

---

## Failure Modes to Watch For

| Symptom | Likely cause |
|---|---|
| P1 fails for multi-hop | `keyPath` property skips a hop or appends in wrong order |
| P2 count wrong | Identity cut-elimination missing or double-counting |
| P3 `.branch` with identity not cutting | Cut-elimination guard missing in `componentKeyPaths` |
| P4 `~=` returns wrong result | `componentKeyPaths` not normalized before comparison |
| P4 hash mismatch | `Hashable` hashing structural representation, not components |
| P5 reflexivity fails | `isSuperpath` uses strict `<` instead of `<=` for count check |
| P6 antisymmetry fails | `isSuperpath` is not a proper prefix check (uses `==` not `prefix`) |
| P7 value mismatch | `keyPath` appends hops in reverse order |
| P8 branch has `Never` | `Next` type set to `Never` for a multi-hop path |

---

## Report format

Report each failing property as actionable side information a fix can consume directly,
not as a bare verdict:

```
FILE:     Sources/InductiveKeyPath/InductiveKeyPath.swift:87   (or the RunCodeSnippet context)
PROPERTY: P3 — component sequence decomposition
EXPECTED: two.componentKeyPaths.count == 2
ACTUAL:   1 (identity hop not cut-eliminated)
CAUSE:    cut-elimination guard missing in componentKeyPaths (see Failure Modes)
FIX:      guard against \.self before prepending kp in the .branch case
```

If P1–P8 all hold: "All properties verified (P1–P8)."

---

## Locating the Relevant Tests

- P1–P8 properties: `Tests/InductiveKeyPathTests/InductiveKeyPathTests.swift`
  — `InductiveKeyPathKeyPathTests`, `InductiveKeyPathPartialOrderTests`, `ExtensionalMatchTests`
- Cut-elimination: `ExtensionalMatchTests` — `identityMiddle_*`, `identityFirst_*`, `identityThroughout_*`
- Operator coverage: `InductiveKeyPathPartialOrderTests` — `operators_*` group

## Reference

- P1–P8 formal statements: `VisionSupplement.md §9`
- `componentKeyPaths` canonical form: `Vision.md §"componentKeyPaths — the normal form"`
- Extensional vs. intensional equality: `Vision.md §"Extensional equality (~=)"`
- Hashing alignment: `Vision.md §"Hashing"`
