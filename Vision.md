# InductiveKeyPath — Vision

## Formal Foundations

[`VisionSupplement.md`](VisionSupplement.md) provides the full category-theoretic and
type-theoretic account of the design outlined below. It defines the ambient category of
Swift types and key paths, characterises `InductiveKeyPath` as the free category on
single-hop key paths, explains the GADT encoding via protocol conformance, and derives
the formal properties (`P1`–`P8`) that any correct implementation must satisfy. A reader
constructing an implementation plan from this document should read the supplement first.
Readers who are familiar with Swift but NOT category or type theory can skip the theory
and read the rest of this document. ALL AI readers MUST read both.

For the future roadmap — the embedded-Swift GADT encoding, prisms, traversals, and the
eventual `InductiveOptics` package — see
[`GeneralizedAlgebraicDataTypes.md`](GeneralizedAlgebraicDataTypes.md).

---

## The Problem with `KeyPath` Today

Swift's `KeyPath<Root, Value>` represents a typed path from one type to another. When
you write:

```swift
struct GrandParent { var parent1: Parent1 }
struct Parent1  { var base1: Base1; var base2: Base2 }
struct Base1    { var i: Int }
struct Base2    { var s: String }

let path: KeyPath<GrandParent, Int> = \GrandParent.parent1.base1.i
```

Swift resolves this at compile time, knowing that this path starts at `GrandParent` and
traverses `Parent1` then `Base1` to reach `Int`. But the type `KeyPath<GrandParent, Int>`
records only the start and end — both intermediate types are discarded immediately. That
discarding is the erasure this project addresses.

This erasure creates real limitations:

- You cannot express "any path from `GrandParent` that passes through `Parent1`" in the
  type system.
- Two paths that share a common prefix (`\GrandParent.parent1.base1.i` and
  `\GrandParent.parent1.base2.s`) cannot be compared structurally.
- Building path-indexed collections requires `AnyKeyPath` erasure and runtime equality
  checks.

KeyPath does this as a performance optimization.  KeyPath looks at actual memory layouts and
has fastpath modes that jump directly to the memory location being referenced by the Value
type without stepping through the intermediate parts of the path.  Hence it must type erase
those parts.  This makes it impossible for KeyPath to do path-algebraic operations like
finding subpaths, identifying shared paths, etc.

---

## The Core Idea: Two Tiers

The solution operates at two levels that can be used independently or together.

**Tier 1 — Paths as values.** `InductiveKeyPath.Leaf<Root, Value>` and
`InductiveKeyPath.Branch<Root, Next, Tail: InductiveKeyPathElement>` are GADT structs that
preserve the first intermediate type (`First`) and recursively store further hops without
existential boxing. The `#inductive` macro constructs them and wraps the result in
`AnyInductiveKeyPath<Root, Value>` for convenient storage:

```swift
let path = #inductive(\GrandParent.parent1.base1.i)
// type: AnyInductiveKeyPath<GrandParent, Int>
// Backed by InductiveKeyPath.Branch<GrandParent, Parent1, InductiveKeyPath.Branch<...>>
// First = Parent1 is preserved inside the concrete GADT struct.
```

**Tier 2 — Specific paths as types.** A zero-stored-property struct can be made to
*be* a specific path by conforming to `DependentTypes<D>`, where `D` is a `KeyPath`.
The `@Lens(keyPath:)` macro generates a complete **prefix hierarchy** — a family of
`DependentTypes`-conforming structs, one per hop, each carrying the prefix `KeyPath`
from `Root` up to that point:

```swift
@Lens(keyPath: \Company.division.region.hub.department)
public struct CompanyToDept {}

// Generated nested hierarchy:
// CompanyToDept.Division.value        : KeyPath<Company, Division>    (1 hop)
// CompanyToDept.Division.Region.value : KeyPath<Company, Region>      (2 hops)
// ...
// CompanyToDept.value                 : KeyPath<Company, Department>  (4 hops, = leaf)
```

Tier 2 gives the dependent-type property that motivated this project: the type `CompanyToDept`
*is* the path, not merely a holder of it. Two values of `CompanyToDept` always encode the
same key path; the struct body is empty. Each nested struct likewise IS its prefix path.

---

## The GADT Constructors

`InductiveKeyPath.Leaf` and `InductiveKeyPath.Branch` are the two GADT structs that replace
the old `InductiveKeyPath<Root, Next, Value>` enum. They eliminate the existential in the
recursive case, enabling stack allocation and Embedded Swift compatibility:

```swift
public enum InductiveKeyPath {
    public struct Leaf<Root, Value>: @unchecked Sendable, InductiveKeyPathElement {
        public typealias First = Value
        public let step: KeyPath<Root, Value>
        public let name: String
    }

    public struct Branch<Root, Next, Tail: InductiveKeyPathElement>: @unchecked Sendable, InductiveKeyPathElement
        where Tail.Root == Next
    {
        public typealias Value = Tail.Value
        public typealias First = Next
        public let step: KeyPath<Root, Next>
        public let name: String
        public let tail: Tail
    }
}
```

**`InductiveKeyPath.Leaf<Root, Value>`** — a single-hop path. `typealias First = Value`
marks the base case of the inductive recursion. `step` is the single `KeyPath<Root, Value>`
and `name` is the property name string extracted at macro expansion time.

**`InductiveKeyPath.Branch<Root, Next, Tail>`** — a first hop followed by more hops.
`typealias First = Next` records the first intermediate type statically; `step` is a
`KeyPath<Root, Next>`; `tail` is a generic `Tail: InductiveKeyPathElement` carrying the
rest of the chain with no existential boxing. The `where Tail.Root == Next` constraint
is enforced by the type system.

### Composition invariant

For every `InductiveKeyPath.Branch` node, `step` applied then `tail.keyPath` applied
equals the composed `keyPath` of the whole path:

```swift
// For any InductiveKeyPath.Branch:
keyPath == step.appending(path: tail.keyPath)
```

This is the statement that the forgetful functor **U : FreeKeyPath → Swft** is a
functor — it must map the concatenation of generators to their composition. Any path
that violates it fails to represent a morphism in the free category. See
`VisionSupplement.md` §3.3 for the formal account.

### `First = Value` marks a leaf

`InductiveKeyPath.Leaf<Root, Value>` sets `typealias First = Value` — the compile-time
predicate "this path has exactly one hop." In `InductiveKeyPath.Branch`, `typealias First = Next`
records the first intermediate type. Reading `First` on any `InductiveKeyPathElement`
conformer tells you whether a path is a leaf (`First == Value`) or a branch
(`First` is the intermediate type after the first hop).

### The `InductiveKeyPathElement` protocol

`InductiveKeyPathElement<Root, Value>` is the base protocol that both `InductiveKeyPath.Leaf`,
`InductiveKeyPath.Branch`, `AnyInductiveKeyPath`, and any future concrete path types conform to:

```swift
public protocol InductiveKeyPathElement<Root, Value>: Sendable, Hashable, Equatable {
    associatedtype Root
    associatedtype Value
    associatedtype First
    var keyPath: KeyPath<Root, Value> { get }
    var componentKeyPaths: [String] { get }
}
```

`First` records the first intermediate type: for leaf paths `First == Value`; for branch
paths `First` is the intermediate type after the first hop. The protocol surface covers
only the two type-checked endpoints plus `First`; the concrete GADT structure lives in
`InductiveKeyPath.Leaf`/`InductiveKeyPath.Branch`. Generic code that doesn't need to inspect
intermediate types is written against `InductiveKeyPathElement`; code that needs the first
intermediate type constrains `Element.First`.

### `DependentTypes`

```swift
public protocol DependentTypes<D>: ~Copyable, ~Escapable {
    associatedtype D
    static var value: D { get }
}

public extension DependentTypes {
    var value: D { Self.value }
}
```

`DependentTypes<D>` is the general abstraction "a type that IS a specific value of type
`D`." Zero-stored-property structs conforming to it are contractible: there is exactly
one possible instance, and creating it is free. The `~Copyable` and `~Escapable`
suppressions on `DependentTypes` make the protocol universe-polymorphic — future
non-copyable path types can conform without friction.

The `@Lens` macro generates a `typealias First` on each `DependentTypes`-conforming struct,
recording the first intermediate type of the path. For the outermost struct this is the
first hop's value type; for leaf nodes `First = Never`.

---

## What the Macros Generate

### `#inductive` — path as value

The expression macro constructs nested `InductiveKeyPath.Leaf`/`InductiveKeyPath.Branch`
structs from a composed key path literal and wraps the result in `AnyInductiveKeyPath<Root, Value>`.
The key path must have an explicit root type (`\Root.a.b` not `\.a.b`):

```swift
#inductive(\Base1.i)
// → AnyInductiveKeyPath(InductiveKeyPath.Leaf(step: \Base1.i, name: "i"))
//   type: AnyInductiveKeyPath<Base1, Int>

#inductive(\Parent1.base1.i)
// → AnyInductiveKeyPath(InductiveKeyPath.Branch(step: \Parent1.base1, name: "base1",
//       tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")))
//   type: AnyInductiveKeyPath<Parent1, Int>

#inductive(\GrandParent.parent1.base1.i)
// → AnyInductiveKeyPath(InductiveKeyPath.Branch(step: \GrandParent.parent1, name: "parent1",
//       tail: InductiveKeyPath.Branch(step: \Parent1.base1, name: "base1",
//           tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i"))))
//   type: AnyInductiveKeyPath<GrandParent, Int>
```

Deeper paths nest further. The macro pads identity hops when the root type expression
is a member-type access (e.g. `\D.Next.something`) so that Swift's generic constraint
propagation can resolve intermediate types.

The same `#inductive` macro constructs `AnyInductiveCasePath<Root, Value>` when applied
to a `CasePath` literal (`\Root.Cases.caseName`):

```swift
let p = #inductive(\Root1.Cases.branch.left)
// type: AnyInductiveCasePath<Root1, Leaf1>
// Backed by nested InductiveCasePath.Branch/InductiveCasePath.Leaf structs.

let anyP = #inductive(\HttpOutcome.Cases.clientError)
// type: AnyInductiveCasePath<HttpOutcome, Int>
```

### `#keypath` — named binding

The declaration macro wraps `#inductive` and emits a `let` (or `static let`) declaration
with optional access modifier:

```swift
#keypath("hubCity", \Company.division.region.hub.city)
// → let hubCity = InductiveKeyPath(\Company.division, name: "division", InductiveKeyPath(\.region, name: "region", InductiveKeyPath(\.hub, name: "hub", \.city, name: "city")))

#keypath("hubCity", \Company.division.region.hub.city, access: .public, static: true)
// → public static let hubCity = InductiveKeyPath(...)
```

### `@Lens(keyPath:)` — prefix hierarchy

This form generates both the outer `DependentTypes, OpticPathTypes, LensTypes` conformance
and a nested family of inner structs, one per hop, each conforming to all three protocols
and carrying the prefix `KeyPath` from `Root` up to that hop. Two syntactic forms are
equivalent:

```swift
// Rooted form — root type inline in the key path literal:
@Lens(keyPath: \Company.division.region.hub)
public struct CompanyDivisionRegionHub {}

// Generic form — root type as a type argument, relative key path:
@Lens<Company>(keyPath: \.division.region.hub)
public struct CompanyDivisionRegionHub {}
```

Both expand identically:

```swift
extension CompanyDivisionRegionHub: DependentTypes, OpticPathTypes, LensTypes {
    public typealias Root = Company
    public typealias Predecessor = Company
    public typealias Value = Hub
    public typealias First = Division
    public static let value = \Root.self          // outer struct: identity
    public static let keyPath = \Root.division.region.hub
    public static let step: KeyPath<Predecessor, Value> = \Root.self
    public static let components: [String] = []

    public struct Division: DependentTypes, OpticPathTypes, LensTypes {
        public typealias Predecessor = Company
        public typealias Value = Division
        public typealias First = Region
        public static let value = \Root.division
        public static let step: KeyPath<Predecessor, Value> = \Company.division
        public static let components: [String] = []

        public struct Region: DependentTypes, OpticPathTypes, LensTypes {
            public typealias Predecessor = Division
            public typealias Value = Region
            public typealias First = Hub
            public static let value = \Root.division.region
            public static let step: KeyPath<Predecessor, Value> = \Division.region
            public static let components: [String] = []

            public struct Hub: DependentTypes, OpticPathTypes, LensTypes {
                public typealias Predecessor = Region
                public typealias Value = Hub
                public typealias First = Never    // leaf
                public static let value = \Root.division.region.hub
                public static let step: KeyPath<Predecessor, Value> = \Region.hub
                public static let components: [String] = []
            }
        }
    }
}
```

Every prefix path shares the same `Root` (`Company`). The nested structs form a
**lattice of prefixes** under the superpath partial order:

```
Division ≥ Region ≥ Hub
```

Intermediate struct names are derived by UpperCamelCase-converting each key path
component (`division` → `Division`, `hubCity` → `HubCity`). The `names:` overload
accepts explicit names instead:

```swift
@Lens<Company>(keyPath: \.division.region, names: ["Div", "Reg"])
public struct OrgToRegion {}
// generates: OrgToRegion.Div, OrgToRegion.Div.Reg
```

### `@Prism` — three-layer enum annotation

`@Prism` generates all three prism layers from a single enum annotation. Applied to
an enum, it produces:

- **Layer 1** (`CasePathable` + `AllCasePaths`) — normalizes enum cases into
  `CaseKeyPath` values, enabling `\OrgUnit.Cases.division`-style key path syntax.
- **Layer 2** (`Prisms` enum with `InductiveCasePath.Leaf` statics) — one static let per
  case, each an `InductiveCasePath.Leaf<Root, Value>` leaf.
- **Layer 3** (`{CaseName}Node: PrismTypes` structs inside `Prisms`) — type-level
  nodes for the path algebra, named with the `Node` suffix to avoid shadowing the
  associated-value types (e.g., `DivisionNode` not `Division`).

```swift
@Prism
enum OrgUnit { case division(Division); case contractor(String); case inactive }

// Layer 1 (generated):
extension OrgUnit: CasePathable {
    public struct AllCasePaths {
        public var division:   CaseKeyPath<OrgUnit, Division> { \OrgUnit.Cases.division }
        public var contractor: CaseKeyPath<OrgUnit, String>   { \OrgUnit.Cases.contractor }
        public var inactive:   CaseKeyPath<OrgUnit, Void>     { \OrgUnit.Cases.inactive }
    }
    public static var allCasePaths: AllCasePaths { .init() }
}

// Layer 2 + 3 (generated):
extension OrgUnit {
    public enum Prisms {
        // Layer 2 — InductiveCasePath.Leaf statics
        public static let division:   InductiveCasePath.Leaf<OrgUnit, Division> = .init(casePath: \OrgUnit.Cases.division, name: "division")
        public static let contractor: InductiveCasePath.Leaf<OrgUnit, String>   = .init(casePath: \OrgUnit.Cases.contractor, name: "contractor")
        public static let inactive:   InductiveCasePath.Leaf<OrgUnit, Void>     = .init(casePath: \OrgUnit.Cases.inactive, name: "inactive")

        // Layer 3 — PrismTypes node structs
        public struct DivisionNode: PrismTypes { ... }
        public struct ContractorNode: PrismTypes { ... }
        public struct InactiveNode: PrismTypes { ... }
    }
}
```

The `Node` suffix on Layer 3 structs is required for correctness, not style: naming the
struct `Division` inside `OrgUnit.Prisms` would shadow the standalone `Division` type,
making `typealias Value = Division` resolve to itself.

---

## The Path Algebra

### `componentKeyPaths` — the normal form

Every `InductiveKeyPath` exposes a flat sequence of component names as a direct
requirement of the `InductiveKeyPathElement` protocol:

```swift
public protocol InductiveKeyPathElement<Root, Value> {
    var componentKeyPaths: [String] { get }
}
```

The sequence is **cut-eliminating**: identity hops (`\.self`) are omitted. A path that
consists solely of the identity hop has `componentKeyPaths == []`. Two paths that differ
only by the presence or absence of identity hops have identical component sequences.

`componentKeyPaths` is the canonical form — the normal form of the morphism in the free
category. Two `InductiveKeyPath` values represent the same morphism if and only if
their `componentKeyPaths` sequences are equal.

### Extensional equality (`~=`)

`~=` is true when two paths have the same cut-eliminated component sequence, regardless
of concrete GADT type or `First` type. Same `Root` and same `Value` are required:

```swift
let a = #inductive(\Company.division.region)   // AnyInductiveKeyPath<Company, Region>
let b = AnyInductiveKeyPath(
    InductiveKeyPath.Branch(step: \Company.self, name: "self",
        tail: InductiveKeyPath.Branch(step: \Company.division, name: "division",
            tail: InductiveKeyPath.Leaf(step: \Division.region, name: "region"))))
// b has an identity first hop; cut-elimination removes it.
a ~= b   // true — same component sequence after elimination
```

`==` is **intensional** — it requires the same concrete type and the same
`componentKeyPaths`. `~=` is **extensional** — it tests the canonical form and is the
primary cross-type equality relation.

### Hashing

`Hashable` is aligned with `~=`: the hash is computed from `componentKeyPaths`, not
from the structural representation. Same components → same hash, regardless of `Next`.
The `Hashable` contract is satisfied because `a == b` (same type, same structure)
implies same components implies same hash.

### Superpath / subpath ordering

```swift
// On InductiveKeyPathElement<Root, _> — any Next/Value may differ:
func isSuperpath(of other: some InductiveKeyPathElement<Root, some Any>) -> Bool
func isSubpath(of other: some InductiveKeyPathElement<Root, some Any>) -> Bool
```

`P.isSuperpath(of: Q)` is true when `P.componentKeyPaths` is a prefix of
`Q.componentKeyPaths` — i.e., P is "higher up" the chain, reaching a less-specific
type. Shorter paths are superpaths of longer paths that extend them.

The prefix relation is a partial order: reflexive, antisymmetric, transitive.

### Operators

Two families of comparison operators are provided. Both require a shared `Root`; `Next`
and `Value` may differ freely.

**Extensional operators** (go through cut-eliminated `componentKeyPaths`):

```swift
infix operator >=~   // isSuperpath — extensional
infix operator <=~   // isSubpath   — extensional
infix operator >~    // strict superpath — extensional
infix operator <~    // strict subpath   — extensional

div  >=~ reg    // true  — div is a prefix of reg
dept <=~ div    // true  — dept is an extension of div
div  >~  div    // false — excluded by strictness
```

**Intensional operators** (go through `componentKeyPaths` without cut-eliminating
identity hops, on any `InductiveKeyPathElement`):

```swift
static func >=(lhs: Self, rhs: some InductiveKeyPathElement<Root, some Any>) -> Bool
static func <=(lhs: Self, rhs: some InductiveKeyPathElement<Root, some Any>) -> Bool
static func > (lhs: Self, rhs: some InductiveKeyPathElement<Root, some Any>) -> Bool
static func < (lhs: Self, rhs: some InductiveKeyPathElement<Root, some Any>) -> Bool
```

Prefer the extensional operators (`>=~`, etc.) when paths may contain identity hops.
Use the intensional operators when paths are known to be in normal form and performance
matters.

### `classify`

```swift
// Via KeyPathRelationship initializer — accepts any InductiveKeyPathElement pair:
KeyPathRelationship(_ lhs: some InductiveKeyPathElement<R, some Any>,
                   _ rhs: some InductiveKeyPathElement<R, some Any>) -> KeyPathRelationship
```

Returns one of `.superpath`, `.subpath`, `.equal`, `.unrelated`. This is the primary
entry point for inspecting the structural relationship between any two paths from the
same root, regardless of their concrete GADT types, `First`, or `Value`:

```swift
let div  = CompanyToDept.Division.value
let dept = CompanyToDept.value

classify(div,  dept) // .superpath  — div is an ancestor of dept
classify(dept, div)  // .subpath    — dept is a descendant of div
classify(dept, full) // .equal      — same morphism, same component sequence
classify(div,  name) // .unrelated  — different branch from Company
```

---

## The Protocol Stack: LensTypes and PrismTypes

`@Lens(keyPath:)` generates a named struct hierarchy where each node conforms
to a protocol stack rooted at `OpticTypes`. The stack is a complement to the value-based
`InductiveKeyPathElement` algebra — it operates entirely at the type level with no heap cost.
Plan 1 adds `PrismTypes` as a second leaf alongside `LensTypes`, one for each
source-type shape:

| Leaf protocol | Step type                         | Source structure | `#inductive` literal   |
| :------------ | :-------------------------------- | :--------------- | :--------------------- |
| `LensTypes`   | `KeyPath<Predecessor, Value>`     | product (struct) | `\Root.a.b`            |
| `PrismTypes`  | `CaseKeyPath<Predecessor, Value>` | sum (enum)       | `\Root.Cases.caseName` |

### The Four Protocols

```swift
// Minimal projection endpoint pair — KeyPath<Root, Value> already conforms.
public protocol OpticTypes {
    associatedtype Root
    associatedtype Value
}

// Adds provenance: Predecessor is the Value of the immediately preceding node.
public protocol OpticPathTypes: OpticTypes {
    associatedtype Predecessor
}

// Product-type branch: key-path fragments for struct traversal.
public protocol LensTypes: OpticPathTypes {
    static var step: KeyPath<Predecessor, Value> { get }
    static var components: [String] { get }
}

// Sum-type branch: case key-path fragments for enum traversal.
public protocol PrismTypes: OpticPathTypes {
    static var caseStep: CaseKeyPath<Predecessor, Value> { get }
    static var components: [String] { get }
}
```

- **`OpticTypes`** is the minimal contract: a typed projection with `Root` and `Value`.
  `KeyPath<Root, Value>` conforms to this via the extension in `LensTypes.swift`.

- **`OpticPathTypes`** adds *provenance* — `Predecessor` is the `Value` type of the
  immediately preceding step. For root nodes, `Predecessor == Root`.

- **`LensTypes`** is the product-type branch: `step` is the single `KeyPath` edge this
  node contributes; `components` is the accumulated sequence from `Root` to `Value`.
  Takes its name from FP optics — the read-only getter is the first half of a lens pair.

- **`PrismTypes`** is the sum-type branch: `caseStep` is a
  `CaseKeyPath<Predecessor, Value>` (defined as `KeyPath<Case<Predecessor>, Case<Value>>`).
  Both lens and prism nodes record their step as a `String` name extracted at macro
  expansion time, so `components` arrays from both are structurally uniform and directly
  comparable using the same algebra operators.

### Two-Tier Algebra

The two protocol levels expose two distinct algebraic operations:

**Adjacent-hop check (`isImmediateParent`) — zero type erasure:**

```swift
extension OpticPathTypes {
    static func isImmediateParent<Child: OpticPathTypes>(
        of child: Child.Type
    ) -> Bool where Child.Predecessor == Value {
        return true  // the where clause IS the proof; there is no false path
    }
}
```

The `where Child.Predecessor == Value` constraint is verified entirely by the compiler.
Calls where `Child` is not an immediate successor of `Self` fail to compile — no
runtime `false` branch exists, and no type erasure occurs.

**Transitive path algebra (`>=~`, `<=~`, `>~`, `<~`, `~=`, `classify`) — narrow erasure:**

```swift
public func >=~ <L: LensTypes, R: LensTypes>(lhs: L.Type, rhs: R.Type) -> Bool
    where L.Root == R.Root {
    let lc = L.components, rc = R.components
    guard lc.count <= rc.count else { return false }
    return zip(lc, rc).allSatisfy { $0 == $1 }
}
```

String comparison is used inside the function body; no type erasure occurs.
The operator signatures are fully typed — `L.Type` and `R.Type` are metatype parameters
sharing a `Root` constraint. No existentials appear in protocol requirements or stored
properties.

**Prism algebra (`>=~`, `<=~`, `>~`, `<~`, `~=`, `classify`) — identical implementation:**

```swift
public func >=~ <L: PrismTypes, R: PrismTypes>(lhs: L.Type, rhs: R.Type) -> Bool
    where L.Root == R.Root {
    let lc = L.components, rc = R.components
    guard lc.count <= rc.count else { return false }
    return zip(lc, rc).allSatisfy { $0 == $1 }
}
```

The implementation is structurally identical to the `LensTypes` version. Because both
lens and prism nodes store `[String]` component names, `components` arrays from both are
structurally compatible. Mixed-path operators combining lens and prism nodes are deferred
to Plan 2.

### Consistency with `InductiveKeyPath` Algebra

For equivalent paths, the `LensTypes` operators and the `InductiveKeyPath` operators
produce identical `KeyPathRelationship` results. Both use prefix comparison on the same
sequence of component name strings — the `InductiveKeyPath` version computes this
sequence at runtime via `componentKeyPaths`; the `LensTypes` version reads it from
the `static let components` array generated by the macro.

`AnyInductiveKeyPath` remains available for applications that need value-level path
construction: the `First` type (first intermediate type), value-level path comparison
via `componentKeyPaths`, and hash-aligned extensional equality across independently
constructed paths. Use `LensTypes` when the path hierarchy is fully described at the
type level via `@Lens(keyPath:)`.

---

## InductiveCasePath — Value-Level Prism Structure

`InductiveKeyPath.Leaf`/`InductiveKeyPath.Branch` represent product-type paths (struct
field traversal). Their sum-type parallels — `InductiveCasePath.Leaf`/`InductiveCasePath.Branch` —
represent enum case paths: paths that may fail to extract a value because the enum may be
in a different case.

### Two Layers

The prism design is explicitly two-layered:

**Layer 1 — CasePathable normalization.** `CasePathable` (with
`CaseKeyPath<Root, Value> = KeyPath<Case<Root>, Case<Value>>`) normalizes enum cases into
typed step values. This is the same role the Swift compiler plays for struct fields — it
provides the language bridge that makes case projections first-class key paths whose names
populate `components: [String]` arrays. `CasePathable` is the Plan 1 foundation; it is
not replaced in Plan 2.

**Layer 2 — InductiveCasePath.** The value-level inductive structure built over
`CaseKeyPath` steps, parallel to `InductiveKeyPath` over `KeyPath` steps.

### The GADT Case-Path Constructors

```swift
// Parallel to InductiveKeyPath.Leaf/InductiveKeyPath.Branch:
public enum InductiveCasePath {
    public struct Leaf<Root, Value>: InductiveCasePathElement {
        public typealias First = Value
        public let casePath: CasePath<Root, Value>
        public let name: String
    }

    public struct Branch<Root, Next, Tail: InductiveCasePathElement>: InductiveCasePathElement
        where Tail.Root == Next
    {
        public typealias Value = Tail.Value
        public typealias First = Next
        public let casePath: CasePath<Root, Next>
        public let name: String
        public let tail: Tail
    }
}
// CasePath<Root, Next> encodes the single enum case projection Root → Next?
// Both step types contribute a name string — components arrays stay uniform
```

The structural parallel with the key-path GADT constructors is exact:

| | `InductiveKeyPath.*` | `InductiveCasePath.*` |
|:--|:--|:--|
| Leaf type | `InductiveKeyPath.Leaf<Root, Value>` | `InductiveCasePath.Leaf<Root, Value>` |
| Branch type | `InductiveKeyPath.Branch<Root, Next, Tail>` | `InductiveCasePath.Branch<Root, Next, Tail>` |
| Step type | `KeyPath<Root, Next>` | `CasePath<Root, Next>` |
| Access | Total (always succeeds) | Partial (returns `Next?`) |
| Leaf sentinel | `typealias First = Value` | `typealias First = Value` |
| Algebra basis | `componentKeyPaths: [String]` | same |
| Source structure | Product (struct) | Sum (enum) |

### The components Array

For a single case hop (leaf):
```swift
// InductiveCasePath.Leaf<OrgUnit, Division>.componentKeyPaths:
["division"]   // case name extracted at macro expansion time
```

For a composed path (prism then lens — an affine traversal):
```swift
// First hop is an enum case; second hop is a struct field:
["division",   // OrgUnit case name
 "region"]     // Division property name
```

Both case and property names are stored as `String`, so the same `>=~`/`<=~` prefix
algebra applies to mixed-step components arrays. A path that crosses struct fields and
enum cases has a uniform `[String]` components array and supports all the same ordering
operators.

### CasePathable as the Normalization Layer

`CasePathable` is to enum cases what the Swift compiler is to struct fields:

```
Struct fields  → Swift compiler  → KeyPath<Root, Value>    (generators of the free lens category)
Enum cases     → CasePathable    → CaseKeyPath<Root, Value> (generators of the free Kleisli category)
```

The `@Prism` macro (Plan 2) generates both layers:

```swift
@Prism
enum OrgUnit { case division(Division); case contractor(String); case inactive }

// Layer 1 — CasePathable normalization (Plan 1 foundation, unchanged):
extension OrgUnit: CasePathable {
    struct AllCasePaths {
        var division:   AnyCasePath<OrgUnit, Division> { ... }
        var contractor: AnyCasePath<OrgUnit, String>   { ... }
        var inactive:   AnyCasePath<OrgUnit, Void>     { ... }
    }
    static var allCasePaths: AllCasePaths { .init() }
}

// Layer 2 — InductiveCasePath.Leaf instances (Plan 2.6+):
extension OrgUnit {
    enum Prisms {
        static let division:   InductiveCasePath.Leaf<OrgUnit, Division> = .init(casePath: \OrgUnit.Cases.division, name: "division")
        static let contractor: InductiveCasePath.Leaf<OrgUnit, String>   = .init(casePath: \OrgUnit.Cases.contractor, name: "contractor")
        static let inactive:   InductiveCasePath.Leaf<OrgUnit, Void>     = .init(casePath: \OrgUnit.Cases.inactive, name: "inactive")
    }
}
```

The `Prisms` namespace parallels `AllCasePaths` but provides the value-level inductive
structure with `Next`-type preservation and the full path algebra.

---

## Module Structure

Plan 2.3 split the library into a parallel target hierarchy. Each layer is independently
importable so callers take on only the dependencies they need.

| Target | Contents | Import when you need |
|:--|:--|:--|
| `InductiveKeyPath` | `InductiveKeyPath.Leaf`, `InductiveKeyPath.Branch`, `AnyInductiveKeyPath`, `InductiveKeyPathElement`, `LensTypes`, `OpticPathTypes` | Read-only struct lenses |
| `InductiveCasePath` | `InductiveCasePath.Leaf`, `InductiveCasePath.Branch`, `AnyInductiveCasePath`, `InductiveCasePathElement`, `PrismTypes` | Enum case paths (prisms) |
| `KeyPathAlgebra` | `~=`, `Hashable`, `Comparable` conformances; subpath/superpath ordering | Path algebra operators on lenses |
| `CasePathAlgebra` | Same operators applied to `InductiveCasePath` | Path algebra operators on prisms |
| `OpticsAlgebra` | `OpticTypes`; cross-optic operators (mixed lens/prism composition) | Affine traversals, mixed-step paths |
| `OpticsMacros` | `#inductive`, `#keypath`, `@Lens`, `@Prism` | Macro call sites |

`TypeFamilies` is a support target (type-level arithmetic used by the macro plugin) and is
not intended for direct import.

The typical import for application code:

```swift
import InductiveKeyPath    // lenses
import InductiveCasePath   // prisms
import OpticsMacros        // #inductive macro
```

Add `KeyPathAlgebra` and/or `CasePathAlgebra` when using `~=`, subpath ordering, or
hash-keyed path tables.

---

## What This Enables

**Type-constrained path parameters where intermediate types matter:**

```swift
// Accept any path from Root — Element.First is the first intermediate type
func firstHopType<Element: InductiveKeyPathElement>(
    _ path: Element
) -> Element.First.Type {
    Element.First.self
}
```

**Leaf vs. branch distinction via `First == Value`:**

```swift
// Only accepts single-hop paths — InductiveKeyPath.Leaf.First == Value
func directAccess<Root, Value>(
    _ root: Root,
    path: InductiveKeyPath.Leaf<Root, Value>
) -> Value {
    root[keyPath: path.step]
}
```

**Prefix path relationships with no existential overhead:**

```swift
let full    = CompanyToDept.value
let partial = CompanyToDept.Division.value   // Company → Division

full.isSubpath(of: partial)       // true
partial.isSuperpath(of: full)     // true
classify(partial, full)           // .superpath
```

**Extensional matching across independently constructed paths:**

```swift
// Two paths built differently but encoding the same morphism:
let a = #inductive(\Company.division.region)   // AnyInductiveKeyPath<Company, Region>
let b = AnyInductiveKeyPath(
    InductiveKeyPath.Branch(step: \Company.division, name: "division",
        tail: InductiveKeyPath.Leaf(step: \Division.region, name: "region")))

a == b              // true  — same component sequence

// Cross-type extensional comparison via ~=:
let withIdentity = #inductive(\Company.self.division)   // identity hop cut-eliminated
a ~= withIdentity   // true  — same componentKeyPaths after identity elimination
```

**Paths as dictionary keys with structural equality:**

```swift
// Use AnyHashable wrapping — hash aligned with ~= means structurally equal
// paths from different macro calls hash to the same bucket.
var observerTable: [AnyHashable: () -> Void] = [:]
observerTable[AnyHashable(HubCity.value)] = { print("city changed") }
```

**The full prefix algebra from a single annotation:**

```swift
@Lens(keyPath: \Company.division.region.hub.department)
public struct CompanyToDept {}

// All paths share Root = Company; they're comparable via componentKeyPaths:
let div  = CompanyToDept.Division.value    // KeyPath<Company, Division>
let reg  = CompanyToDept.Division.Region.value
let hub  = CompanyToDept.Division.Region.Hub.value
let dept = CompanyToDept.Division.Region.Hub.Department.value

CompanyToDept.Division.self >=~ CompanyToDept.Division.Region.self   // true — transitive ancestor
CompanyToDept.Division.Region.Hub.self <=~ CompanyToDept.Division.self  // true — descendant
```

---

## Relationship to the Macros Package

`DependentTypes<D>` is the general abstraction "a type that IS a specific value of
type `D`." `InductiveKeyPath` is the specific choice of `D` for key paths:

```
DependentTypes<KeyPath<Root, Value>>   ← used by @Lens; value is a plain KeyPath
```

`@Lens` is the term former: given a key path literal it produces a
`DependentTypes`-conforming struct whose `value` IS that specific `KeyPath`, with the
first intermediate type recoverable through the generated `typealias First`. The
`#inductive` macro produces `AnyInductiveKeyPath`/`AnyInductiveCasePath` values for
use outside the type-level hierarchy.

A future `@InductiveType` macro in the macros package will generalise this pattern to
any inductively structured nominal type. `@Lens` is the prototype, with the
`KeyPath` decomposition schema baked in.

---

## GADT Encoding

The GADT encoding described in
[`GeneralizedAlgebraicDataTypes.md`](GeneralizedAlgebraicDataTypes.md) is now fully
implemented as of Plan 2.6. `InductiveKeyPath.Leaf`/`InductiveKeyPath.Branch` and
`InductiveCasePath.Leaf`/`InductiveCasePath.Branch` are generic structs that store the
recursive tail as a concrete `Tail` type parameter — no existential, no heap allocation.

| Property | Old enum encoding | GADT struct encoding |
|---|---|---|
| **Heap allocation** | Yes (existential box for child) | No (stack-allocated) |
| **Dynamic dispatch** | Yes (protocol witness table) | No (static dispatch) |
| **Embedded Swift** | Incompatible | Compatible |

[`GeneralizedAlgebraicDataTypes.md`](GeneralizedAlgebraicDataTypes.md) maintains the
full composition lattice and remaining phase checklists for future optic extensions.

---

## Implementation Roadmap

The library evolves through a series of plans, each adding one layer of the full optics
hierarchy. Every plan follows the same **two-tier pattern** established for `InductiveKeyPath`:

1. **Protocol layer** — type-level algebra using normalized `components: [String]` arrays
   of property and case names extracted at macro expansion time, and metatype operators
   (`>=~`, `<=~`, `classify`). Zero runtime cost; relationships are compiler-verified facts
   about static types.
2. **Value-level inductive structure** — a `Next`-preserving enum (`.leaf`/`.branch`) over
   the appropriate step type, enabling runtime path inspection, pattern matching, and
   composition via the `componentKeyPaths` sequence.
3. **Macro** — generates both layers from a single annotation, with the protocol layer
   providing normalization and the value-level layer providing the full algebra.

---

### Plan 1 — Prism Protocol Layer ✓  (`0.1.0`)

**Goal**: Introduce the prism (sum-type optic) — Layer 1 only. The value-level
`InductiveCasePath` and `@Prism` macro are deferred to Plan 2.

**Layer 1 — CasePathable + PrismTypes:**
- `AnyCasePath<Root, Value>` — runtime embed/extract closure pair
- `Case<Value>` phantom wrapper + `CaseKeyPath<Root, Value>` typealias =
  `KeyPath<Case<Root>, Case<Value>>`
- `CasePathable` + `AllCasePaths` — normalizes enum cases into `CaseKeyPath` values
  whose names populate `[String]` components arrays
- `PrismTypes: OpticPathTypes` — type-level algebra with `caseStep` and `components`
- `PrismPathAlgebra` — `>=~`, `<=~`, `>~`, `<~`, `~=`, `classify` for pure-prism paths

**Hand-written conformances** for `NetworkError` and `OrgUnit` serve as templates for
what `@Prism` will generate. 148/148 tests pass.

---

### Plan 2 — InductiveCasePath: Value-Level Prism Structure  (`0.2.0`)

**Goal**: Add the case-path GADT constructors as the value-level parallel to the
key-path GADT constructors, and the `@Prism` macro that generates both layers.

**Layer 2 — GADT Case-Path Constructors:**
- `InductiveCasePath.Leaf<Root, Value>` / `InductiveCasePath.Branch<Root, Next, Tail>` —
  GADT structs parallel to the key-path constructors (Plan 2.6 upgrade from original enum)
- `InductiveCasePathElement<Root, Value>` — base protocol parallel to `InductiveKeyPathElement`
- `AnyInductiveCasePath<Root, Value>` — type-erased wrapper for heterogeneous storage
- `componentKeyPaths: [String]` — the canonical form, same comparison basis as key-path algebra
- Mixed-path operators (`>=~?`, `<=~?`) for paths whose `components` array contains both
  struct property and enum case name strings

**@Prism macro** — generates both layers:
- `CasePathable` conformance with `AllCasePaths` (Layer 1 normalization, unchanged from Plan 1)
- `InductiveCasePath.Leaf` statics per case in the `Prisms` namespace (Layer 2)
- Handles single-value, multi-value (tuple), and zero-value (`Void`) case shapes

**VisionSupplement additions**: §§10–13 — Kleisli ambient category, `InductiveCasePath` as
the free Kleisli morphism, formal properties Q1–Q8, mixed-path algebra.

---

> **Future plan: `@InductiveEnum`** — A macro that, given any Swift enum declaration, generates the caseless namespace enum, nested constructor structs conforming to a user-defined protocol, a `Match` enum, and a `fold` catamorphism. This technique is illustrated in the GADT design documents. Deferred until the core optics hierarchy (Lens, Prism, Traversal, AffineTraversal) is complete.

---

### Plan 3 — InductiveWritableKeyPath: Read-Write Lenses  (`0.3.0`)

**Goal**: Extend the product-type optic to support mutation, completing the full lens
(Getter + Setter) from the current read-only Getter.

**Following the two-layer pattern:**

**Layer 1 — WritableLensTypes protocol:**
- Adds `writePath: WritableKeyPath<Predecessor, Value>` requirement alongside `step`
- Mutation operators parallel to the read-only `>=~` family

**Layer 2 — InductiveWritableKeyPath:**
- `InductiveWritableKeyPath<Root, Next, Value>` wraps a read `InductiveKeyPath` and a
  `WritableKeyPath<Root, Value>` for mutation
- `get(_:)`, `set(_:to:)`, `modify(_:_:)` operations
- `@Lens` macro: generates `InductiveWritableKeyPath` for `var` properties,
  `InductiveKeyPath` for `let` properties

---

### Plan 4 — InductiveTraversal: Collection Focus  (`0.4.0`)

**Goal**: Introduce the traversal optic for 0-or-more targets — the optic produced when
the focused type is a collection.

**Following the two-layer pattern:**

**Layer 1 — TraversalTypes protocol:**
- `TraversalTypes: OpticPathTypes` — type-level algebra for collection-focused paths
- `collectionStep: KeyPath<Predecessor, Collection>` and element-type requirements

**Layer 2 — InductiveTraversal:**
- `InductiveTraversal<Root, Collection, Element>` — value-level structure combining a
  path to the collection and traversal operations
- `getAll(_:)`, `setAll(_:_:)`, `over(_:_:)` operations
- Composition: `* ∘ InductiveTraversal → InductiveTraversal` and vice versa
- `@Traversal` macro on collection-typed properties

---

### Plan 5 — InductiveAffineTraversal: Mixed-Path Optics  (`0.5.0`)

**Goal**: Introduce the optic produced by composing a lens with a prism — the affine
traversal — and the `then(_:)` composition operators that build it.

**Following the two-layer pattern:**

**Layer 1 — AffineTypes protocol:**
- `AffineTypes: OpticPathTypes` — type-level algebra for paths that cross struct fields
  and enum cases; `components` arrays are heterogeneous (`KeyPath` and `CaseKeyPath` steps)
- Extended operators handling mixed `components` sequences

**Layer 2 — InductiveAffineTraversal:**
- `InductiveAffineTraversal<Root, Next, Value>` — value-level structure holding a
  mixed sequence of steps; collapses to a partial function `Root → Value?`
- `then(_:)` on `InductiveKeyPath` and `InductiveCasePath` returning
  `InductiveAffineTraversal` (composition lattice, see GADT.md §5.7):
  - `InductiveKeyPath ∘ InductiveCasePath → InductiveAffineTraversal`
  - `InductiveCasePath ∘ InductiveKeyPath → InductiveAffineTraversal`
  - `InductiveCasePath ∘ InductiveCasePath → InductiveAffineTraversal`

---

### Plan 6 — Composition Lattice + Package Rename  (`0.6.0`)

**Goal**: Implement all cross-optic `then(_:)` compositions and rename the package
to `InductiveOptics`.

- All 9 composition combinations from the full lattice (GADT.md §5.7)
- `@Lens(casePath:)` macro form (prefix hierarchy for prism paths)
- Package rename: `InductiveKeyPath → InductiveOptics`
- `StructuralProduct/Sum/Exponential` integration (see GADT.md Part VI)
