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
existential boxing. The `#inductive` macro constructs them and returns the concrete GADT type:

```swift
let path = #inductive(\GrandParent.parent1.base1.i)
// type: InductiveKeyPath.Branch<GrandParent, Parent1, InductiveKeyPath.Branch<...>>
// First = Parent1 is preserved in the type parameters.
```

**Tier 2 — Specific paths as types.** A zero-stored-property struct can be made to
*be* a specific path by conforming to `DependentTypes<D>`, where `D` is the concrete
GADT type. The `@Lens(keyPath:)` macro generates a single `DependentTypes` conformance
whose `static let value` holds the nested `InductiveKeyPath.Branch`/`InductiveKeyPath.Leaf`
value:

```swift
@Lens(keyPath: \Company.division.region.hub)
public struct CompanyToHub {}

// Generated single extension:
// extension CompanyToHub: DependentTypes {
//     public static let value = InductiveKeyPath.Branch(
//         step: \Company.division, name: "division",
//         tail: InductiveKeyPath.Branch(
//             step: \Division.region, name: "region",
//             tail: InductiveKeyPath.Leaf(step: \Region.hub, name: "hub")
//         )
//     )
// }
// CompanyToHub.D == InductiveKeyPath.Branch<Company, Division, InductiveKeyPath.Branch<...>>
// CompanyToHub.value.keyPath == \Company.division.region.hub
```

Tier 2 gives the dependent-type property that motivated this project: the type `CompanyToHub`
*is* the path, not merely a holder of it. Two values of `CompanyToHub` always encode the
same GADT path value; the struct body is empty.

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

### GADT elimination: `match`, `fold`, and `accept`

Three complementary elimination forms are available:

- `match: InductiveKeyPath.Match` — a pure boolean discriminator (`enum Match { case leaf; case branch }`) for exhaustive `switch` without a `default` clause.
- `fold<R>(leaf:branch:(Self)->R)` — structural catamorphism; the `branch` arm receives concrete `Self`, not an existential. Non-escaping closures; no heap allocation.
- `fold<R>(leaf:branch:(any InductiveKeyPathElement<Root,Value>)->R)` — ergonomic catamorphism via `FoldVisitor`; use when the branch type is unknown at the call site.
- `accept<V: InductiveKeyPathVisitor>(_ visitor: inout V)` — allocation-free visitor dispatch via static monomorphization; the preferred form for Embedded Swift or performance-critical contexts.

### The `InductiveKeyPathElement` protocol

`InductiveKeyPathElement<Root, Value>` is the base protocol that both `InductiveKeyPath.Leaf`
and `InductiveKeyPath.Branch` conform to:

```swift
public protocol InductiveKeyPathElement<Root, Value>: Sendable, Hashable, Equatable {
    associatedtype Root
    associatedtype Value
    associatedtype First
    var keyPath: KeyPath<Root, Value> { get }
    var componentKeyPaths: [String] { get }
    var match: InductiveKeyPath.Match { get }
    func fold<R>(leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R, branch: (Self) -> R) -> R
    func accept<V: InductiveKeyPathVisitor>(_ visitor: inout V) -> V.Result
        where V.Root == Root, V.Value == Value
}
```

`First` records the first intermediate type: for leaf paths `First == Value`; for branch
paths `First` is the intermediate type after the first hop. `match` is a pure boolean
discriminator (`enum Match { case leaf; case branch }`) — no associated values, no heap.
`fold` and `accept` are the two elimination forms: `fold` with closures for ergonomic use,
`accept` with a typed visitor for allocation-free static dispatch.

Generic code that doesn't need to inspect intermediate types is written against
`InductiveKeyPathElement`; code that needs the first intermediate type constrains `Element.First`.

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
structs from a composed key path literal and returns the concrete GADT type.
The key path must have an explicit root type (`\Root.a.b` not `\.a.b`):

```swift
#inductive(\Base1.i)
// → InductiveKeyPath.Leaf(step: \Base1.i, name: "i")
//   type: any InductiveKeyPathElement<Base1, Int>
//   concrete: InductiveKeyPath.Leaf<Base1, Int>

#inductive(\Parent1.base1.i)
// → InductiveKeyPath.Branch(step: \Parent1.base1, name: "base1",
//       tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i"))
//   type: any InductiveKeyPathElement<Parent1, Int>
//   concrete: InductiveKeyPath.Branch<Parent1, Base1, InductiveKeyPath.Leaf<Base1, Int>>

#inductive(\GrandParent.parent1.base1.i)
// → InductiveKeyPath.Branch(step: \GrandParent.parent1, name: "parent1",
//       tail: InductiveKeyPath.Branch(step: \Parent1.base1, name: "base1",
//           tail: InductiveKeyPath.Leaf(step: \Base1.i, name: "i")))
```

Deeper paths nest further. The macro pads identity hops when the root type expression
is a member-type access (e.g. `\D.Next.something`) so that Swift's generic constraint
propagation can resolve intermediate types.

The same `#inductive` macro constructs concrete `InductiveCasePath` GADT structs when
applied to a `CasePath` literal (`\Root.Cases.caseName`):

```swift
let p = #inductive(\Root1.Cases.branch.left)
// type: any InductiveCasePathElement<Root1, Leaf1>
// concrete: InductiveCasePath.Branch<Root1, Branch1, InductiveCasePath.Leaf<Branch1, Leaf1>>

let anyP = #inductive(\HttpOutcome.Cases.clientError)
// type: any InductiveCasePathElement<HttpOutcome, Int>
// concrete: InductiveCasePath.Leaf<HttpOutcome, Int>
```

### `#keypath` — named binding

The declaration macro wraps `#inductive` and emits a `let` (or `static let`) declaration
with optional access modifier:

```swift
#keypath("hubCity", \Company.division.region.hub.city)
// → let hubCity = InductiveKeyPath.Branch(step: \Company.division, name: "division",
//         tail: InductiveKeyPath.Branch(step: \Division.region, name: "region",
//             tail: InductiveKeyPath.Branch(step: \Region.hub, name: "hub",
//                 tail: InductiveKeyPath.Leaf(step: \Hub.city, name: "city"))))

#keypath("hubCity", \Company.division.region.hub.city, access: .public, static: true)
// → public static let hubCity = InductiveKeyPath.Branch(...)
```

### `@Lens(keyPath:)` — single GADT conformance

This form generates a single `DependentTypes` conformance. The `static let value`
initializer walks the key path components and constructs the nested GADT call chain.
Two syntactic forms are accepted:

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
extension CompanyDivisionRegionHub: DependentTypes {
    public static let value = InductiveKeyPath.Branch(
        step: \Company.division, name: "division",
        tail: InductiveKeyPath.Branch(
            step: \Division.region, name: "region",
            tail: InductiveKeyPath.Leaf(step: \Region.hub, name: "hub")
        )
    )
}
// D is inferred:
// InductiveKeyPath.Branch<Company, Division, InductiveKeyPath.Branch<Division, Region, InductiveKeyPath.Leaf<Region, Hub>>>
// CompanyDivisionRegionHub.value.keyPath == \Company.division.region.hub
// CompanyDivisionRegionHub.value.componentKeyPaths == ["division", "region", "hub"]
```

No nested structs are generated. No `LensTypes` or `OpticPathTypes` conformances are emitted.
The GADT value itself encodes all intermediate types in its type parameters.

### `@Prism` — two-layer enum annotation

`@Prism` generates two prism layers from a single enum annotation. Applied to
an enum, it produces:

- **Layer 1** (`CasePathable` + `AllCasePaths`) — normalizes enum cases into
  `CaseKeyPath` values, enabling `\OrgUnit.Cases.division`-style key path syntax.
- **Layer 2** (`{CaseName}Path: DependentTypes` structs) — one promoted type per
  case, each conforming to `DependentTypes` with `static let value` holding an
  `InductiveCasePath.Leaf`. The `Path` suffix avoids shadowing the associated-value type.

```swift
@Prism
enum OrgUnit { case division(Division); case contractor(String); case inactive }

// Layer 1 (generated — unchanged from Plan 2.7):
extension OrgUnit: CasePathable {
    public struct AllCasePaths {
        public var division:   CaseKeyPath<OrgUnit, Division> { \OrgUnit.Cases.division }
        public var contractor: CaseKeyPath<OrgUnit, String>   { \OrgUnit.Cases.contractor }
        public var inactive:   CaseKeyPath<OrgUnit, Void>     { \OrgUnit.Cases.inactive }
    }
    public static var allCasePaths: AllCasePaths { .init() }
}

// Layer 2 (generated — Plan 2.8+):
extension OrgUnit {
    public struct DivisionPath: DependentTypes {
        public static let value = InductiveCasePath.Leaf(
            casePath: \OrgUnit.Cases.division, name: "division"
        )
    }
    public struct ContractorPath: DependentTypes {
        public static let value = InductiveCasePath.Leaf(
            casePath: \OrgUnit.Cases.contractor, name: "contractor"
        )
    }
    public struct InactivePath: DependentTypes {
        public static let value = InductiveCasePath.Leaf(
            casePath: \OrgUnit.Cases.inactive, name: "inactive"
        )
    }
}
```

The `Path` suffix disambiguates the generated struct from the associated-value type:
`DivisionPath` inside `OrgUnit` does not shadow the standalone `Division` type.

### `@Prism(casePath:)` — single GADT conformance on a struct

Mirrors `@Lens(keyPath:)` for case paths. The annotated struct must be empty:

```swift
@Prism(casePath: \OrgUnit.Cases.division)
public struct OrgUnitDivisionPath {}

// Generated:
// extension OrgUnitDivisionPath: DependentTypes {
//     public static let value = InductiveCasePath.Leaf(
//         casePath: \OrgUnit.Cases.division, name: "division"
//     )
// }
// OrgUnitDivisionPath.D == InductiveCasePath.Leaf<OrgUnit, Division>
// OrgUnitDivisionPath.value.casePath == \OrgUnit.Cases.division
```

### `@GADT` — induction-scaffolding generation

Generates the full mechanical **induction scaffolding** from a readable ADT `Signature`
enum, while the user writes only the domain semantics (redesigned in 0.2.13, Plan 2.13).
Apply to an enum that inherits from at least one non-system protocol (the user's *domain*
protocol) and pass the enclosing namespace explicitly — a peer macro cannot read its
enclosing type's name. Recursive positions are marked with the library-provided
`Inductive<each Index>` carrier. The macro emits, as peers into the namespace:

- The family-bound `Induction` protocol, refining the domain protocol and `InductiveElement`
- The parameter-free `Match` discriminator (`enum Match { case leaf; case branch }`)
- The `Visitor` protocol (one visit method per case; inductive visits generic over the
  lifted tails)
- One `struct` per case, each `Inductive<…>` slot lifted to a constrained generic tail
- `match` / `fold` / `accept` wired on each struct (non-escaping closures; static dispatch)

```swift
enum InductiveKeyPath {                                    // caseless namespace enum
    @GADT(namespace: InductiveKeyPath)
    enum Signature<Root, Next, Value>: KeyPathAccessing {  // spec + user's DOMAIN protocol
        case leaf(KeyPath<Root, Value>)
        case branch(step: KeyPath<Root, Next>, tail: Inductive<Next, Value>)
    }
}
// Generates (peers of Signature, inside InductiveKeyPath):
//   protocol Induction<Root, Value>: KeyPathAccessing, InductiveElement { … }
//   enum Match: Sendable { case leaf; case branch }
//   protocol Visitor { … visitLeaf … visitBranch … }
//   struct Leaf<Root, Value>: Induction { … }
//   struct Branch<Root, Next, Tail: Induction>: Induction where Tail.Root == Next { … }
```

The `Inductive` marker's index pack lifts the intermediate index `Next` to a generic tail,
resolving the Plan 2.10 `Branch` blocker (OQ3) that a plain enum case could not express.
The target protocol is derived syntactically from the first non-system protocol in the
enum's inheritance clause; if the clause is empty or all-system, or the `namespace:`
argument is absent, or an `Inductive` sits in a function-argument (negative) position, the
macro emits an error.

**Breaking vs. 0.2.10:** the deprecation extension is dropped (the ADT enum is kept as
documentation and the erased-view path), recursive `any P` slots become generic tails, and
`namespace:` is required (see `Evolution.md`). Generation is validated by the `Chain`/`Tree`
fixtures in `GADTExamples`; dogfooding onto the shipping `InductiveKeyPath`/`InductiveCasePath`
`Leaf`/`Branch` was **not** performed (Plan 2.13 Phase 3 halted at its go/no-go gate — the
`@BorrowedWitness` surface on the element protocols cannot be regenerated on a `@GADT`-emitted
peer), so the hand-written structs remain authoritative.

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
let a = #inductive(\Company.division.region)
let b = InductiveKeyPath.Branch(step: \Company.self, name: "self",
    tail: InductiveKeyPath.Branch(step: \Company.division, name: "division",
        tail: InductiveKeyPath.Leaf(step: \Division.region, name: "region")))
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

```text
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

// Layer 2 — {CaseName}Path structs (Plan 2.8+):
extension OrgUnit {
    public struct DivisionPath: DependentTypes {
        public static let value = InductiveCasePath.Leaf(casePath: \OrgUnit.Cases.division, name: "division")
    }
    public struct ContractorPath: DependentTypes {
        public static let value = InductiveCasePath.Leaf(casePath: \OrgUnit.Cases.contractor, name: "contractor")
    }
    public struct InactivePath: DependentTypes {
        public static let value = InductiveCasePath.Leaf(casePath: \OrgUnit.Cases.inactive, name: "inactive")
    }
}
```

Each `{CaseName}Path` type IS the promoted case path. `OrgUnit.DivisionPath.value`
provides the value-level inductive structure with `Next`-type preservation and the full
path algebra.

---

## Module Structure

Plan 2.3 split the library into a parallel target hierarchy. Each layer is independently
importable so callers take on only the dependencies they need.

| Target | Contents | Import when you need |
|:--|:--|:--|
| `InductiveKeyPath` | `InductiveKeyPath.Leaf`, `InductiveKeyPath.Branch`, `InductiveKeyPathElement`, `InductiveKeyPathVisitor`, `BorrowedInductiveKeyPathElement` | Read-only struct lenses |
| `InductiveCasePath` | `InductiveCasePath.Leaf`, `InductiveCasePath.Branch`, `InductiveCasePathElement`, `InductiveCasePathVisitor`, `BorrowedInductiveCasePathElement` | Enum case paths (prisms) |
| `KeyPathAlgebra` | `~=`, `Hashable`, `Comparable` conformances; subpath/superpath ordering | Path algebra operators on lenses |
| `CasePathAlgebra` | Same operators applied to `InductiveCasePath` | Path algebra operators on prisms |
| `OpticsAlgebra` | Cross-optic operators (mixed lens/prism composition) | Affine traversals, mixed-step paths |
| `OpticsMacros` | `#inductive`, `#keypath`, `@Lens`, `@Prism`, `@Prism(casePath:)`, `@BorrowedWitness`, `@GADT` | Macro call sites |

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
let full    = CompanyToHub.value              // InductiveKeyPath.Branch<Company, Division, ...>
let partial = #inductive(\Company.division)   // any InductiveKeyPathElement<Company, Division>

full.isSubpath(of: partial)       // true
partial.isSuperpath(of: full)     // true
classify(partial, full)           // .superpath
```

**Extensional matching across independently constructed paths:**

```swift
// Two paths built differently but encoding the same morphism:
let a = #inductive(\Company.division.region)
// concrete: InductiveKeyPath.Branch<Company, Division, InductiveKeyPath.Leaf<Division, Region>>

let b = InductiveKeyPath.Branch(step: \Company.division, name: "division",
            tail: InductiveKeyPath.Leaf(step: \Division.region, name: "region"))

a ~= b   // true  — same component sequence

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

**Path algebra via `componentKeyPaths`:**

```swift
@Lens(keyPath: \Company.division.region.hub)
public struct CompanyToHub {}

// The GADT value encodes all hops; use componentKeyPaths for prefix comparisons:
let full = CompanyToHub.value   // InductiveKeyPath.Branch<Company, Division, ...>
let div  = #inductive(\Company.division)           // any InductiveKeyPathElement<Company, Division>
let reg  = #inductive(\Company.division.region)    // any InductiveKeyPathElement<Company, Region>

div.isSuperpath(of: full)   // true — div is an ancestor of the 3-hop path
reg.isSubpath(of: div)      // false — reg extends div, not the other way
classify(div, full)         // .superpath
```

---

## Relationship to the Macros Package

`DependentTypes<D>` is the general abstraction "a type that IS a specific value of
type `D`." `@Lens` and `@Prism` specialise this to GADT path types:

```text
DependentTypes where D: InductiveKeyPathElement  ← used by @Lens; D is a GADT struct
DependentTypes where D: InductiveCasePathElement ← used by @Prism; D is a GADT struct
```

`@Lens` is the term former for key paths: given a key path literal it produces a
`DependentTypes`-conforming struct whose `value` IS the nested GADT value. All intermediate
types are preserved in `D`'s type parameters — nothing is erased.

`@Prism(casePath:)` is the term former for case paths: given a case path literal it
produces a `DependentTypes`-conforming struct whose `value` is an `InductiveCasePath.Leaf`
or `InductiveCasePath.Branch`.

The `#inductive` macro produces concrete GADT values — `any InductiveKeyPathElement<Root, Value>`
or `any InductiveCasePathElement<Root, Value>` — for use outside the type-level hierarchy.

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

**Layer 1 — CasePathable + PrismTypes** *(obsolete: PrismTypes removed in Plan 2.8)***:**

- `AnyCasePath<Root, Value>` — runtime embed/extract closure pair
- `Case<Value>` phantom wrapper + `CaseKeyPath<Root, Value>` typealias =
  `KeyPath<Case<Root>, Case<Value>>`
- `CasePathable` + `AllCasePaths` — normalizes enum cases into `CaseKeyPath` values
  whose names populate `[String]` components arrays
- `PrismTypes: OpticPathTypes` — type-level algebra with `caseStep` and `components` *(removed in Plan 2.8)*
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
- `InductiveCasePathVisitor` — allocation-free GADT elimination via static dispatch (Plan 2.9)
- `BorrowedInductiveCasePathElement` — borrowed-witness type generated by `@BorrowedWitness` (Plan 2.9)
- `componentKeyPaths: [String]` — the canonical form, same comparison basis as key-path algebra
- Mixed-path operators (`>=~?`, `<=~?`) for paths whose `components` array contains both
  struct property and enum case name strings

**@Prism macro** — generates both layers:

- `CasePathable` conformance with `AllCasePaths` (Layer 1 normalization, unchanged from Plan 1)
- `{CaseName}Path: DependentTypes` structs directly on the enum extension (Layer 2, Plan 2.8+)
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
