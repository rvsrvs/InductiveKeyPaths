# Generalized Algebraic Data Types in Swift — Analysis and Road Map

> **Implementation status (0.2.10):** `Match<Root, Value>` is redesigned as a parameter-free
> `enum Match { case leaf; case branch }` discriminator (§4 below now implemented).
> `AnyInductiveKeyPath<Root, Value>` and `AnyInductiveCasePath<Root, Value>` are removed —
> `#inductive` returns concrete GADT types. **The `AnyInductive*` type-erased wrappers were
> never built.** Everywhere the body below presents them as a planned or live type-erased
> form — the §2.6 and §5.10 checklists, the §2a.2 table, §2a.4, all of Part IV, §5.3, and the
> Part VIII ordering note — is superseded: the shipped erased form is the plain existential
> `any InductiveKeyPathElement<Root, Value>` (or `withBorrowedWitness` for allocation-free
> scoped access). Those passages are retained for historical/roadmap context only; the
> glossary entry for `AnyInductiveKeyPath` records the resolution. `fold` is a protocol
> requirement with non-escaping closures.
> `InductiveKeyPathVisitor`/`accept` provide allocation-free GADT elimination.
> `@BorrowedWitness` macro generates full borrowed-existential infrastructure including
> `~Escapable` lifetime scope, `MutableBorrowedP`/`withMutableBorrowedWitness`, non-generic
> function and subscript vtable slots, and diagnostics for static/init/inheritance/async
> requirements.
> `@GADT` macro **(redesigned 0.2.13, Plan 2.13; dogfooded 0.2.14, Plan 2.14)** generates the
> full mechanical induction scaffolding from a bare ADT `Signature` enum — a pure case list: the
> family-bound `Induction` protocol (refining an optional `operations:` protocol and
> `InductiveElement`), the parameter-free `Match` discriminator, the `Visitor` protocol, one struct
> per case with each recursive slot marked `Inductive<…>` lifted to a constrained generic tail (the
> fold = catamorphism / visitor = F-algebra framing), and `match`/`fold`/`accept` wiring — the user
> writes only the domain semantics. This resolves the Plan 2.10 `Branch` generic-parameter (OQ3)
> blocker via the `Inductive` marker's index pack. The redesign requires `@GADT(namespace:)`, drops
> the 0.2.10 deprecation extension, and replaces `any P` recursive slots with generic tails
> (breaking; see `Evolution.md`).
>
> **Dogfooding is now complete (Plan 2.14 Phase 3).** The `InductiveKeyPath` and `InductiveCasePath`
> families ARE `@GADT`-generated — the hand-written `Leaf`/`Branch` structs are gone; the `Signature`
> spec enum in each module is the sole authoritative source. The Plan 2.13 `@BorrowedWitness` blocker
> — that the borrowed-existential surface could not be regenerated on a `@GADT`-emitted peer — was
> resolved by the new `@GADT(operations:)` argument: a hand-written operations protocol
> (`KeyPathOperations` / `CasePathOperations`) names the family's observable requirements (the
> composed `keyPath`, cut-eliminated `componentKeyPaths`, `match`, and for case paths `preview` /
> `review` / `isEqual`), and `@BorrowedWitness` is applied to THAT protocol — where its `extension`
> role (`withBorrowedWitness`) works normally. The generated `Induction` refines the operations
> protocol, so the whole family inherits both the observable operations and the zero-heap borrowed
> witness. Generation is also validated by the `Chain`/`Tree` fixtures in `GADTExamples`.

## How to Read This Document

This document is the primary architectural reference for the evolution of the
`InductiveKeyPath` package toward a complete, Embedded-Swift-compatible optics
system (`InductiveOptics`). It is written to complement `Vision.md` and
`VisionSupplement.md` and should be read alongside them:

- **`VisionSupplement.md`** — the category-theoretic and type-theoretic
  foundations of `InductivePath` as the free category on single-hop key paths.
  Sections 1–9 there are prerequisites for Part I of this document.
- **`Vision.md`** — the Swift-programmer-facing account of `InductivePath` and
  the `@Lens` macro. The protocol and macro designs described there are the
  baseline from which this document departs.
- **This document** — analyzes the single largest structural limitation of the
  current design (the `any` existential forced by Swift's lack of GADTs),
  presents the macro-based GADT simulation that eliminates it, then extends the
  design to the full optics hierarchy and the `StructuralProduct/Sum/Exponential`
  type system.

**AI readers**: read `VisionSupplement.md`, then `Vision.md`, then this document
before proposing any implementation.

**Session resumption**: each Part below ends with a **Phase Checklist** — a
self-contained list of deliverables and milestone gates for resuming work in a
new session without re-reading the full document.

---

## Part I — The GADT Problem

### 1.1 What GADTs Are

A **Generalized Algebraic Data Type** (GADT) is a data type where each
constructor is allowed to introduce its own type variables and to specialize the
return type of the constructor differently from the outer type parameters. In
Haskell notation:

```haskell
data InductivePath :: Type -> Type -> Type where
    Leaf   :: KeyPath root value
           ->  InductivePath root value
    Branch :: KeyPath root next            -- `next` is existential, scoped here
           ->  InductivePath next value
           ->  InductivePath root value
```

The `Branch` constructor introduces a type variable `next` that:

1. Appears in the type of its first argument (`KeyPath root next`)
2. Appears as the root of its second argument (`InductivePath next value`)
3. Does NOT appear in the return type (`InductivePath root value`)

This means `next` is **existentially quantified within the Branch constructor**.
An *existential type* holds a value of some concrete type that satisfies a
constraint, without revealing which concrete type it is to the outside world —
in Swift, written `any SomeProtocol`. The type exists; its identity is hidden.
Callers of `Branch` must supply a concrete `next`; pattern-matchees see only
that some `next` exists, not which type it is (see §1.1a).

### 1.1a — Existential Types and Protocol Witnesses

#### What an existential type is

An **existential type** is a *mystery box with a label*. The label tells you what
the box's contents can do (the protocol interface); the box hides which concrete
type is inside. In Swift, `any Animal` means "I have something that is an Animal,
but I am not saying which Animal." The interface is visible; the concrete type is
erased.

The formal notation makes this precise. `∃T. Animal(T)` reads: "there *exists* some
type T satisfying Animal." You are asserting existence without naming T. That is
the origin of the word *existential*. The `any` keyword (required since Swift 5.7)
is Swift's way of writing `∃`, and its mandatory use is a deliberate signal that
runtime indirection is involved.

Compare this to a generic function `func feed<T: Animal>(_ a: T)`, which corresponds
to `∀T. Animal(T) → ...`: the *caller* picks a concrete T and the compiler knows T
at every call site. Generics are universal quantification (`∀`); existentials are
existential quantification (`∃`). Swift's `some Animal` sits between the two: the
concrete type is fixed (known to the callee) but hidden from the caller.

#### What a protocol witness is

When Swift encounters `creature.makeNoise()` on an `any Animal` value, it must find
the right implementation at runtime. The link between a protocol requirement and its
concrete implementation for a specific type is called a **witness**. All the witnesses
for a given (type, protocol) conformance are collected into a **Protocol Witness
Table (PWT)** — a flat lookup table of function pointers, one row per protocol
requirement.

```mermaid
graph LR
    subgraph dog_pwt["Dog's witness table for Animal"]
        d_mn["makeNoise"] -->|"Dog-specific function"| d_mn_impl["Dog.makeNoise()"]
        d_sl["sleep"] --> d_sl_impl["Dog.sleep()"]
    end
    subgraph cat_pwt["Cat's witness table for Animal"]
        c_mn["makeNoise"] -->|"completely different function"| c_mn_impl["Cat.makeNoise()"]
        c_sl["sleep"] --> c_sl_impl["Cat.sleep()"]
    end
```

The term *witness* comes from logic: a proof that "there exists an Animal" must
exhibit a concrete type and show it satisfies each Animal requirement. The PWT is
that proof.

#### How the existential container uses witness tables

Swift implements `any Animal` as an **existential container** — a runtime structure
that holds three things together:

```mermaid
graph TB
    subgraph EC["existential container"]
        VB["value buffer ← Dog() or pointer"]
        TM["type metadata ptr → Dog's metadata"]
        WT["witness table ptr → Dog's PWT"]
    end
```

Calling `creature.makeNoise()` requires two pointer hops at runtime: read the
witness table pointer, look up `makeNoise`, call through it. Neither can be
inlined. This is the direct cost of `any Animal` versus `<T: Animal>` or
`some Animal`. It also explains the Embedded Swift exclusion: both the heap box
and the witness-table dispatch are incompatible with bare-metal constraints
(§1.3).

#### The connection back to ∃

Formally, `∃T. Animal(T)` packages three things into one value:

1. A type T (hidden — the concrete type)
2. A witness that `T: Animal` (the PWT)
3. A value of type T

Unpacking requires all three together. This is exactly what the existential
container stores. The formal vocabulary and the Swift runtime vocabulary are
describing the same box from different angles.

#### References

- WWDC 2016, *Understanding Swift Performance* (session 416) — memory-layout
  diagrams of Protocol Witness Tables and existential containers. Findable by
  title at `developer.apple.com/videos`.
- WWDC 2022, *Embrace Swift generics* and *Design protocol interfaces in Swift*
  — introduced `any` as required syntax; explain when witness-table overhead
  matters and when to prefer `some`.
- Pierce, *Types and Programming Languages* (MIT Press, 2002), Chapter 24
  "Existential Types" — standard pedagogical treatment connecting existential
  packages to information hiding and abstract data types.
- Mitchell & Plotkin, *Abstract Types Have Existential Type* (ACM TOCL 1988;
  originally POPL 1985) — the foundational paper: a module with a hidden
  representation type *is* an existential type.
- Wikipedia, *Existential type* — concise formal definition with the ∃T notation.
- nLab, *existential type* — precise treatment from category-theory and
  dependent-type-theory perspectives.
- Swift compiler source, `docs/ABI/` in `github.com/swiftlang/swift` — exact
  memory layout of existential containers and witness tables.

### 1.2 The Swift Limitation

Swift enum cases cannot introduce per-case type variables. All type parameters
of an enum must be declared at the enum level and are visible in every case. The
GADT `Branch` constructor cannot be directly expressed:

```swift
// Desired — not valid Swift:
public enum InductivePath<Root, Value> {
    case branch<Next>(             // ← per-case type parameter: not allowed
        head: KeyPath<Root, Next>,
        tail: InductivePath<Next, Value>
    )
    case leaf(KeyPath<Root, Value>)
}
```

The current workaround is to promote `Next` to the enum's own type parameters
and then type-erase the recursive child using an existential:

```swift
// Current (InductiveKeyPath.swift):
public enum InductiveKeyPath<Root, Next, Value> {
    case branch(
        keyPath: KeyPath<Root, Next>,
        child:   any InductiveKeyPathElement<Next, Value>  // ← type erasure
    )
    case leaf(KeyPath<Root, Value>)
}
```

This works but carries two costs:

| Cost | Description |
|---|---|
| **Heap allocation** | Existential (`any`) boxes the child on the heap. |
| **Dynamic dispatch** | Method calls on `any InductiveKeyPathElement` go through a protocol witness table at runtime. |
| **Embedded Swift incompatibility** | Embedded Swift does not support existentials or heap allocation in the general case. |
| **Type information loss** | `ChildNext` — the intermediate type inside the child — is erased and inaccessible at the outer level. |

### 1.3 The Embedded Swift Constraint

Embedded Swift targets (bare-metal, microcontrollers, safety-critical systems)
exclude:

- Heap allocation (`malloc`/`free`, ARC)
- Existentials (`any P`, `some P` when implying heap boxing)
- Most of the standard library that depends on the above

The current `InductiveKeyPath` enum is therefore **not usable in Embedded Swift**
due to the `any InductiveKeyPathElement` in `.branch`. Additionally, the path
algebra uses `componentKeyPaths: [String]`, and `Array` is a heap-allocated
type — a second incompatibility.

### 1.4 A Secondary Heap Use: [String]

`componentKeyPaths: [String]` is the canonical form used by `isSuperpath`,
`isSubpath`, `~=`, and `Hashable`. Property names are extracted at macro
expansion time and stored as Swift `String` values. For Embedded Swift this is
a double heap allocation: the `Array` itself and each `String` element. The
path algebra must be reimplemented without array or `String` allocation for
the embedded encoding (see Part III, §3.3 and §3.5).

---

## Part II — The GADT Simulation via Macro-Generated Types

### 2.1 Core Insight: Constructors as Generic Structs

The GADT encoding maps each constructor to a **distinct generic struct** rather
than an enum case. The existential type variable of each constructor becomes a
concrete type parameter of that struct, determined at the call site (macro
expansion time) rather than at runtime:

These two structs are now emitted by `@GADT` from the `Signature` spec enum (see the status note
above and §2.2); the sketch below shows the shape the macro produces. Leaf-vs-branch is
discriminated at runtime by `match: Match`, not by any associated type:

```swift
public enum InductiveKeyPath {
    // Leaf constructor — KeyPath<Root, Value> → InductivePath root value
    public struct Leaf<Root, Value>: InductiveKeyPathElement {
        public typealias Root  = Root
        public typealias Value = Value
        public let step: KeyPath<Root, Value>
        public var keyPath: KeyPath<Root, Value> { step }
        public var match: Match { .leaf }
    }

    // Branch constructor — introduces Next concretely via the type parameter;
    // no `any` anywhere.
    public struct Branch<Root, Next, Tail: InductiveKeyPathElement>: InductiveKeyPathElement
        where Tail.Root == Next
    {
        public typealias Root  = Root
        public typealias Value = Tail.Value   // Value flows up from the tail
        public let step: KeyPath<Root, Next>
        public let tail: Tail
        public var keyPath: KeyPath<Root, Value> {
            step.appending(path: tail.keyPath)
        }
        public var match: Match { .branch }
    }
}
```

### 2.2 What the Macro Generates

The `#inductive` macro currently produces an `InductiveKeyPath<Root, Next, Value>`
enum value. Under the GADT encoding it instead produces a **fully nested concrete
struct** — no enum, no existential, no heap allocation:

```swift
// Input:
let path: some InductiveKeyPathElement<Company, Hub> = #inductive(\Company.division.region.hub)

// Macro expansion (GADT encoding):
InductiveKeyPath.Branch(
    step: \Company.division,
    tail: InductiveKeyPath.Branch(
        step: \Division.region,
        tail: InductiveKeyPath.Leaf(step: \Region.hub)
    )
)
// Static type:
// InductiveKeyPath.Branch<Company, Division, InductiveKeyPath.Branch<Division, Region, InductiveKeyPath.Leaf<Region, Hub>>>
// Conforms to: InductiveKeyPathElement<Company, Hub>
// Entirely stack-allocated. Zero heap.
```

This encoding is known in the functional programming literature as **tagless
final** or **typed final** style: the type itself encodes the entire AST of the
inductive structure. There is no runtime tag (no enum discriminator), and the
type IS the proof.

### 2.3 Correspondence to the Haskell GADT

| GADT constructor | Haskell type | Swift GADT struct |
|---|---|---|
| `Leaf a b` | `InductivePath a b` | `InductiveKeyPath.Leaf<A, B>` |
| `Branch a next b` | `InductivePath a b` | `InductiveKeyPath.Branch<A, Next, Tail>` where `Tail: InductiveKeyPathElement, Tail.Root == Next, Tail.Value == B` |
| Existential `next` in `Branch` | universally quantified in return type | concrete type param in `InductiveKeyPath.Branch<Root, Next, Tail>`, resolved at macro expansion |

### 2.4 Leaf-vs-Branch Discrimination (`Match`, not `First`)

The current `InductiveKeyPath<Root, Next, Value>` exposes `Next` at the top
level because the enum carries it. With the GADT structs, `Next` lives inside
`InductiveKeyPath.Branch` as its second type parameter — invisible at the
`(Root, Value)` protocol surface, and that is intentional.

An earlier design (0.2.10) added a `First` associated type (`== Next` for
branches, `== Value` for leaves) to expose the first hop at the protocol level.
**`First` has since been dropped entirely** (Plan 2.14). The element protocol no
longer declares it, and neither `DependentTypes` nor any surviving machinery
references it. Leaf-vs-branch is instead discriminated at runtime by the
parameter-free `match: Match` discriminator (§4), a plain
`enum Match { case leaf; case branch }`:

```swift
public protocol InductiveKeyPathElement<Root, Value> {
    associatedtype Root
    associatedtype Value
    var keyPath: KeyPath<Root, Value> { get }
    var match: InductiveKeyPath.Match { get }   // .leaf or .branch
}

// InductiveKeyPath.Leaf.match   == .leaf
// InductiveKeyPath.Branch.match == .branch
```

`DependentTypes` is a bare type-indexed family (`associatedtype D; static var value: D`)
and never referred to the element's first hop, so nothing there changed when
`First` was removed.

### 2.5 Protocol Surface Summary

The family is now `@GADT`-generated (see the status note). The observable requirements live on a
hand-written `operations:` protocol; `@GADT` generates `Induction` (aliased as
`InductiveKeyPathElement`) refining it and `InductiveElement`:

```swift
// Hand-written operations protocol — the observable family requirements.
// @BorrowedWitness is applied HERE, so the family gets a zero-heap withBorrowedWitness.
@BorrowedWitness
public protocol KeyPathOperations<Root, Value>: Sendable, Hashable, Equatable {
    associatedtype Root
    associatedtype Value
    var keyPath: KeyPath<Root, Value> { get }
    /// Property names in root-to-value order; identity hops cut-eliminated.
    var componentKeyPaths: [String] { get }
    /// The GADT constructor discriminator (.leaf / .branch).
    var match: InductiveKeyPath.Match { get }
}

// Generated by @GADT(operations: KeyPathOperations.self); refines KeyPathOperations
// and InductiveElement, and adds the match/fold/accept induction scaffolding.
// The historical spelling is preserved via a typealias:
public typealias InductiveKeyPathElement = InductiveKeyPath.Induction

// Two @GADT-generated concrete constructors — stack-allocated, zero heap:
// InductiveKeyPath.Leaf<Root, Value>: InductiveKeyPathElement
// InductiveKeyPath.Branch<Root, Next, Tail: InductiveKeyPathElement>: InductiveKeyPathElement
//     where Tail.Root == Next
```

> **Historical:** an earlier draft added a `First` associated type
> (`~Copyable & ~Escapable`, "replaces Next at top level") to the element
> protocol. `First` was dropped in Plan 2.14 — see §2.4. There is no
> `AnyInductiveKeyPath` type-erased struct either (removed in 0.2.9); use
> `any InductiveKeyPathElement<Root, Value>` for existential storage or
> `withBorrowedWitness` for allocation-free scoped access.

### 2.6 Phase A Checklist — GADT Encoding  *(Plan 6)*

**Goal**: Implement `InductiveKeyPath.Leaf` and `InductiveKeyPath.Branch`; define
`AnyInductiveKeyPath<Root, Value>` as the type-erased form; retire the 3-param
enum; update `#inductive` macro to always emit GADT structs.

**Milestone gate**: Build passes; existing tests pass; a new test confirms a
constructed path carries no heap allocation.

- [x] Define `InductiveKeyPath.Leaf<Root, Value>` conforming to `InductiveKeyPathElement`
- [x] Define `InductiveKeyPath.Branch<Root, Next, Tail>` conforming to `InductiveKeyPathElement`
- [x] ~~Add `First` associated type to `InductiveKeyPathElement` protocol~~ *(superseded — `First` dropped in Plan 2.14; discriminate via `match: Match`)*
- [x] ~~Update `InductiveKeyPath.Leaf.First = Value`; `InductiveKeyPath.Branch.First = Next`~~ *(superseded — see §2.4)*
- [x] ~~Define `AnyInductiveKeyPath<Root, Value>` as type-erased wrapper~~; retire the 3-param enum *(erased struct later removed in 0.2.9)*
- [x] ~~Update `DependentTypes` extension to use `First` instead of `Next`~~ *(superseded — `DependentTypes` never referenced the first hop)*
- [x] Retire `InductiveTypes` protocol
- [x] Update `#inductive` macro to always emit
      `InductiveKeyPath.Branch(step:, tail: InductiveKeyPath.Branch(step:, tail: InductiveKeyPath.Leaf(step:)))`
- [x] ~~Return type of `#inductive` is `AnyInductiveKeyPath<Root, Value>`~~ *(superseded — `#inductive` returns the concrete GADT type; `AnyInductiveKeyPath` was never built, see status note)*
- [x] Add tests: path constructed without `any` or heap allocation
- [x] Add tests: `InductiveKeyPath.Branch.keyPath` matches the composed Swift `KeyPath`
- [x] Confirm existing tests still pass

---

## Part IIa — The General Pattern: Free Category over `InductiveStep`

### 2a.1 The Core Abstraction

The `InductiveKeyPath.Leaf`/`InductiveKeyPath.Branch` pattern is not specific to
`KeyPath`. The inductive structure — a `Leaf` wrapping a single step, a `Branch`
pairing a step with a statically-typed tail — is the general construction of a
**free category** over any composable step type. Every inductive optic in the plan
series (`InductiveKeyPath`, `InductiveCasePath`, `InductiveWritableKeyPath`) is an
instance of this same construction.

Define a step protocol:

```swift
public protocol InductiveStep<Root, Value> {
    associatedtype Root
    associatedtype Value
}
```

The generic GADT constructors are then:

```swift
public struct InductiveLeaf<S: InductiveStep>: InductiveElement {
    public typealias Root  = S.Root
    public typealias Value = S.Value
    public let step: S
}

public struct InductiveBranch<S: InductiveStep, Tail: InductiveElement>: InductiveElement
    where S.Value == Tail.Root
{
    public typealias Root  = S.Root
    public typealias Value = Tail.Value
    public let step: S
    public let tail: Tail
}
```

`InductiveKeyPath.Leaf<Root, Value>` and `InductiveKeyPath.Branch<Root, Next, Tail>`
from Part II are specializations of this generic construction with `S = KeyPath<Root, Value>`
and `S = KeyPath<Root, Next>` respectively.

### 2a.2 Specializations Across the Plan Series

Each plan's optic type specializes the same two generic constructors with a different
step type:

| Step type `S` | Leaf type | Branch type | Type-erased form |
|---|---|---|---|
| `KeyPath<Root, Value>` | `InductiveKeyPath.Leaf` | `InductiveKeyPath.Branch` | `AnyInductiveKeyPath<Root, Value>` |
| `CaseKeyPath<Root, Value>` | `InductiveCasePath.Leaf` | `InductiveCasePath.Branch` | `AnyInductiveCasePath<Root, Value>` |
| `WritableKeyPath<Root, Value>` | `InductiveWritableKeyPath.Leaf` | `InductiveWritableKeyPath.Branch` | `AnyInductiveWritableKeyPath<Root, Value>` |

Plans 2–4 each introduce a new step type. The `InductiveLeaf`/`InductiveBranch` generic
structs are shared — no per-plan re-implementation of the inductive spine.

### 2a.3 Semantic Operations Are Step-Specific

The generic `InductiveLeaf`/`InductiveBranch` structs carry only structural information
(`step`, `tail`). Semantic operations are added via conditional conformances
or protocols specific to each step type:

- `KeyPath<Root, Value>` steps → `var keyPath: KeyPath<Root, Value>` via `appending(path:)`
- `CaseKeyPath<Root, Value>` steps → `func preview(_ root: Root) -> Value?` and `func review(_ value: Value) -> Root`
- `WritableKeyPath<Root, Value>` steps → `func get`, `func set`, `func modify`

The inductive spine is reused; the semantic interpretation of each step type is
defined once per step type, not per optic.

### 2a.4 The Type-Erased Form

For each optic, the type-erased form wraps `any InductiveElement<Root, Value>` conforming
to the optic's semantic protocol:

```swift
// AnyInductiveKeyPath<Root, Value> — type-erased KeyPath-step path
public struct AnyInductiveKeyPath<Root, Value>: InductiveKeyPathElement {
    private let _base: any InductiveKeyPathElement<Root, Value>
    public var keyPath: KeyPath<Root, Value> { _base.keyPath }
    // Hashable via componentKeyPaths; heap-allocates at the erasure site.
}
```

This pattern applies uniformly: `AnyInductiveCasePath<Root, Value>`,
`AnyInductiveWritableKeyPath<Root, Value>` etc. are all 2-param type-erased wrappers
over their respective GADT constructors. The `Next` type parameter appears only in
the concrete GADT constructors (`InductiveKeyPath.Branch<Root, Next, Tail>`) where it
carries real static type information.

### 2a.5 The Composition Lattice Revisited

Under the `InductiveStep` framing, mixed-optic composition is natural: composing a
chain of `KeyPath` steps with a chain of `CaseKeyPath` steps produces a path whose
step type changes at the composition boundary. The composition lattice (§5.7) is
determined by the step types of the two operands:

- `KeyPath` ∘ `KeyPath` → `KeyPath` (total getter)
- `KeyPath` ∘ `CaseKeyPath` → `AffineTraversal` (partial, 0 or 1 focus)
- `CaseKeyPath` ∘ `CaseKeyPath` → `CasePath` (still a prism — review direction stays total)

A macro could in principle derive the composition rules automatically from
`InductiveStep` conformances rather than enumerating them explicitly.

---

## Part III — The Path Algebra in the GADT Encoding

### 3.1 The Problem

The current path algebra (`isSuperpath`, `isSubpath`, `~=`, `Hashable`) is
implemented via `componentKeyPaths: [String]`. This uses `Array` — a
heap-allocated type — and is therefore unavailable in Embedded Swift. The GADT
encoding enables a different strategy: compute relationships **structurally,
by recursing through the type**. No array construction is needed.

### 3.2 Structural Superpath Computation

The superpath relation `P.isSuperpath(of: Q)` holds when every component of `P`
is an initial prefix of `Q`. This can be computed by peeling one name from
each path simultaneously, without materialising a `[String]` array:

```swift
// Protocol method: check whether head of self matches the given name, then
// continue the check with the remaining tail.
// The continuation receives the "rest of self after dropping the first hop."
// This indirection is needed because _dropFirstThen returns a different
// concrete type at each depth — we avoid materialising that type by passing
// the check as a closure into the element.
public protocol InductiveKeyPathElement<Root, Value> {
    // ...
    var _firstComponent: String { get }
    func _dropFirstThen<R>(_ body: (some InductiveKeyPathElement) -> R) -> R
    func _checkPrefix<Other: InductiveKeyPathElement>(
        against other: Other,
        depth: Int
    ) -> Bool where Other.Root == Root
}

extension InductiveKeyPath.Leaf {
    public var _firstComponent: String { name }
    public func _dropFirstThen<R>(_ body: (InductiveKeyPath.Leaf<Root, Value>) -> R) -> R {
        body(self)  // leaf is its own terminal; caller guards on depth
    }
    public func _checkPrefix<Other: InductiveKeyPathElement>(
        against other: Other, depth: Int
    ) -> Bool where Other.Root == Root {
        other._firstComponent == name
    }
}

extension InductiveKeyPath.Branch {
    public var _firstComponent: String { name }
    public func _dropFirstThen<R>(_ body: (Tail) -> R) -> R {
        body(tail)   // tail is concretely typed — no allocation
    }
    public func _checkPrefix<Other: InductiveKeyPathElement>(
        against other: Other, depth: Int
    ) -> Bool where Other.Root == Root {
        guard other._firstComponent == name else { return false }
        return other._dropFirstThen { tail in
            self.tail._checkPrefix(against: tail, depth: depth + 1)
        }
    }
}
```

**Note**: `String` equality is value-based (not identity-based like `AnyKeyPath`),
matching the semantics of `componentKeyPaths`-based comparison. For truly
embedded targets where even `String` allocation is prohibited, see §3.5.

### 3.3 Embedded Path Algebra Strategy

Three tiers of embedding depth, from most to least permissive:

1. **`[String]`-based (full Swift, current)** — `componentKeyPaths` materialises
   a heap `Array` of heap `String` values. Correct and simple; not usable on
   bare-metal embedded.
2. **Structural recursion (§3.2)** — `_checkPrefix`/`_dropFirstThen` avoid the
   `Array` allocation. `String` values are still heap-allocated. Sufficient for
   embedded targets that permit heap `String` but not heap `Array`.
3. **`StructuralProduct<StaticString, ...>` (§3.5)** — component names stored as
   `StaticString` (compile-time constant, stack pointer); no `String` or `Array`
   heap allocation. Requires integration with `compositional-ai/macros` for the
   `StructuralProduct` type.

The full runtime path algebra (`classify`, `>=~`, `<=~`) remains available
in non-embedded builds. Embedded builds may stop at tier 2 or 3 depending
on their heap constraints.

### 3.4 Phase B Checklist — Embedded Path Algebra  *(Plan 6)*

**Goal**: Implement structural superpath/subpath comparison without `Array` or
heap allocation.

**Milestone gate**: `isSuperpath` and `isSubpath` work on `InductiveKeyPath.Branch`/`InductiveKeyPath.Leaf`
values without materialising a `[String]` array.

- [ ] Add `_firstComponent: String` to `InductiveKeyPathElement`
- [ ] Add `_dropFirstThen<R>(_:)` to `InductiveKeyPathElement`
- [ ] Add `_checkPrefix(against:depth:)` to `InductiveKeyPathElement`
- [ ] Implement all three on `InductiveKeyPath.Leaf` and `InductiveKeyPath.Branch`
- [ ] Add default `isSuperpath(of:)` / `isSubpath(of:)` via `_checkPrefix`
- [ ] Guard `componentKeyPaths` and `Array`-based operations under
      `#if !EMBEDDED_SWIFT` (or equivalent)
- [ ] Verify `~=` and `Hashable` still work in non-embedded via `componentKeyPaths`
- [ ] Define embedded-only `~=` using `_checkPrefix` (mutual prefix → equal)
- [ ] Tests: path comparison on 1-, 2-, 3-hop GADT paths without Array materialisation
- [ ] Tests: unrelated paths return false; proper prefix/suffix return correctly

### 3.5 `StructuralProduct<String, ...>` for Fully Embedded Targets  *(macros integration)*

When integrated into `compositional-ai/macros`, the `[String]` component
representation can be replaced with a `StructuralProduct<String, Tail.Components>`
associated type that encodes the path length **statically in the type**, with zero
heap allocation even for the individual component values.

The protocol gains a `Components` associated type:

```swift
public protocol InductiveKeyPathElement<Root, Value>: ... {
    associatedtype Root
    associatedtype Value
    associatedtype Components   // NEW: statically-typed product of names
    var keyPath: KeyPath<Root, Value> { get }
    var componentKeyPaths: [String] { get }  // erasure; kept for cross-type algebra operators
}

// InductiveKeyPath.Leaf.Components  = String
// InductiveKeyPath.Branch.Components = StructuralProduct<String, Tail.Components>
// AnyInductiveKeyPath<Root, Value>.Components = [String]  (erased)
```

For bare-metal targets where even `String` heap allocation is prohibited,
`String` is replaced by `StaticString` — a pointer to compile-time constant
data. Macro-generated property names are always compile-time constants,
so `StaticString` is always available at macro expansion time:

```swift
// Fully embedded — zero heap, zero dynamic allocation:
// InductiveKeyPath.Leaf.Components  = StaticString
// InductiveKeyPath.Branch.Components = StructuralProduct<StaticString, Tail.Components>
```

The prefix relation then operates by recursing through `StructuralProduct`
structurally rather than iterating a `[String]` array, and is naturally
implemented by the same `_checkPrefix`/`_dropFirstThen` pattern from §3.2
(just using `StaticString` comparison instead of `String`).

**Integration note**: `componentKeyPaths: [String]` is a per-value instance property,
but for GADT values the array is small and computed lazily. The cross-system
operators (`>=~`, `<=~`, `~=`) that compare `componentKeyPaths` sequences
continue to work unchanged even when GADT paths carry a typed `StructuralProduct` internally.

---

## Part IV — The Two-Tier Strategy

### 4.1 GADT Constructors and Type-Erased Form

The two concrete forms serve different purposes and coexist:

```mermaid
graph TD
    P["Protocol Layer (shared)<br/>InductiveKeyPathElement&lt;Root, Value&gt;<br/>+ match, keyPath, _firstComponent, _dropFirstThen, isSuperpath ..."]
    G["GADT Constructors<br/>InductiveKeyPath.Leaf<br/>InductiveKeyPath.Branch<br/>No any, no heap<br/>Unique type per path"]
    TE["Type-Erased Form<br/>AnyInductiveKeyPath&lt;R,V&gt;<br/>Wraps any InductiveKeyPathElement<br/>Heap at erasure site<br/>Heterogeneous storage"]
    P --> G
    P --> TE
```

### 4.2 The `some` Unification

Both representations conform to `InductiveKeyPathElement<Root, Value>`. Code
that does not need to store paths in a collection can be written against the
protocol and work with either representation:

```swift
// Works with AnyInductiveKeyPath<...> (erased) AND InductiveKeyPath.Branch<...> (GADT):
func get<P: InductiveKeyPathElement>(from root: P.Root, via path: P) -> P.Value {
    root[keyPath: path.keyPath]
}

// Opaque return type — hides the concrete GADT type from callers:
func makePath() -> some InductiveKeyPathElement<Company, Hub> {
    #inductive(\Company.division.region.hub)  // expands to InductiveKeyPath.Branch<...>
}
```

### 4.3 When Each Form Is Appropriate

| Scenario | Use |
|---|---|
| Any target, static types known at use site | GADT constructors (`InductiveKeyPath.Branch`/`InductiveKeyPath.Leaf`) |
| Embedded Swift target | GADT constructors (only valid form; no heap) |
| Storing paths in `[AnyHashable: Handler]` dict | `AnyInductiveKeyPath<Root, Value>` (type-erased) |
| Protocol-generic code, no storage | Either (use `some InductiveKeyPathElement`) |
| `@Lens` macro expansion | Always emits GADT constructors |
| Type-level path reification (`DependentTypes`) | Either; same protocol surface |

### 4.4 Macro Output

The `#inductive` and `@Lens` macros always emit the GADT constructor form:

```swift
// #inductive expansion — pseudocode:
// emit InductiveKeyPath.Branch(step:, tail: InductiveKeyPath.Branch(step:, tail: InductiveKeyPath.Leaf(step:)))
// Return type: AnyInductiveKeyPath<Root, Value>
```

To obtain a type-erased `AnyInductiveKeyPath<Root, Value>` for storage, wrap explicitly:

```swift
let erased = AnyInductiveKeyPath(#inductive(\Company.division.region.hub))
```

This makes heap allocation explicit at the call site rather than hidden inside a
macro expansion or enum constructor.

---

## Part V — The InductiveOptics Extension

### 5.1 Rationale for the Rename

The current package name `InductiveKeyPath` accurately describes what the package
contains today — an inductive representation of key paths. Once the full optics
hierarchy (prisms, traversals, isos) is added, the name undersells the package's
scope. The target name is **`InductiveOptics`**.

The type name `InductiveKeyPath` is **not renamed** — it is the correct Swift-
idiomatic name for the product-type optic, mirroring the Swift standard library's
`KeyPath` and PointFree's `CasePath` naming convention.

### 5.2 The Optics Hierarchy

The full hierarchy, in Swift naming:

```mermaid
graph TD
    Base["InductiveKeyPathElement<br/>base protocol, shared by all optics"]
    KP["InductiveKeyPath&lt;R,V&gt;<br/>product access, read-only — Getter, type-erased"]
    WKP["InductiveWritableKeyPath&lt;R,V&gt;<br/>product access, read+write — Lens, type-erased"]
    CP["InductiveCasePath&lt;R,V&gt;<br/>sum access, may fail — Prism, type-erased"]
    AT["InductiveAffineTraversal<br/>product+sum, 0 or 1 target — AffineTraversal"]
    T["InductiveTraversal<br/>0..n targets — Traversal"]
    Base --> KP
    KP --> WKP
    Base --> CP
    Base --> AT
    Base --> T
```

The naming follows the Swift convention: use the Swift-native concept name where
one exists (`KeyPath`, `CasePath`), and the FP concept name where no Swift native
exists (`AffineTraversal`, `Traversal`).

### 5.3 InductiveCasePath — Prisms

A `Prism<S, A>` focuses on one case of a sum type (enum). It has two irreducible
operations:

- `preview: S → A?` — try to extract the focused value (may fail if wrong case)
- `review: A → S` — construct the sum type from the focused value (always succeeds)

**Plan 1 design decision**: `InductiveCasePath<Root, Next, Value>` uses the same
two-tier architecture established for `InductiveKeyPath`. Rather than storing
`preview`/`review` closures directly, it uses `CaseKeyPath<Root, Value>` =
`KeyPath<Case<Root>, Case<Value>>` as the step representation:

1. **Layer 1 — CasePathable normalization** (Plan 1, complete): `CasePathable` and its
   `AllCasePaths` associated type normalize enum cases into `CaseKeyPath` values — the same
   normalization the Swift compiler provides for struct fields via `KeyPath`. `CaseKeyPath`
   produces `CaseKeyPath` values whose string names sit in the same
   `componentKeyPaths: [String]` arrays as lens step names.

2. **Layer 2 — InductiveCasePath inductive structure** (Plan 2): Built over `CaseKeyPath`
   steps using the same `InductiveLeaf`/`InductiveBranch` generic constructors from Part IIa:

```swift
// Plan 2 — CaseKeyPath as InductiveStep; same GADT pattern as KeyPath:
// InductiveCasePath.Leaf<Root, Value>  = InductiveLeaf<CaseKeyPath<Root, Value>>
// InductiveCasePath.Branch<Root, Next, Tail: InductiveElement>
//     = InductiveBranch<CaseKeyPath<Root, Next>, Tail>

// Type-erased 2-param form for storage (parallel to AnyInductiveKeyPath<Root, Value>):
public struct AnyInductiveCasePath<Root, Value>: InductiveCasePathElement { ... }
// CaseKeyPath<Root, Next> = KeyPath<Case<Root>, Case<Next>>
// Both step types contribute string names to componentKeyPaths — the array stays uniform
```

The `preview`/`review` operations are derived from `CaseKeyPath` at runtime rather than
stored as closures. `CasePathable`'s `AllCasePaths` provides the `review` side (embed);
the `CaseKeyPath`'s `@dynamicMemberLookup` subscript provides the `preview` side (extract).

**Note on `any` in the branch case**: Same situation as `InductiveKeyPath` — Swift enum
cases cannot introduce per-case type parameters, so the child's `ChildNext` is erased by
`any InductiveCasePathElement<Next, Value>`. The GADT encoding uses
`InductiveCasePath.Leaf`/`InductiveCasePath.Branch` (equivalently,
`InductiveLeaf<CaseKeyPath<...>>`/`InductiveBranch<CaseKeyPath<...>, ...>` from Part IIa)
to eliminate this existential. The 3-param `InductiveCasePath<Root, Next, Value>` enum is
retired in favour of a 2-param type-erased `AnyInductiveCasePath<Root, Value>` on the same
pattern as `AnyInductiveKeyPath`.

#### The `@Prism` Macro (Plan 2)

`@Prism` generates both layers. Layer 1 provides the normalization foundation; Layer 2
provides the value-level algebra. The `Cases` namespace contains the `InductiveCasePath`
statics:

```swift
@Prism
enum NetworkError {
    case timeout(Duration)
    case notFound(URL)
    case serverError(Int, String)
}

// Layer 1 — CasePathable normalization (generated by @Prism):
extension NetworkError: CasePathable {
    struct AllCasePaths {
        var timeout:     AnyCasePath<NetworkError, Duration>       { ... }
        var notFound:    AnyCasePath<NetworkError, URL>            { ... }
        var serverError: AnyCasePath<NetworkError, (Int, String)>  { ... }
    }
    static var allCasePaths: AllCasePaths { .init() }
}

// Layer 2 — {CaseName}Path structs (generated by @Prism, Plan 2.8+):
extension NetworkError {
    public struct TimeoutPath: DependentTypes {
        public static let value = InductiveCasePath.Leaf<NetworkError, Duration>(
            casePath: \NetworkError.Cases.timeout, name: "timeout"
        )
    }
    public struct NotFoundPath: DependentTypes {
        public static let value = InductiveCasePath.Leaf<NetworkError, URL>(
            casePath: \NetworkError.Cases.notFound, name: "notFound"
        )
    }
    public struct ServerErrorPath: DependentTypes {
        public static let value = InductiveCasePath.Leaf<NetworkError, (Int, String)>(
            casePath: \NetworkError.Cases.serverError, name: "serverError"
        )
    }
}
```

### 5.4 InductiveWritableKeyPath — Lenses

`InductiveKeyPath` is currently read-only (wraps `KeyPath`, not `WritableKeyPath`).
The full Lens requires both `get` and `set`/`modify`:

```swift
public struct InductiveWritableKeyPath<Root, Value> {
    public let readPath:  AnyInductiveKeyPath<Root, Value>   // type-erased; carries path algebra
    public let writePath: WritableKeyPath<Root, Value>

    public func get(_ root: Root) -> Value {
        root[keyPath: readPath.keyPath]
    }
    public func set(_ root: inout Root, to value: Value) {
        root[keyPath: writePath] = value
    }
    public func modify(_ root: inout Root, _ f: (inout Value) -> Void) {
        f(&root[keyPath: writePath])
    }
}
```

The `readPath` carries the full inductive structure (and thus the path algebra);
the `writePath` is the Swift-native mutable handle.

### 5.5 InductiveAffineTraversal — Optional Chaining

An affine traversal focuses on **0 or 1** targets. It arises naturally when
composing a lens with a prism (or from optional property access `?.`):

```swift
public struct InductiveAffineTraversal<Root, Next, Value> {
    public let preview: (Root) -> Value?
    public let set:     (Root, Value) -> Root
    // Inductive prefix path (to the optional boundary):
    public let prefixPath: InductiveKeyPath<Root, Next, ???>
}
```

Affine traversals are not independently constructed; they are produced by
composing a `InductiveKeyPath` with an `InductiveCasePath` (see §5.7).

### 5.6 InductiveTraversal — Collection Focus

A traversal focuses on **0 or more** elements. It is structurally different from
lenses and prisms because it introduces fan-out. The natural representation is:

```swift
public struct InductiveTraversal<Root, Collection: Swift.Collection, Element>
    where Collection.Element == Element
{
    // The lens path to the collection:
    public let collectionPath: InductiveKeyPath<Root, ???, Collection>
    // How to reconstruct Root with a new collection:
    public let setCollection:  (Root, Collection) -> Root
    // The operations derived from these:
    public func getAll(_ root: Root) -> Collection { ... }
    public func setAll(_ root: Root, _ elements: [Element]) -> Root { ... }
    public func over(_ root: Root, _ f: (Element) -> Element) -> Root { ... }
}
```

The `@Traversal` macro attaches to a property of collection type:

```swift
struct Team {
    @Traversal var members: [Member]
}
// Generates: static let membersTraversal: InductiveTraversal<Team, [Member], Member>
```

### 5.7 The Composition Lattice

Optics compose via `then(_:)` methods. The return type encodes the composition
rule — the compiler enforces the lattice:

| Left `∘` Right | Result |
|---|---|
| `InductiveKeyPath ∘ InductiveKeyPath` | `InductiveKeyPath` |
| `InductiveKeyPath ∘ InductiveWritableKeyPath` | `InductiveWritableKeyPath` |
| `InductiveKeyPath ∘ InductiveCasePath` | `InductiveAffineTraversal` |
| `InductiveCasePath ∘ InductiveKeyPath` | `InductiveAffineTraversal` |
| `InductiveCasePath ∘ InductiveCasePath` | `InductiveAffineTraversal` |
| `InductiveAffineTraversal ∘ InductiveKeyPath` | `InductiveAffineTraversal` |
| `InductiveAffineTraversal ∘ InductiveCasePath` | `InductiveAffineTraversal` |
| `* ∘ InductiveTraversal` | `InductiveTraversal` |
| `InductiveTraversal ∘ *` | `InductiveTraversal` |

Protocol extension methods:

```swift
extension InductiveKeyPath {
    public func then<KP: InductiveKeyPath<Value, ?, ?>>(
        _ other: KP
    ) -> some InductiveKeyPath<Root, ?, KP.Value> { ... }

    public func then<CP: InductiveCasePath<Value, ?, ?>>(
        _ prism: CP
    ) -> some InductiveAffineTraversal<Root, ?, CP.Value> { ... }
}
```

### 5.8 The Optic Protocol Hierarchy

The concrete types are backed by an optic protocol hierarchy. Protocols carry no
`Next` — they operate at the `(Root, Value)` level:

```swift
public protocol Getter<Root, Value> {
    associatedtype Root
    associatedtype Value
    func get(_ root: Root) -> Value
}

public protocol Setter<Root, Value>: Getter {
    func set(_ root: inout Root, to value: Value)
    func modify(_ root: inout Root, _ f: (inout Value) -> Void)
}

public protocol Lens<Root, Value>: Setter { }   // Getter + Setter (product type)

public protocol Prism<Root, Value> {
    func preview(_ root: Root) -> Value?
    func review(_ value: Value) -> Root
}

public protocol AffineTraversal<Root, Value> {
    func preview(_ root: Root) -> Value?
    func set(_ root: Root, _ value: Value) -> Root
}

public protocol Traversal<Root, Value> {
    func getAll(_ root: Root) -> [Value]
    func setAll(_ root: Root, _ values: [Value]) -> Root
    func over(_ root: Root, _ f: (Value) -> Value) -> Root
}
```

`InductiveKeyPath` conforms to `Getter`. `InductiveWritableKeyPath` conforms to
`Lens`. `InductiveCasePath` conforms to `Prism`. `InductiveAffineTraversal`
conforms to `AffineTraversal`. `InductiveTraversal` conforms to `Traversal`.

The `Next` type parameter lives in the concrete types, not in the protocols. The
protocols are the clean public interface; the concrete types carry the inductive
structure that enables the path algebra.

### 5.9 The Macro System for InductiveOptics

Each macro generates both the Layer 1 protocol normalization and the Layer 2 value-level
inductive structure:

```text
@Lens              on a struct property  → (Plan 3) Layer 1: WritableLensTypes conformance
                                                    Layer 2: InductiveWritableKeyPath statics

@Prism             on an enum            → (Plan 2) Layer 1: CasePathable conformances
                                                    Layer 2: {CaseName}Path: DependentTypes structs
                                                             directly on enum extension (Plan 2.8+)

@Traversal         on a collection field → (Plan 4) Layer 1: TraversalTypes conformance
                                                    Layer 2: InductiveTraversal static

@Lens(keyPath:)    existing              → (Plan 2.8) single DependentTypes<GADT> conformance;
                                                       D = InductiveKeyPath.Leaf or Branch
@Prism(casePath:)  new                  → (Plan 2.8) single DependentTypes<GADT> conformance;
                                                       D = InductiveCasePath.Leaf or Branch
```

### 5.10 Phase C Checklist — InductiveCasePath / Prisms  *(Plan 2 + Plan 3)*

**Goal**: Implement `InductiveCasePath` (Plan 2) and the `@Prism` macro (Plan 2);
compose with `InductiveKeyPath` to produce `InductiveAffineTraversal` (Plan 3).

**Milestone gate**: A `@Prism`-annotated enum compiles; `preview` and `review`
work correctly; `InductiveCasePath` composed with `InductiveKeyPath` produces
an `InductiveAffineTraversal`.

- [ ] Define `InductiveCasePath<Root, Next, Value>` struct
- [ ] Add `Prism` protocol; make `InductiveCasePath` conform
- [ ] Implement `@Prism` macro: generates `Cases` namespace with one static per case
- [ ] Handle multi-value associated types (tuple wrapping)
- [ ] Handle zero-value cases (unit/Void)
- [ ] Handle generic enum cases
- [ ] Add `then(_:)` on `InductiveKeyPath` returning `InductiveAffineTraversal`
- [ ] Add `then(_:)` on `InductiveCasePath` returning `InductiveAffineTraversal`
- [ ] Tests: preview/review round-trip law for each generated case path
- [ ] Tests: composition `lens.then(prism)` produces correct AffineTraversal

### 5.11 Phase D Checklist — InductiveWritableKeyPath / Lenses  *(Plan 4)*

**Goal**: Add write/modify operations to the keypath-based optics.

- [ ] Define `InductiveWritableKeyPath<Root, Next, Value>` struct
- [ ] Add `Setter` and `Lens` protocols; make `InductiveWritableKeyPath` conform
- [ ] Update `@Lens` macro (or add it) to generate `InductiveWritableKeyPath` for
      `var` properties and `InductiveKeyPath` for `let` properties
- [ ] `#inductive` macro: accept `WritableKeyPath` literals; emit `InductiveWritableKeyPath`
- [ ] Tests: set / modify round-trip lens laws (get∘set, set∘get, set∘set)

### 5.12 Phase E Checklist — InductiveTraversal  *(Plan 5)*

**Goal**: Implement collection traversals.

- [ ] Define `InductiveTraversal<Root, Collection, Element>` struct
- [ ] Add `Traversal` protocol; make `InductiveTraversal` conform
- [ ] Implement `over`, `getAll`, `setAll`
- [ ] `@Traversal` macro on collection-typed properties
- [ ] Tests: traversal over `[T]`, `Set<T>`, custom `Sequence`
- [ ] Tests: composition `lens.then(traversal)` = traversal

### 5.13 Phase F Checklist — Composition Lattice  *(Plan 6)*

**Goal**: Implement all `then(_:)` compositions as protocol extensions.

- [ ] `InductiveKeyPath.then(InductiveKeyPath)` → `InductiveKeyPath`
- [ ] `InductiveKeyPath.then(InductiveWritableKeyPath)` → `InductiveWritableKeyPath`
- [ ] `InductiveKeyPath.then(InductiveCasePath)` → `InductiveAffineTraversal`
- [ ] `InductiveCasePath.then(InductiveKeyPath)` → `InductiveAffineTraversal`
- [ ] `InductiveCasePath.then(InductiveCasePath)` → `InductiveAffineTraversal`
- [ ] `InductiveAffineTraversal.then(InductiveKeyPath)` → `InductiveAffineTraversal`
- [ ] `InductiveAffineTraversal.then(InductiveCasePath)` → `InductiveAffineTraversal`
- [ ] `*.then(InductiveTraversal)` → `InductiveTraversal`
- [ ] `InductiveTraversal.then(*)` → `InductiveTraversal`
- [ ] Tests: all 9 composition combinations
- [ ] Tests: associativity of composition (3-way chains)

### 5.14 Phase G Checklist — Package Rename to InductiveOptics  *(Plan 6)*

**Goal**: Rename the Swift package and module without breaking the type names.

- [ ] Update `Package.swift`: `name: "InductiveOptics"`, product names
- [ ] Update `import InductiveKeyPath` → `import InductiveOptics` in all sources
- [ ] Update module name in macro `#externalMacro` references
- [ ] Update DocC documentation root
- [ ] Update README and Vision.md references
- [ ] Tag a semver version bump (minor or major depending on API surface changes)

---

## Part VI — The Structural Type Foundation

### 6.1 The Three Structural Types

The `compositional-ai/macros` package defines three structural type constructors
that cover the space of Swift types:

| Type | Mathematical name | Swift examples |
|---|---|---|
| `StructuralProduct<A, B>` | `A × B` (and) | `struct`, `tuple` |
| `StructuralSum<A, B>` | `A + B` (or) | `enum` with two cases |
| `StructuralExponential<A, B>` | `B^A = A → B` | function, closure |

Together they make Swift types into a **bicartesian closed category**: products
give the cartesian structure, sums the cocartesian structure, exponentials the
closure.

### 6.2 Optics as Structural Morphisms

Each optic type arises from focusing on one structural component:

| Optic | Source structure | Form |
|---|---|---|
| `InductiveKeyPath` (Getter) | `StructuralProduct` | `StructuralExponential<S, A>` |
| `InductiveWritableKeyPath` (Lens) | `StructuralProduct` | `S → Store<A, S>` = `StructuralExponential<S, StructuralProduct<A, StructuralExponential<A, S>>>` |
| `InductiveCasePath` (Prism) | `StructuralSum` | pair `(StructuralExponential<S, A?>, StructuralExponential<A, S>)` |
| `InductiveAffineTraversal` | `StructuralProduct × StructuralSum` | `S → Either<S, (A, A → S)>` |
| `InductiveTraversal` | Product to collection | functor-mapped exponential |

**Key insight**: a `Getter` IS a `StructuralExponential`. A `Lens` IS a
`StructuralExponential` into the Store comonad (itself a `StructuralProduct`).
Optics are not arbitrary functions — they are **lawful exponentials** whose
law-abiding nature is guaranteed by macro generation from the structural type.

### 6.3 Lenses as StructuralExponential

The Store comonad formulation makes the connection precise:

```text
Store<A, S> = A × (A → S)
           = StructuralProduct<A, StructuralExponential<A, S>>

Lens<S, A>  = S → Store<A, S>
           = StructuralExponential<S, StructuralProduct<A, StructuralExponential<A, S>>>
```

A `Lens` is an exponential from `S` into the product of the focused value `A`
with its setter exponential `A → S`. This is why lenses are comonadic: `Store`
is a comonad, and lenses are coalgebras of `Store`.

**Consequence**: `StructuralExponential<S, A>` is the correct semantic type for
a `Getter`; adding the setter (`A → S`) to the codomain yields a `Lens`. The
optic protocols extend `StructuralExponential` with the appropriate additional
structure.

### 6.4 The Macro as Structural Analyzer

Because macros have access to the full type structure at expansion time, a macro
annotated on a struct can:

1. Identify each stored property as a `StructuralProduct` projection
2. Generate a lawful `InductiveKeyPath` (Getter) for each projection
3. If the property is `var`, generate a lawful `InductiveWritableKeyPath` (Lens)

Similarly, a macro on an enum can:

1. Identify each case as a `StructuralSum` injection/partial-projection
2. Generate a lawful `InductiveCasePath` (Prism) per case

The **laws are free** from structural derivation: a projection derived from
`StructuralProduct` satisfies the lens laws by construction; a case extraction
derived from `StructuralSum` satisfies the prism laws by construction. No
runtime law-checking or user annotation is needed.

### 6.5 The DependentTypes Correspondence Revisited

From `VisionSupplement.md` §7.2:

```mermaid
graph TD
    DT["DependentTypes&lt;KeyPath&lt;Root, Value&gt;&gt;"]
    IP["InductivePath (= InductiveKeyPath)"]
    DT -->|"specialize D to KeyPath; add Tail, step, componentKeyPaths"| IP
```

Extended to the full optic hierarchy:

```mermaid
graph TD
    DT1["DependentTypes&lt;StructuralExponential&lt;S, A&gt;&gt;"]
    IKP["InductiveKeyPath — product projection chain"]
    DT1 -->|"specialize to Getter"| IKP

    DT2["DependentTypes&lt;StructuralExponential&lt;S, Store&lt;A,S&gt;&gt;&gt;"]
    IWKP["InductiveWritableKeyPath"]
    DT2 -->|"specialize to Lens"| IWKP

    DT3["DependentTypes&lt;StructuralProduct&lt;StructuralExponential&lt;S,A?&gt;, StructuralExponential&lt;A,S&gt;&gt;&gt;"]
    ICP["InductiveCasePath"]
    DT3 -->|"specialize to Prism"| ICP
```

Each optic IS a `DependentTypes` instance for the appropriate structural type.
`@Lens` is the term former for `InductiveKeyPath`; `@Prism` is the term
former for `InductiveCasePath`; and so on.

### 6.6 Phase H Checklist — StructuralType Integration

**Goal**: Ground the optic macro system in the `StructuralProduct/Sum/Exponential`
type system from the macros package.

- [ ] Import `StructuralProduct`, `StructuralSum`, `StructuralExponential` from
      the macros package into `InductiveOptics`
- [ ] Define `DependentTypes` conformances for each optic type keyed on the
      appropriate structural type
- [ ] Update `@Lens` macro to analyze `StructuralProduct` structure rather than
      raw property declarations
- [ ] Update `@Prism` macro to analyze `StructuralSum` structure
- [ ] Verify law-satisfaction claims via macro-generated law-checking static
      assertions (compile-time, not runtime)
- [ ] Document the correspondence table (§6.5) in DocC

---

## Part VII — Formal Properties Extended

The formal properties P1–P8 from `VisionSupplement.md` §9 continue to hold for
the GADT encoding. The following additional properties apply to the full optics
system:

**P9 — GADT round-trip**
For every `InductiveKeyPath.Leaf<Root, Value>` with step `kp`:

```swift
InductiveKeyPath.Leaf(step: kp).keyPath == kp
```

For every `InductiveKeyPath.Branch<Root, Next, Tail>` with step `s` and tail `t`:

```swift
InductiveKeyPath.Branch(step: s, tail: t).keyPath == s.appending(path: t.keyPath)
```

**P10 — No heap allocation (embedded)**
For every path constructed via `#inductive` on an embedded target, no heap
allocation occurs during construction, access, or comparison.

**P11 — Prism round-trip (preview∘review)**
For every `InductiveCasePath.Leaf<Root, Value>` or `InductiveCasePath.Branch<Root, Next, Value>` and every `a: Value`:

```swift
casePath.preview(casePath.review(a)) == .some(a)
```

**P12 — Prism round-trip (review∘preview)**
For every `InductiveCasePath.Leaf<Root, Value>` or `InductiveCasePath.Branch<Root, Next, Value>` and every `s: Root` where
`casePath.preview(s) != nil`:

```swift
casePath.review(casePath.preview(s)!) == s  (up to structural equality)
```

**P13 — Lens get∘set**
For every `InductiveWritableKeyPath<Root, Next, Value>`, every `s: Root`, and
every `a: Value`:

```swift
lens.get(lens.set(s, a)) == a
```

**P14 — Lens set∘get**

```swift
lens.set(s, lens.get(s)) == s
```

**P15 — Lens set∘set**
For every `a1, a2: Value`:

```swift
lens.set(lens.set(s, a1), a2) == lens.set(s, a2)
```

**P16 — Composition type correctness**
For every composition `opticA.then(opticB)`, the static type of the result
matches the composition lattice table in §5.7. The compiler enforces this
structurally; no runtime check is needed.

**P17 — Structural law satisfaction**
Every optic generated by a macro from a `StructuralProduct` or `StructuralSum`
type satisfies P11–P15 without runtime verification. The laws hold by
construction.

---

## Part VIII — Summary of Development Phases

| Phase | Description | Key Deliverable | Depends On |
|---|---|---|---|
| **A** | GADT Encoding | `InductiveKeyPath.Leaf`, `InductiveKeyPath.Branch`, updated protocol, `Match` discriminator, `fold`/`accept` protocol requirements, `@BorrowedWitness` macro (see status note above) | None |
| **B** | Embedded Path Algebra | Structural superpath/subpath, no heap | A |
| **C** | InductiveCasePath / Prisms | Prism type, `@Prism` macro, `Cases` namespace | A |
| **D** | InductiveWritableKeyPath / Lenses | Write/modify, Lens protocol | A |
| **E** | InductiveTraversal | Collection traversal, `@Traversal` macro | A, D |
| **F** | Composition Lattice | All `then(_:)` combinations | A, C, D, E |
| **G** | Package Rename | `InductiveOptics` module name | F |
| **H** | StructuralType Integration | `StructuralProduct/Sum/Exponential` grounding | G |

**Notes on ordering**:

- Phases A and B may be done incrementally: implement `InductiveKeyPath.Leaf`/`InductiveKeyPath.Branch`
  and the `AnyInductiveKeyPath<Root,Value>` erased form first, then add the embedded path algebra in B.
- Phases C and D are independent of each other; both depend on A.
- Phase E depends on D (traversals need write access).
- Phase F is the integration phase — do it after C, D, and E are stable.
- Phase G is a rename with no semantic change; low risk.
- Phase H requires the macros package to expose its structural types publicly;
  coordinate with that package's maintainer before beginning.

---

## Appendix A — Glossary

| Term | Definition |
|---|---|
| **GADT** | Generalized Algebraic Data Type — a data type where constructors can specialize the return type's indices and introduce per-constructor existential type variables |
| **Tagless final** | An encoding style where each constructor is a generic function/struct; the type IS the term; no runtime tag or existential |
| **existential type** | A value `any P` asserting "there exists some concrete type T satisfying P, but T's identity is erased"; written `∃T. P(T)` in type theory; runtime implementation is the existential container; introduced in §1.1a |
| **existential container** | The runtime box holding an `any P` value; stores the value (inline or as a heap pointer), a pointer to the concrete type's metadata, and a pointer to its Protocol Witness Table |
| **Protocol Witness Table (PWT)** | A flat table of function pointers, one row per protocol requirement, specific to one (ConcreteType, Protocol) conformance pair; stored inside the existential container; dispatched at runtime to resolve protocol method calls |
| **witness** | A concrete implementation proving a type satisfies one protocol requirement; by extension, the PWT is the complete witness for a conformance; from logic, where a witness to `∃x. P(x)` is a specific x together with a proof that P(x) holds |
| **componentKeyPaths** | `[String]` property on `InductiveKeyPathElement`; property names in root-to-value order, identity hops cut-eliminated; the runtime erasure of the typed `Components` associated type |
| **Components** | Associated type added during macros integration; `StructuralProduct<String, Tail.Components>` for GADT constructors, `[String]` for the type-erased form; encodes path length statically |
| **InductiveStep** | Protocol for a single composable hop type; `KeyPath`, `CaseKeyPath`, `WritableKeyPath` all conform; the generic type parameter of `InductiveLeaf`/`InductiveBranch` |
| **InductiveLeaf** | Generic GADT leaf constructor over any `InductiveStep` — the free-category base case; `InductiveKeyPath.Leaf<Root,Value>` = `InductiveLeaf<KeyPath<Root,Value>>` |
| **InductiveBranch** | Generic GADT branch constructor over any `InductiveStep` — the free-category recursive case; `InductiveKeyPath.Branch<Root,Next,Tail>` = `InductiveBranch<KeyPath<Root,Next>,Tail>` |
| **InductiveKeyPath.Leaf** | Leaf GADT constructor for `KeyPath` steps — a single-hop path; specialization of `InductiveLeaf`; nested inside the caseless `enum InductiveKeyPath` namespace |
| **InductiveKeyPath.Branch** | Branch GADT constructor for `KeyPath` steps — a head hop plus a statically-typed tail; specialization of `InductiveBranch`; nested inside the caseless `enum InductiveKeyPath` namespace |
| **AnyInductiveKeyPath** | *(removed in 0.2.9)* 2-param type-erased wrapper for heterogeneous storage; retired because `Match.branch` no longer needs a nameable payload type; use `any InductiveKeyPathElement<Root,Value>` for existential storage or `withBorrowedWitness` for allocation-free scoped access |
| **First** | *(removed in Plan 2.14)* An associated type once proposed on `InductiveKeyPathElement` to give the first intermediate type (= `Next` for branches, = `Value` for leaves); dropped — leaf-vs-branch is discriminated by `match: Match` (§2.4) |
| **operations: protocol** | Hand-written protocol (`KeyPathOperations` / `CasePathOperations`) naming a family's observable requirements; passed to `@GADT(operations:)` so the generated `Induction` refines it. `@BorrowedWitness` is applied to it, giving the family a zero-heap `withBorrowedWitness` (its extension role works normally on a hand-written protocol) |
| **Getter** | An optic that reads exactly one value; `InductiveKeyPath` conforms |
| **Lens** | A Getter that also supports lawful write/modify; `InductiveWritableKeyPath` conforms |
| **Prism** | An optic for sum types — `preview` (may fail) + `review` (always succeeds); `InductiveCasePath` conforms |
| **AffineTraversal** | An optic that reads 0 or 1 values; arises from composing a Lens with a Prism |
| **Traversal** | An optic that reads and writes 0 or more values; used for collections |
| **Store comonad** | `Store<A, S> = A × (A → S)`; the comonad whose coalgebras are lenses |
| **StructuralProduct** | Type-level representation of `A × B`; source of Lens optics |
| **StructuralSum** | Type-level representation of `A + B`; source of Prism optics |
| **StructuralExponential** | Type-level representation of `A → B`; optics are exponentials |
| **Composition lattice** | The rules determining the type of `opticA.then(opticB)` |
| **InductiveOptics** | The target package name once the full optics hierarchy is present |

---

## Appendix B — File Map for New Session Resumption

When resuming work in a new session, read these files before beginning:

| File | Purpose |
|---|---|
| `VisionSupplement.md` | Category-theoretic foundations (read first) |
| `Vision.md` | Swift-facing design description (read second) |
| `GeneralizedAlgebraicDataTypes.md` | This document — GADT analysis and road map |
| `Sources/InductiveKeyPath/InductiveKeyPath.swift` | `InductiveKeyPath` namespace with `Leaf` and `Branch` GADT structs |
| `Sources/InductiveKeyPath/DependentTypes.swift` | `DependentTypes` and `InductiveTypes` protocols |
| `Sources/InductiveKeyPath/Macros.swift` | All macro declarations |
| `Sources/OpticsMacros/InductiveAttachedMacro.swift` | Attached macro implementation |
| `Sources/OpticsMacros/InductiveMacro.swift` | Expression macro and `#keypath` |
| `Sources/InductiveKeyPathExamples/DependentTypeExamples.swift` | `@Lens(keyPath:)` usage examples |
| `Sources/InductiveKeyPathExamples/RootKeyPathAlgebraExamples.swift` | Path algebra operator examples |

Check off phase checklists in this document as work completes.
