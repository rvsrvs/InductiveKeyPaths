# The TypeFamilies Protocol Stack

Understand the foundation protocols — ``DependentTypes`` and ``InductiveTypes`` — and how they implement dependent typing, inductive chains, and composable path algebra in standard Swift.

## Overview

Swift's generic system is powerful in one direction: types can be
parameterised by other types, and values can depend on type arguments. What
Swift cannot express natively is a *type* that depends on a *runtime value*.
That second direction — the heart of dependent type theory — is what
`TypeFamilies` approximates through its lightweight protocols.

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

The `@Lens` and `@Prism` attached macros synthesise `DependentTypes`
conformances from a single key-path or case-path attribute. Understanding
the protocols individually is, however, essential when writing generic code
constrained on them, adding hand-crafted conformances, or reasoning about the
compile-time guarantees the algebra provides.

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

In categorical terms the conforming type is an **object of an index category
`I`**, the associated `D` is a **family** `F : I → Set` (an object of
`[I, Set]`), and `static var value: D` is the **point** of that family the
index selects. The degenerate family that ignores its index — the same value
at every index — is the image of the **diagonal functor** `Δ : Set → [I, Set]`.
`DependentTypes` is exactly "a point of a family over `I`," and the two optic
families are the left and right adjoints of `Δ`. See the companion note
`DiagonalFunctor.md` at the package root.

### Type as index, value as element

Given:

```swift
@Lens(keyPath: \Company.division.region.hub)
public struct CompanyToHub {}
```

the `@Lens` macro synthesises a `DependentTypes` conformance where `D` is
the full inductive key-path structure:

```swift
extension CompanyToHub: DependentTypes {
    public static let value = InductiveKeyPath.Branch(
        step: \Company.division, name: "division",
        tail: InductiveKeyPath.Branch(
            step: \Division.region, name: "region",
            tail: InductiveKeyPath.Leaf(step: \Region.hub, name: "hub")
        )
    )
}
// D is inferred:
//   InductiveKeyPath.Branch<Company, Division,
//     InductiveKeyPath.Branch<Division, Region,
//       InductiveKeyPath.Leaf<Region, Hub>>>
```

`CompanyToHub.value` is not merely a stored property — it is a
*type-level proof* that this struct corresponds to `\Company.division.region.hub`.
A different struct synthesised from a different root path would have a
different `D` and a different `value`, and the Swift type-checker enforces
that distinction at every call site.

The protocol default extension provides an instance accessor
`var value: D { Self.value }` as a convenience, letting values delegate
to their metatype.

### Static dispatch is the dependent-type substitute

In a full dependent-type system you would write something akin to:

```text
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

### The diagonal functor and the `∃ ⊣ Δ ⊣ ∀` triple

The constant-family functor `Δ : Set → [I, Set]` — "a value that does not
depend on which index you are at" — has a left and a right adjoint, and they
are the coproduct and product of the fibers taken over the index category:

```text
        colim  ⊣  Δ  ⊣  lim
          Σ            Π
          ∃            ∀
```

The left adjoint `Σ = ∃A. F(A)` is the sum: a value is built by *choosing* an
index and supplying a fiber, then forgetting the index. The right adjoint
`Π = ∀A. F(A)` is the product: a value is *ready for every* index and the
consumer *supplies* one to project a fiber out. This is Lawvere's reading of
the quantifiers as adjoints to substitution. In the library, `InductiveCasePath`
(prism) is the `Σ` side and its `review` is the adjunction **unit**;
`InductiveKeyPath` (lens) is the `Π` side and its `KeyPath` projection is the
**counit**. The prism laws and the key-path composition invariant are the two
triangle identities. `DiagonalFunctor.md` gives the Swift construction; note it
quantifies the *type index*, distinct from `VisionSupplement.md` §14's coend
over the optic *residual*.

## Linear and Affine Types

*Linear types* and *affine types* are two closely related systems from
substructural type theory. Both restrict how many times a value may be used:

| System         | Use count | Swift encoding                                   |
| :------------- | :-------- | :----------------------------------------------- |
| Unrestricted   | 0 or more | ordinary `Copyable` struct                       |
| **Affine**     | 0 or 1    | `~Copyable` struct (may be dropped)              |
| **Linear**     | exactly 1 | `~Copyable` + `consuming` + `deinit` side-effect |
| Relevant       | 1 or more | (not directly expressible in Swift today)        |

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
steps. The combination is a natural substrate for encoding typed effects.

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

`InductiveTypes` is independent of ``DependentTypes``.
A type can conform to either without the other, but `@Lens` and `@Prism`
synthesise both conformances together so that the full algebra is available.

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
  `DependentTypes` conformer can represent a capability that may be consumed
  at most once — the right model for exclusive resource access and for one
  side of a linear channel.
- **Suppressing `~Escapable`** removes the structural rule of *weakening*
  for lifetimes, bounding a conformer's existence to a scope or region. A
  region-scoped optic can be a compile-time proof that a traversal stays
  within a particular isolation domain.
- Together, `~Copyable ~Escapable` conformers are **linear region-scoped
  types**: values that must be used exactly once and cannot outlive the
  scope that created them — the classical substrate for session types and
  region-based memory management.

In practice, all `@Lens`- and `@Prism`-synthesised conformers today are
ordinary copyable structs. The suppression unlocks the deeper type-theoretic
patterns described in the next section.

## Expanding Across Domains

Key-path algebra is the first concrete application of the `TypeFamilies`
protocols; it is not the last. The protocols are intentionally generic in
`D` so that the same protocol stack can serve as the foundation for
dependent-type, linear-type, and affine-type patterns in entirely different
problem domains.

### Concurrent Programming

Concurrency is one of the primary motivations for incorporating linear and
affine types into `TypeFamilies`. The classical type-theoretic tools for
safe concurrency are:

**Session types** encode a communication protocol in the type of a channel.
Each interaction step *consumes* the current channel type and produces the
next. Linearity — enforced by `~Copyable` — ensures both ends follow the
protocol without skipping or repeating steps. `InductiveTypes.Next` is the
natural carrier for the successor channel type; `DependentTypes.value` lifts
the current protocol state to the type level.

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

**Zero heap allocation.** All protocols rely exclusively on `static`
properties (`value`) and associated types resolved at compile time. A
`@Lens`-synthesised conformer generates no heap allocation — no ARC, no
dynamic dispatch, no existentials beyond the explicit `AnyKeyPath` erasure in
`componentKeyPaths`. On targets where heap allocation is forbidden, path
component storage can be elided entirely when only direct key-path access is
needed.

**Memory-mapped register paths.** Hardware peripherals are modelled as nested
register banks reachable via fixed offsets from a base address. These paths
have exactly the structure `InductiveKeyPath` describes: a `Root` (the
peripheral base), a sequence of single-hop steps (bank → register → bitfield),
and a type chain the compiler verifies at every use site. A hand-written or
macro-generated hierarchy of `DependentTypes` conformers can express
register-map traversal with compile-time bounds on valid access sequences
and zero runtime overhead.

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
public enum InductiveCasePath {
    // @GADT-generated peers (from a bare Signature enum):
    struct Leaf<Root, Value>: Induction {
        let casePath: CasePath<Root, Value>
        let name: String
    }
    struct Branch<Root, Next, Tail: Induction>: Induction where Tail.Root == Next {
        let casePath: CasePath<Root, Next>
        let name: String
        let tail: Tail            // Value == Tail.Value; concrete tail, no `any`
    }
}
```

- **`Leaf`** — a single-hop path; `match == .leaf`, the base case of the
  induction.
- **`Branch`** — a multi-hop path; the first hop extracts a `Next` value via
  `casePath`, then the concrete `tail` continues from `Next` to `Value` with no
  existential boxing.

The parallel with `InductiveKeyPath` is exact: both are `@GADT`-generated
`Leaf`/`Branch` structs discriminated by `match`, storing the remainder as a
concrete `Tail` type parameter rather than an erased `any …Element` child. The
only difference is the step type (`KeyPath` vs `CasePath`) and the evaluation
semantics (total vs. partial).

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

```swift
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

The `@Prism` attached macro generates two layers from a single enum annotation:

- **Layer 1** — `CasePathable` + `AllCasePaths` (normalization)
- **Layer 2** — one `{CaseName}Path: DependentTypes` struct per case, added
  directly to the enum extension; each holds `static let value` of type
  `InductiveCasePath.Leaf`

```swift
@Prism
enum OrgUnit { case division(Division), region(Region) }

extension OrgUnit {
    public struct DivisionPath: DependentTypes {
        public static let value = InductiveCasePath.Leaf(
            casePath: \OrgUnit.Cases.division, name: "division"
        )
    }
    public struct RegionPath: DependentTypes {
        public static let value = InductiveCasePath.Leaf(
            casePath: \OrgUnit.Cases.region, name: "region"
        )
    }
}
```

The `Path` suffix avoids name collisions — `struct Division` inside an
`OrgUnit` extension would shadow the standalone `Division` type.

## Summary

| Protocol / Type     | Layer                 | Key addition                             |
| :------------------ | :-------------------- | :--------------------------------------- |
| ``DependentTypes``  | Type-level values     | `static value: D`                        |
| ``InductiveTypes``  | Inductive chain       | `associatedtype Next`                    |
| `InductiveCasePath` | Free Kleisli morphism | `preview`, `review`, `componentKeyPaths` |

Together these protocols and types form the compile-time type algebra that
currently powers `InductiveKeyPath` and `KeyPathAlgebra`, and that is
designed to grow into a full substructural type system — incorporating
**dependent types**, **affine types**, and **linear types** — for encoding
concurrency protocols, computational effects, and resource ownership in
standard Swift.
