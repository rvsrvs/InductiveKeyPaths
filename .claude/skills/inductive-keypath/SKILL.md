---
name: inductive-keypath
description: This skill should be used when adding optic paths to a Swift struct or enum, or when looking up InductiveKeyPath API usage for lenses, prisms, or traversals.
metadata:
  type: skill
  short-description: Type-safe optic paths for Swift structs and enums.
---

# InductiveKeyPath

## Goal

Add type-safe, composable optic paths to Swift types using the `InductiveKeyPath`
library. Use this skill when you want to:

- Navigate multi-hop struct hierarchies without string fragility
- Compare paths structurally (is A an ancestor of B? are they the same path?)
- Embed/extract enum associated values without verbose pattern-matching
- Write generic algorithms over optic paths, independent of concrete types

The library has two path families — **lenses** (product types / structs) and
**prisms** (sum types / enums) — sharing a single algebra over a uniform
`[AnyKeyPath]` component representation. A future **traversal** family will
extend the same hierarchy.

## Quick start

```swift
import KeyPathAlgebra  // re-exports InductiveKeyPath and TypeFamilies
```

**Struct paths (lenses):** annotate with `@Inductive`
**Enum paths (prisms):** annotate with `@Prism` (Plan 2+)

## API interface

Protocol definitions:
- `Sources/TypeFamilies/OpticTypes.swift` — `OpticTypes<Root, Value>`
- `Sources/TypeFamilies/OpticPathTypes.swift` — `OpticPathTypes` (adds `Predecessor`)
- `Sources/TypeFamilies/LensTypes.swift` — `LensTypes` (adds `step`, `components`)
- `Sources/TypeFamilies/DependentTypes.swift` — `DependentTypes<D>` (type-level value)
- `Sources/TypeFamilies/InductiveTypes.swift` — `InductiveTypes` (chain linkage)
- `Sources/TypeFamilies/CasePathable.swift` — `CasePathable`, `CasePathIterable`
- `Sources/TypeFamilies/PrismTypes.swift` — `PrismTypes` (adds `caseStep`, `components`)
- `Sources/TypeFamilies/AnyCasePath.swift` — `AnyCasePath<Root, Value>`
- `Sources/TypeFamilies/CasePathTypes.swift` — `Case<Value>`, `CaseKeyPath` typealias

Algebra operators:
- `Sources/KeyPathAlgebra/OpticPathAlgebra.swift` — lens algebra + cross-type IKP↔LensTypes
- `Sources/CasePathAlgebra/PrismPathAlgebra.swift` — prism algebra
- `Sources/KeyPathAlgebra/MixedPathAlgebra.swift` — mixed operators (`>=~?`, `<=~?`, `classifyMixed`)

Inductive case paths:
- `Sources/InductiveCasePath/InductiveCasePath.swift` — `InductiveCasePath<Root, Next, Value>` enum
- `Sources/InductiveCasePath/InductiveCasePath+Components.swift` — `componentKeyPaths`, `isSuperpath`, `isSubpath`, `~=`
- `Sources/InductiveCasePath/InductiveCasePath+Equatable.swift` — `Equatable` conformance
- `Sources/InductiveCasePath/InductiveCasePath+Hashable.swift` — `Hashable` conformance

Macros:
- `Sources/KeyPathAlgebra/AttachedMacros.swift` — `@Inductive` forms
- `Sources/InductiveKeyPath/InductiveKeyPath.swift` — `InductiveKeyPath` enum + `#inductive`
- `Sources/InductiveKeyPath/Macros.swift` — `@Prism` macro declaration

## Protocol hierarchy

```
OpticTypes<Root, Value>           (~Copyable, ~Escapable — widest possible)
└── OpticPathTypes                (adds Predecessor — root nodes: Predecessor == Root)
    ├── LensTypes                 (adds step: KeyPath, components: [AnyKeyPath])
    ├── PrismTypes                (adds caseStep: CaseKeyPath, components: [AnyKeyPath])
    └── TraversalTypes  [Plan N]  (adds traversalStep: (Root) -> [Value], components: [AnyKeyPath])
```

All three leaf families expose the same `components: [AnyKeyPath]` interface.
The algebra operators (`>=~`, `<=~`, `>~`, `<~`, `~=`, `classify`) compare
these arrays uniformly; the path family only changes the type of the single hop.

---

## LENSES — struct / product-type paths

### How to create a single-hop lens path (flat form)

Annotate an empty struct with `@Inductive(keyPath:)`. The full key path literal
gives both the `Root` and `Value` types and the `DependentTypes.value` property:

```swift
@Inductive(keyPath: \Company.division)
public struct CompanyDivision {}

// Generated:
// CompanyDivision.value      == \Company.division  (KeyPath<Company, Division>)
// CompanyDivision.step       == \Company.division
// CompanyDivision.components == [\Company.division]
// CompanyDivision.D          == KeyPath<Company, Division>
// CompanyDivision.Next       == Never  (leaf)
```

### How to create a nested lens hierarchy (rootKeyPath form)

Annotate with `@Inductive(rootKeyPath:)` to generate one named nested struct per
hop. All struct names default to UpperCamelCase of the key path component:

```swift
@Inductive(rootKeyPath: \Company.division.region.hub)
public struct CompanyToHub {}

// Generated nested types:
// CompanyToHub               — root node, value = \Company.self, components = []
// CompanyToHub.Division      — step = \Company.division,   components = [\Company.division]
// CompanyToHub.Division.Region — step = \Division.region,  components = [\Company.division, \Division.region]
// CompanyToHub.Division.Region.Hub — step = \Region.hub,   components = [3 entries]
```

Generic form (relative key path, root as type argument):

```swift
@Inductive<Company>(rootKeyPath: \.division.region.hub)
public struct CompanyToHub {}
```

### How to use custom struct names

Provide a `names:` array — one entry per hop, leaf last:

```swift
@Inductive<Company>(rootKeyPath: \.division.region, names: ["Div", "Reg"])
public struct OrgToRegion {}

// OrgToRegion.Div      (was Division)
// OrgToRegion.Div.Reg  (was Region)
```

### How to read a value through a lens path

Use `keyPath:` (multi-hop) or `value` (single-hop flat) as a standard `KeyPath`:

```swift
let city = company[keyPath: CompanyToHub.keyPath].city   // Hub (multi-hop)
let div  = company[keyPath: CompanyDivision.value]       // Division (single-hop flat)
```

### How to access the key path type of a node

```swift
CompanyDivision.D.self   // KeyPath<Company, Division>.Type
CompanyDivision.Next.self  // Never.Type (leaf)
CompanyToHub.Division.Next.self  // Region.Type (mid-chain)
```

### How to inspect the chain linkage

`InductiveTypes.Next` is the `Value` type of the CHILD node.
`Never` signals a leaf (chain end):

```swift
CompanyDivision.Next.self   // Never  — leaf
CompanyToHub.Division.Next.self  // Region  — has children
```

---

## PRISMS — enum / sum-type paths

### How to add case paths to an enum (Plan 2+: use `@Prism`)

Annotate the enum with `@Prism`. The macro generates all three layers:

```swift
@Prism
public enum NetworkError: Error, Sendable {
    case timeout(Duration)
    case notFound(URL)
    case serverError(Int, String)
}
```

This generates:
- **Layer 1** — `CasePathable` conformance with `AllCasePaths` (enables `\NetworkError.Cases.timeout` syntax)
- **Layer 2** — `NetworkError.Prisms` enum with `InductiveCasePath` statics
- **Layer 3** — `PrismTypes`-conforming node structs inside `NetworkError.Prisms`

The `Cases` typealias (`Case<Self>`) is synthesised by `CasePathable`; it powers
the `\NetworkError.Cases.timeout` key path expression syntax. The `Prisms` enum
is separate — using `enum Cases { }` would shadow this typealias.

### How to check if an enum value is a certain case

```swift
err.is(\NetworkError.Cases.timeout)   // Bool
```

### How to extract an associated value

```swift
err[case: \NetworkError.Cases.timeout]   // Duration?
```

### How to embed a value into an enum case

```swift
NetworkError.allCasePaths.timeout.embed(.seconds(30))   // NetworkError
```

### How to pattern match in a switch

```swift
switch err {
case \NetworkError.Cases.timeout: ...
case \NetworkError.Cases.notFound: ...
}
```

### How to add a zero-value (void) case

Use `Void` as the `Value` type:

```swift
public var inactive: AnyCasePath<OrgUnit, Void> {
    AnyCasePath(
        embed:   { _ in .inactive },
        extract: { if case .inactive = $0 { return () }; return nil }
    )
}
```

### How to add a multi-value (tuple) case

Swift represents `case foo(Int, String)` as a single `(Int, String)` tuple:

```swift
public var serverError: AnyCasePath<NetworkError, (Int, String)> {
    AnyCasePath(
        embed:   { .serverError($0.0, $0.1) },
        extract: { if case .serverError(let a, let b) = $0 { return (a, b) }; return nil }
    )
}
```

### How to create a PrismTypes node

One zero-stored-property struct per case. `Predecessor == Root` for root-level cases:

```swift
public struct NetworkErrorTimeout: PrismTypes {
    public typealias Root        = NetworkError
    public typealias Value       = Duration
    public typealias Predecessor = NetworkError
    public static var caseStep: CaseKeyPath<NetworkError, Duration> { \NetworkError.Cases.timeout }
    public static var components: [AnyKeyPath] { [caseStep] }
}
```

### How to create a multi-hop PrismTypes node

`components` must accumulate ALL steps from `Root` to `Value`:

```swift
public struct OuterFooInnerBar: PrismTypes {
    public typealias Root        = OuterEnum
    public typealias Value       = InnerType
    public typealias Predecessor = InnerEnum
    public static var caseStep: CaseKeyPath<InnerEnum, InnerType> { \InnerEnum.Cases.bar }
    public static var components: [AnyKeyPath] { OuterFooCase.components + [caseStep] }
}
```

### How to use PrismTypes static extraction and embedding

```swift
NetworkErrorTimeout.extract(from: err)   // Duration?
NetworkErrorTimeout.embed(.seconds(30))  // NetworkError
NetworkErrorTimeout.anyCasePath          // AnyCasePath<NetworkError, Duration>
```

---

## ALGEBRA — shared operators

All operators compare `components: [AnyKeyPath]` arrays. They work on any
`LensTypes` or `PrismTypes` types with the same `Root`.

### How to compare lens paths

```swift
CompanyToHub.self >=~ CompanyToHub.Division.Region.Hub.self  // true  (ancestor)
CompanyToHub.Division.self <=~ CompanyToHub.self              // false (not descendant of root)
CompanyToHub.Division.self >~ CompanyToHub.Division.self      // false (strict, excludes equal)
classify(CompanyToHub.Division.self, CompanyToHub.Division.Region.Hub.self)
// → .superpath
```

| Operator | Meaning |
|---|---|
| `L >=~ R` | L's components are a prefix of R's — L is ancestor-or-equal |
| `L <=~ R` | R's components are a prefix of L's — L is descendant-or-equal |
| `L >~ R`  | L is a strict ancestor (prefix and not equal) |
| `L <~ R`  | L is a strict descendant |
| `L ~= R`  | Same component sequence regardless of Swift type |
| `classify(L, R)` | Returns `KeyPathRelationship`: `.equal`, `.superpath`, `.subpath`, `.unrelated` |

### How to compare prism paths

Same operators, same semantics — `PrismTypes` replaces `LensTypes`:

```swift
NetworkErrorTimeout.self >=~ NetworkErrorTimeout.self   // true  (equal)
NetworkErrorTimeout.self >=~ NetworkErrorNotFound.self  // false (different case — unrelated)
classify(NetworkErrorTimeout.self, NetworkErrorTimeout.self)  // .equal
classify(NetworkErrorTimeout.self, NetworkErrorNotFound.self) // .unrelated
```

### How to check compile-time adjacency (no type erasure)

`isImmediateParent(of:)` accepts only an immediately adjacent child.
Passing a non-adjacent type is a **compile error**, not a runtime false:

```swift
// ✓ compiles — Region.Predecessor == Division.Value
CompanyToHub.Division.isImmediateParent(of: CompanyToHub.Division.Region.self)

// ✗ compile error — Hub.Predecessor == Region, not Division
CompanyToHub.Division.isImmediateParent(of: CompanyToHub.Division.Region.Hub.self)
```

### How to mix lens paths with cross-type InductiveKeyPath algebra

`InductiveKeyPath` values (created with `#inductive`) compare directly with
`LensTypes` metatypes because both reduce to `[AnyKeyPath]` component sequences:

```swift
let ikpDiv: InductiveKeyPath<_, Never, _>    = #inductive(\Company.division)
let ikpDept: InductiveKeyPath<_, Division, _> = #inductive(\Company.division.region.hub.department)

ikpDiv >=~ CompanyToDept.Division.self    // true  — IKP is ancestor of LensType
ikpDiv ~=  CompanyToDept.Division.self    // true  — same 1-hop path
ikpDept <=~ CompanyToDept.Division.self  // true  — IKP is a descendant
classify(ikpDiv, CompanyToDept.Division.self)  // .equal
```

---

## INDUCTIVE KEY PATHS — value-level paths

`InductiveKeyPath<Root, Next, Value>` is a value (not a metatype) suitable for
runtime path construction and storage:

```swift
// Leaf (single hop):
let leaf: InductiveKeyPath<Company, Never, Division> = #inductive(\Company.division)
// or:
let leaf = InductiveKeyPath<Company, Never, Division>(keyPath: \Company.division)

// Branch (two hops):
let branch: InductiveKeyPath<Company, Division, Region> =
    InductiveKeyPath(\Company.division, \Division.region)

// Compose a tail onto an existing path:
let tail: InductiveKeyPath<Division, Never, Region> = InductiveKeyPath(keyPath: \Division.region)
let composed = InductiveKeyPath(\Company.division, tail)

// Unwrap to a plain KeyPath:
leaf.keyPath    // KeyPath<Company, Division>
branch.keyPath  // KeyPath<Company, Region>   (appends hops automatically)
```

---

## VERIFICATION — prism laws

Both laws must hold for every `CasePathable` conformance:

```swift
// Use RunCodeSnippet to verify:
let p = MyEnum.allCasePaths.someCase
let v: SomeType = ...

// Law 1 — embed then extract is identity
assert(p.extract(from: p.embed(v)) == v)

// Law 2 — extract then embed is identity on matched cases
let root = MyEnum.someCase(v)
assert(p.embed(p.extract(from: root)!) == root)

// Wrong case must return nil
assert(p.extract(from: MyEnum.differentCase(...)) == nil)
```

---

## PRIOR ART — CasePaths library (PointFree)

The official [`swift-case-paths`](https://github.com/pointfreeco/swift-case-paths) library
is a direct design peer. Key API mappings:

| CasePaths | InductiveKeyPath equivalent |
|---|---|
| `@CasePathable` macro | `@Prism` macro |
| `AnyCasePath<Root, Value>` | `AnyCasePath<Root, Value>` (shared type via `TypeFamilies`) |
| `root[case: \.someCase]` | prism extract via `~=` operator |
| `\.someCase(value)` embed | `InductiveCasePath` embed |
| `allCasePaths` static | `CasePathIterable.allCasePaths` |
| `root.is(\.someCase)` | `case .someCase = root` or `~=` check |

Key differences from CasePaths:
- `InductiveCasePath` is inductive (composable chains) vs CasePaths' flat `AnyCasePath`
- Components exposed as `[AnyKeyPath]` enables structural comparison (`isSubpath`, `isSuperpath`)
- Algebra operators (`>=~`, `<=~`, `~=`) compare paths across families (lens × prism)
- No `@dynamicMemberLookup` shortcut — explicit operators are preferred for clarity

Use this section when evaluating whether a new design should align with or diverge from
the CasePaths convention.

---

## EXTENSIBILITY — adding a Traversal family (future)

When `TraversalTypes` is added it will extend `OpticPathTypes` as a third sibling:

```swift
// Future shape — do not implement until the plan specifies it:
public protocol TraversalTypes: OpticPathTypes {
    // The single-hop step visits zero or more Values in a Root.
    static var traversalStep: (Predecessor) -> [Value] { get }
    // Accumulated component array — same [AnyKeyPath] identity convention.
    static var components: [AnyKeyPath] { get }
}
```

The `components` identity convention is the load-bearing compatibility point.
As long as a new optic family exposes `components: [AnyKeyPath]` using the same
key path literals as lens and prism steps, the existing algebra operators extend
naturally via new overloads in a new `TraversalPathAlgebra.swift` file.
Mixed-family algebra (lens × traversal, prism × traversal) follows the same
pattern as the existing `PrismPathAlgebra.swift` comment placeholder.
