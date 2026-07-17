# The TypeFamilies Protocol Stack

Understand the five foundation protocols — ``DependentTypes``, ``InductiveTypes``, ``OpticTypes``, ``OpticPathTypes``, and ``LensTypes`` — and how they collectively implement dependent typing, inductive chains, and composable path optics in standard Swift.

## Overview

Swift's generic system is powerful in one direction: types can be
parameterised by other types, and values can depend on type arguments. What
Swift cannot express natively is a *type* that depends on a *runtime value*.
That second direction — the heart of dependent type theory — is what
`TypeFamilies` approximates through five lightweight protocols.

The explicit design goal is to enable a **broad variety of type-theoretic
programming patterns** in Swift — starting with dependent types and key-path
algebra, and expanding into **linear types**, **affine types**, and
**effect typing** as means of handling concurrency, resource management, and
other computational effects. Two concrete expansion targets are
**concurrent programming** (where linear session types and region-isolated
`~Escapable` optics enforce protocol adherence without runtime checks) and
**embedded programming** (where affine ownership of hardware resources and
zero-heap static dispatch are hard requirements). Both are described in
<doc:TypeFamiliesProtocolStack#Expanding-Across-Domains>.

The current user-facing entry point, the `@Inductive` macro, synthesises all
five conformances from a single key-path attribute. Understanding the protocols
individually is, however, essential when writing generic code constrained on
them, adding hand-crafted conformances, or reasoning about the compile-time
guarantees the algebra provides.

## Dependent Types in Swift

A *dependent type* is a type whose shape depends on a value — a concept
native to languages like Idris, Agda, and Coq. Swift's type system does
not support value-dependent types directly, but the inverse *does* hold:
each distinct Swift type can produce a distinct compile-time value.

``DependentTypes`` exploits this inverse:

```swift
public protocol DependentTypes<D>: ~Copyable, ~Escapable {
    associatedtype D
    static var value: D { get }
}
```

The conforming **type** is the *index* into a type family; `D` is the
family; and `static var value: D` is the unique element that index selects.
No instances are required. The selection is resolved entirely by the type
system.

### Type as index, value as element

Given:

```swift
@Inductive(keyPath: \Company.division.region.hub)
public struct CompanyDivisionRegionHub {}
```

the `@Inductive` macro synthesises (among other members) an extension on
the outer struct and one nested struct per hop:

```swift
extension CompanyDivisionRegionHub: DependentTypes {
    public typealias D = KeyPath<Company, Company>
    public static var value: KeyPath<Company, Company> { \Company.self }
}
// CompanyDivisionRegionHub.Division.value == \Company.division
// CompanyDivisionRegionHub.Division.Region.Hub.value == \Company.division.region.hub
```

`CompanyDivisionRegionHub.Division.value` is not merely a stored property — it is a
*type-level proof* that this struct corresponds to `\Company.division`.
A different struct synthesised from a different root path would have a
different `D` and a different `value`, and the Swift type-checker enforces
that distinction at every call site.

The protocol default extension provides an instance accessor
`var value: D { Self.value }` as a convenience, letting values delegate
to their metatype.

### Static dispatch is the dependent-type substitute

In a full dependent-type system you would write something akin to:

```
Pi (path : KeyPath<Root, Value>), TypeIndexedBy(path)
```

Swift cannot index types by values, but the complementary encoding —
indexing a *value* by a *type* — is exactly what `static var value` achieves.
Each conforming type is its own singleton proof that it "is" its key path.

`D` is not restricted to `KeyPath`. Any domain can define its own family
type — a hardware register descriptor, an isolation-domain token, a
communication-channel identifier, an effect row — and use `DependentTypes`
to lift it to the type level. Key-path algebra is the first application;
it is not the only one.

## Linear and Affine Types

*Linear types* and *affine types* are two closely related systems from
substructural type theory. Both restrict how many times a value may be used:

| System         | Use count | Swift encoding                           |
| :------------- | :-------- | :--------------------------------------- |
| Unrestricted   | 0 or more | ordinary `Copyable` struct               |
| **Affine**     | 0 or 1    | `~Copyable` struct (may be dropped)      |
| **Linear**     | exactly 1 | `~Copyable` + `consuming` + `deinit` side-effect |
| Relevant       | 1 or more | (not directly expressible in Swift today)|

Swift's `~Copyable` annotation suppresses the structural rule of
*contraction* (the rule that permits a value to be used more than once).
The result is an **affine type**: the value may be consumed at most once.
True **linearity** — the additional requirement that the value *must* be
consumed — can be approximated by pairing `~Copyable` with a `consuming`
call site convention and a `deinit` that fires an assertion or records a
fault if the value is dropped without being used.

`TypeFamilies` protocols suppress `~Copyable` (and `~Escapable`) so that
conforming types can be affine or linear without any changes to the
protocol declarations. This is not incidental future-proofing; it is a
deliberate commitment to the substructural type theory that will underpin
the library's concurrency and effect story.

### Why this matters for effects

Linear types are the classical foundation for typed effects in programming
language theory:

- **Session types** — a linear channel carries a communication protocol in
  its type. Each send/receive *consumes* the current channel state and
  produces a new one. Linearity ensures the protocol is followed step by
  step, without skipping or repeating actions.
- **Effect rows** — a computation's effects (IO, state mutation, exception
  raising) can be tracked as a type-level list. Consuming an effect token
  removes it from the row, enforcing that effects are handled exactly once.
- **Resource protocols** — a file handle, a database transaction, or a
  hardware peripheral follows a lifecycle (open → use → close). Linear
  typing prevents use-after-close and double-close without runtime guards.

`DependentTypes<D>` is the mechanism for lifting these tokens to the type
level. `InductiveTypes` provides the chain structure for sequencing protocol
steps. `OpticPathTypes.Predecessor` provides the compile-time proof of
adjacency in a state-machine transition graph. The combination is a natural
substrate for encoding typed effects.

## Inductive Chains

``InductiveTypes`` provides the recursive spine of a key-path chain — or,
more generally, any inductively-defined sequence of steps:

```swift
public protocol InductiveTypes: ~Copyable, ~Escapable {
    associatedtype Next
}

extension Never: InductiveTypes {
    public typealias Next = Never
}
```

Each conformer declares the type of the *next node* in the chain. The
recursion terminates when `Next` is `Never`, which itself satisfies
`InductiveTypes` with `Next = Never` — the base case of the induction.

For session types and effect sequences, `Next` encodes the *next protocol
state*: a send produces a `Next` channel type, a receive consumes it and
produces a further `Next`, and a close transitions to `Never`. The
inductive structure makes the protocol's finite-state automaton explicit in
the Swift type system.

`InductiveTypes` is independent of ``DependentTypes`` and ``OpticTypes``.
A type can conform to either without the other, but `@Inductive` synthesises
all four protocols simultaneously so that the full algebra is available.

### The four protocols side by side

| Protocol          | What it contributes            |
| :---------------- | :----------------------------- |
| `DependentTypes`  | type-level value (`value`)     |
| `InductiveTypes`  | chain linkage (`Next`)         |
| `OpticTypes`      | traversal source and focus     |
| `LensTypes`       | concrete key-path fragments    |

## The Path-Optic Hierarchy

The three optic protocols form a strict inheritance chain. Each layer adds
exactly one conceptual capability; the stack is intentionally narrow so
that non-optic types can adopt as little or as much as they need.

### OpticTypes — source and focus

```swift
public protocol OpticTypes<Root, Value>: ~Copyable, ~Escapable {
    associatedtype Root
    associatedtype Value
}
```

This is the minimal optic: *where traversal starts* (`Root`) and *where
it ends* (`Value`). The protocol is intentionally silent about mechanism —
it describes the signature, not the implementation.

Swift's built-in `KeyPath<Root, Value>` retroactively conforms to
`OpticTypes` (declared in `LensTypes.swift`), so every key path in the
language is already a first-class `OpticTypes` participant.

### OpticPathTypes — provenance

```swift
public protocol OpticPathTypes: OpticTypes {
    associatedtype Predecessor
}
```

`OpticPathTypes` adds *provenance*: `Predecessor` is the `Value` type of
the parent node. Two invariants define how `Predecessor` is assigned:

- **Root nodes**: `Predecessor == Root` — traversal has not advanced,
  so the parent is the root itself.
- **Non-root nodes**: `Predecessor` is the `Value` produced by the
  immediately preceding step.

This single associated type elevates adjacency from a runtime check to a
compile-time constraint. The `isImmediateParent(of:)` method in
`KeyPathAlgebra` carries:

```swift
static func isImmediateParent<Child: OpticPathTypes>(
    of child: Child.Type
) -> Bool where Child.Predecessor == Value
```

Passing a non-adjacent child is a **compile error**:

```swift
// ✓ Compiles — Region.Predecessor == Division.Value
CompanyDivisionRegionHub.Division.isImmediateParent(of: CompanyDivisionRegionHub.Division.Region.self)

// ✗ Compile error — Hub.Predecessor == Region (not Division)
CompanyDivisionRegionHub.Division.isImmediateParent(of: CompanyDivisionRegionHub.Division.Region.Hub.self)
```

The proof lives entirely in the type signature; no runtime branching
is necessary. For state-machine encodings, this means only valid transitions
can be expressed — invalid state sequences are rejected at compile time.

### LensTypes — algebra-ready fragments

```swift
public protocol LensTypes: OpticPathTypes {
    static var step: KeyPath<Predecessor, Value> { get }
    static var components: [AnyKeyPath] { get }
}
```

`LensTypes` exposes the two properties that the path-algebra operators
actually inspect:

- **`step`** is the single edge this node adds to the path —
  `KeyPath<Predecessor, Value>`.
- **`components`** is the full accumulated sequence of single-hop key paths
  from `Root` to `Value`, each erased to `AnyKeyPath`.

Every algebra operator (`>=~`, `<=~`, `>~`, `<~`, `~=`, `classify`) in
`KeyPathAlgebra` reduces to a comparison of `components` arrays. Because
both properties are `static`, comparisons operate on metatypes — no
instances required.

For a node at `Company → Division → Region → Hub` (three hops):

| Property      | Value                                                    |
| :------------ | :------------------------------------------------------- |
| `step`        | `\Region.hub`                                            |
| `components`  | `[\Company.division, \Division.region, \Region.hub]`     |

The root node of a hierarchy always satisfies `components == []`,
making it the maximum element under the superpath partial order — every
non-root path is a strict subpath of the root.

### PrismTypes — sum-type optics

```swift
public protocol PrismTypes: OpticPathTypes {
    static var caseStep: CaseKeyPath<Predecessor, Value> { get }
    static var components: [AnyKeyPath] { get }
}
```

`PrismTypes` is the sum-type sibling of `LensTypes`. Both extend `OpticPathTypes`
with a step and a components array; the distinction is the step type:

| Protocol     | Step type                         | Source structure |
| :----------- | :-------------------------------- | :--------------- |
| `LensTypes`  | `KeyPath<Predecessor, Value>`     | product (struct) |
| `PrismTypes` | `CaseKeyPath<Predecessor, Value>` | sum (enum)       |

#### The `Case<>` wrapper and `CaseKeyPath` typealias

`CaseKeyPath<Root, Value>` is defined as `KeyPath<Case<Root>, Case<Value>>`, where
`Case<Value>` is a phantom wrapper carrying embed and extract closures. Because
`CaseKeyPath` IS a `KeyPath`, it IS an `AnyKeyPath` — prism steps can sit in the same
`components: [AnyKeyPath]` array as lens steps, and all path-algebra operators
(`>=~`, `<=~`, `>~`, `<~`, `~=`, `classify`) apply uniformly.

The expression `\NetworkError.Cases.timeout` desugars via `Case`'s
`@dynamicMemberLookup` subscript to `KeyPath<Case<NetworkError>, Case<Duration>>` —
a `CaseKeyPath<NetworkError, Duration>`.

#### `CasePathable` and `AllCasePaths`

For `CaseKeyPath` expressions to be well-typed, the enum must conform to ``CasePathable``
and expose an `AllCasePaths` struct with one ``AnyCasePath`` property per case:

```swift
extension NetworkError: CasePathable {
    public struct AllCasePaths {
        public var timeout: AnyCasePath<NetworkError, Duration> { ... }
        public var notFound: AnyCasePath<NetworkError, URL>     { ... }
        public var serverError: AnyCasePath<NetworkError, (Int, String)> { ... }
    }
    public static var allCasePaths: AllCasePaths { .init() }
}
```

#### Hand-written conformance example

```swift
public struct NetworkErrorTimeout: PrismTypes {
    public typealias Root        = NetworkError
    public typealias Predecessor = NetworkError   // depth-1: Predecessor == Root
    public typealias Value       = Duration

    public static var caseStep: CaseKeyPath<NetworkError, Duration> {
        \NetworkError.Cases.timeout
    }
    public static var components: [AnyKeyPath] { [caseStep] }
}
```

All algebra operators apply immediately:

```swift
NetworkErrorTimeout.extract(from: .timeout(.seconds(30)))  // Optional(30s)
NetworkErrorTimeout.extract(from: .notFound(url))          // nil
NetworkErrorTimeout.embed(.seconds(30))                    // .timeout(.seconds(30))
NetworkErrorTimeout.self >=~ NetworkErrorTimeout.self      // true
```

Plan 2 introduces the `@Prism` macro, which generates `CasePathable` and `PrismTypes`
conformances automatically from an enum annotation.

## ~Copyable and ~Escapable: Design Intent

Every protocol in `TypeFamilies` is declared with `~Copyable` and
`~Escapable` in its inheritance clause:

```swift
public protocol DependentTypes<D>: ~Copyable, ~Escapable { ... }
```

These *suppressed constraints* are not incidental future-proofing. They
are a deliberate commitment to the substructural type theory — specifically,
to **affine** and **linear** types — that will underpin the library's
concurrency and effect encoding:

- **Suppressing `~Copyable`** removes the structural rule of *contraction*,
  yielding an affine type system for conformers that opt in. An affine
  `LensTypes` conformer can represent a capability that may be consumed at
  most once — the right model for exclusive resource access and for one side
  of a linear channel.
- **Suppressing `~Escapable`** removes the structural rule of *weakening*
  for lifetimes, bounding a conformer's existence to a scope or region. A
  region-scoped optic can be a compile-time proof that a traversal stays
  within a particular isolation domain.
- Together, `~Copyable ~Escapable` conformers are **linear region-scoped
  types**: values that must be used exactly once and cannot outlive the
  scope that created them — the classical substrate for session types and
  region-based memory management.

In practice, all `@Inductive`-synthesised conformers today are ordinary
copyable structs. The suppression unlocks the deeper type-theoretic
patterns described in the next section.

## How the Protocols Compose: @Inductive

The `@Inductive` attached macro is the primary way all five protocols are
satisfied simultaneously. Given:

```swift
@Inductive(keyPath: \Company.division.region.hub)
public struct CompanyDivisionRegionHub {}
```

the macro expands to a nested struct hierarchy — one struct per key-path
hop — and extends each to conform to all four protocols:

```
CompanyDivisionRegionHub              Root node  (Predecessor == Company, components == [])
  └─ Division                        (Predecessor == Company, step == \Company.division)
       └─ Region                     (Predecessor == Division, step == \Division.region)
            └─ Hub        Leaf node  (Predecessor == Region,   step == \Region.hub)
```

Every node participates in the algebra immediately:

```swift
// Superpath check: root is an ancestor of any descendant.
CompanyDivisionRegionHub.self >=~ CompanyDivisionRegionHub.Division.Region.Hub.self  // true

// Compile-time adjacency proof — no runtime fallback needed.
CompanyDivisionRegionHub.Division.isImmediateParent(of: CompanyDivisionRegionHub.Division.Region.self)  // true

// Classify the relationship between two nodes.
classify(CompanyDivisionRegionHub.Division.self, CompanyDivisionRegionHub.Division.Region.Hub.self)
// → KeyPathRelationship.superpath
```

The root node's `DependentTypes.value` is `\Company.self` (the identity
path); each descendant's `value` is the full accumulated key path from
`Company` to that node's `Value` type.

## Expanding Across Domains

Key-path algebra is the first concrete application of the `TypeFamilies`
protocols; it is not the last. The protocols are intentionally generic in
`D`, `Root`, `Value`, and `Predecessor` so that the same five-protocol
stack can serve as the foundation for dependent-type, linear-type, and
affine-type patterns in entirely different problem domains.

### Concurrent Programming

Concurrency is one of the primary motivations for incorporating linear and
affine types into `TypeFamilies`. The classical type-theoretic tools for
safe concurrency are:

**Session types** encode a communication protocol in the type of a channel.
Each interaction step *consumes* the current channel type and produces the
next. Linearity — enforced by `~Copyable` — ensures both ends follow the
protocol without skipping or repeating steps. `InductiveTypes.Next` is the
natural carrier for the successor channel type; `DependentTypes.value` lifts
the current protocol state to the type level; and `OpticPathTypes.Predecessor`
can encode the previous state, making each step's pre- and post-conditions
visible to the type checker.

**Actor isolation and `~Escapable`.** Swift actors protect mutable state
through isolation domains. A `~Escapable` `DependentTypes` conformer can
serve as a type-level proof that a given optic — and the data it accesses —
lives within a specific isolation domain. Because `~Escapable` values cannot
escape the scope in which they were created, passing such an optic across
an actor boundary becomes a compile-time error rather than a data-race risk.

**Effect rows and `DependentTypes`.** An effect system tracks *what effects*
a computation may perform — IO, state mutation, async suspension, exception
raising — as a type-level list. `DependentTypes<D>` can encode an effect row
as `D`, with each conforming struct representing a specific effect or a proof
that a particular effect has been handled. Consuming a linear conformer
removes the corresponding effect from the row, enforcing that all effects are
discharged before the computation returns.

### Embedded Programming

Swift for embedded targets (bare-metal microcontrollers, RTOS environments)
operates under constraints that align tightly with the `TypeFamilies` design:

**Zero heap allocation.** All five protocols rely exclusively on `static`
properties (`value`, `step`, `components`) and associated types resolved at
compile time. An `@Inductive`-synthesised conformer generates no heap
allocation — no ARC, no dynamic dispatch, no existentials beyond the explicit
`AnyKeyPath` erasure in `components`. On targets where heap allocation is
forbidden, `components` can be replaced by a custom `LensTypes` conformer
whose static array is emitted as a read-only data segment, or elided entirely
when only `step`-based algebra is needed.

**Memory-mapped register paths.** Hardware peripherals are modelled as nested
register banks reachable via fixed offsets from a base address. These paths
have exactly the structure `LensTypes` describes: a `Root` (the peripheral
base), a sequence of single-hop `step` accessors (bank → register → bitfield),
and a `Predecessor`/`Value` chain the compiler verifies at every use site. A
hand-written or macro-generated hierarchy of `LensTypes` conformers can
express register-map traversal with compile-time bounds on valid access
sequences and zero runtime overhead.

**Affine peripheral handles.** Peripheral ownership on embedded systems is
exclusive: only one subsystem should configure a given peripheral at a time.
A `~Copyable` struct conforming to `DependentTypes` is an unforgeable affine
capability token: the type-level `value` identifies which peripheral, and the
`~Copyable` constraint ensures the token is transferred rather than copied
when ownership moves between subsystems. Pairing this with `~Escapable`
further constrains the token to the subsystem's own execution scope —
approximating the linear ownership discipline needed for safe interrupt
handlers and DMA operations.

## InductiveCasePath — Free Kleisli Morphism

`InductiveKeyPath` lives in the category **Swift** — its morphisms are total
functions (every root maps to a value). `InductiveCasePath` lives in a
different category: **Kleisli(Maybe)**. A morphism in Kleisli(Maybe) is a
function `A → Maybe<B>` — it may fail to produce a result. This is exactly
the semantics of an enum case accessor: extracting `.division` from an
`OrgUnit` either succeeds or returns `nil` if the case doesn't match.

### Enum structure

```swift
public enum InductiveCasePath<Root, Next, Value> {
    case leaf(CaseKeyPath<Root, Value>)
    case branch(
        caseKeyPath: CaseKeyPath<Root, Next>,
        child:       any InductiveCasePathElement<Next, Value>
    )
}
```

- **`.leaf`** — a single-hop path. `Next == Never` signals no intermediate type.
- **`.branch`** — a multi-hop path; the first hop extracts a `Next` value, then
  the `child` element continues from `Next` to `Value`.

The parallel with `InductiveKeyPath` is exact: both use `.leaf` / `.branch` and
the same `Next == Never` leaf convention. The only difference is the step type
(`KeyPath` vs `CaseKeyPath`) and the evaluation semantics (total vs. partial).

### `componentKeyPaths` and extensional equality

Every `InductiveCasePath` exposes the same `componentKeyPaths: [AnyKeyPath]`
interface as `InductiveKeyPath` via the `_InductiveKeyPathComponents` SPI:

- `.leaf(ck)` → `[ck]`
- `.branch(ck, child)` → `[ck] + child.componentKeyPaths`

Two paths are *extensionally equal* (`~=`) if and only if their
`componentKeyPaths` sequences are equal. Because `CaseKeyPath` IS a
`KeyPath`, both lens and prism steps sit in the same `[AnyKeyPath]` array,
and a `KeyPath<A,B>` never equals a `CaseKeyPath<A,B>` — cross-family
extensional equality is well-defined and always `false` for different step
types at the same position.

### Q1 — Kleisli composition invariant

For any `.branch(caseKeyPath: ck, child: tail)`:

```
cp.preview(root) == ck.extract(root).flatMap { tail.preview($0) }
```

This is the Kleisli composition law. `preview` is the Kleisli evaluation
(partial extraction); `review` is the embed (always total, returns `Root`).

### Prism laws

- **Law 1** (preview-after-review): `cp.preview(cp.review(value)) == value`
- **Law 2** (review-after-preview): If `cp.preview(root) != nil`, then
  `cp.review(cp.preview(root)!) == root`

Both laws are verified in `InductiveCasePathTests.swift` for every
`@Prism`-generated case path.

### `@Prism` macro

The `@Prism` macro generates all three layers from a single enum annotation:

- **Layer 1** — `CasePathable` + `AllCasePaths` (normalization)
- **Layer 2** — `Prisms` enum with `InductiveCasePath` statics (value-level paths)
- **Layer 3** — `{CaseName}Node: PrismTypes` structs inside `Prisms` (type-level algebra)

The `Prisms` namespace is used (not `Cases`) to avoid shadowing the
`typealias Cases = Case<Self>` that `CasePathable` injects into every conformer.

## Summary

| Protocol / Type     | Layer                | Key addition                |
| :------------------ | :------------------- | :-------------------------- |
| ``DependentTypes``  | Type-level values    | `static value: D`           |
| ``InductiveTypes``  | Inductive chain      | `associatedtype Next`       |
| ``OpticTypes``      | Optic root           | `Root`, `Value`             |
| ``OpticPathTypes``  | Path provenance      | `Predecessor`               |
| ``LensTypes``       | Algebra fragments    | `step`, `components`        |
| ``PrismTypes``      | Sum-type optics      | `caseStep`, `components`    |
| `InductiveCasePath` | Free Kleisli morphism | `preview`, `review`, `componentKeyPaths` |

Together these protocols and types form the compile-time type algebra that
currently powers `InductiveKeyPath` and `KeyPathAlgebra`, and that is
designed to grow into a full substructural type system — incorporating
**dependent types**, **affine types**, and **linear types** — for encoding
concurrency protocols, computational effects, and resource ownership in
standard Swift.
