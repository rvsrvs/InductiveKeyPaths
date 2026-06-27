# InductiveKeyPath — Vision

## Formal Foundations

[`VisionSupplement.md`](VisionSupplement.md) provides the full category-theoretic and type-theoretic account of the Swift design outlined below. It defines the ambient category of Swift types and key paths, characterises `InductivePath` as the free category on single-hop key paths, explains the GADT encoding via protocol conformance, and derives the formal properties (`P1`–`P8`) that any correct implementation must satisfy. A reader constructing an implementation plan from this document should read the supplement first.  Readers who are familiar with Swift, but NOT category or type theory can skip the theory and read the rest of the document.  ALL AI readers MUST read both.

## The Problem with `KeyPath` Today

Swift's `KeyPath<Root, Value>` represents a typed path from one type to another. When you write:

```swift
struct GrandParent { var parent1: Parent1 }
struct Parent1  { var base1: Base1; var base2: Base2 }
struct Base1    { var i: Int }
struct Base2    { var s: String }

let path: KeyPath<GrandParent, Int> = \GrandParent.parent1.base1.i
```

Swift resolves this at compile time, knowing that this path starts at the GrandParent type and traverses `Parent1` then `Base1` to reach `Int`. But the type `KeyPath<GrandParent, Int>` records only the start and end — both intermediate types are discarded immediately. That discarding is the erasure this project addresses.

This erasure creates real limitations:

- You cannot express "any path from `GrandParent` that passes through `Parent1`" in the type system
- Two paths that share a common prefix (`\GrandParent.parent1.base1.i` and `\GrandParent.parent1.base2.s`) cannot be compared structurally at compile time
- Building path-indexed collections requires `AnyKeyPath` erasure and runtime equality checks

## The Core Idea: Key Paths as Types, Not Values

The improvement is to make each specific key path into its own **type** rather than a value stored in a generic container.

**Ordinary Swift — the key path is a value:**
```swift
// The type only records Root and Value; both intermediate types are gone
let path: KeyPath<GrandParent, Int> = \GrandParent.parent1.base1.i
```

**`@Inductive` — the key path becomes a type:**
```swift
// GrandParentToInt IS the key path — the type itself carries all the information
// Each hop is a separate argument so the macro can read off every intermediate type
@Inductive(\GrandParent.parent1, \Parent1.base1, \Base1.i)
struct GrandParentToInt {}
```

In the new design the key path information lives in the **type**, not in a runtime instance. Two values of the same type always encode the same key path. The struct itself has no stored properties.

## What "Dependent Types" Means in Swift Practice

Swift programmers are used to two kinds of members on a type:

```swift
struct Example {
    var instanceProperty: Int      // different for each instance
    static var staticProperty: Int // the same for all instances — belongs to the type itself
}
```

A *dependent type* takes this further: the type encodes a specific value entirely as `static` members, making the type inseparable from the value it represents. Only one instance of the type is ever meaningful.

```swift
// Ordinary holder: the key path could be any path from GrandParent to Int
struct PathHolder {
    var path: KeyPath<GrandParent, Int>   // varies per instance
}

// Dependent type: the type IS the specific key path
struct GrandParentToInt: InductivePath {
    typealias Root = GrandParent          // static — part of the type
    typealias Value = Int                 // static — part of the type
    // The key path is baked in — no instance carries it
    static var value: KeyPath<Root, Value> { \GrandParent.parent1.base1.i }
}
```

Practical consequences:

- **Equality is free**: two values of the same type are always equal — there is only one possible value, `GrandParentToInt()`
- **Hashing is structural**: the hash is derived from the key path component sequence, not from stored data
- **Type-level access without an instance**: `GrandParentToInt.Root`, `GrandParentToInt.Value`, `GrandParentToInt.step` are available at compile time

Because `GrandParentToInt` has zero stored properties it is literally the same size as `Void` in memory. Creating an instance `GrandParentToInt()` costs nothing at runtime.

## The Inductive Structure: Every Intermediate Type Preserved

The macro generates a **nested type hierarchy** that preserves every intermediate type in the chain, not just the first:

```swift
@Inductive(\GrandParent.parent1, \Parent1.base1, \Base1.i)
struct GrandParentToInt {}
```

After expansion:

```
GrandParentToInt
├── Root    → GrandParent
├── Value   → Int
├── step    → \GrandParent.parent1         (KeyPath<GrandParent, Parent1>)
├── value   → \GrandParent.parent1.base1.i (fully composed — KeyPath<GrandParent, Int>)
└── Tail    (the rest of the path, as a nested type)
    ├── Root  → Parent1
    ├── step  → \Parent1.base1             (KeyPath<Parent1, Base1>)
    └── Tail
        ├── Root  → Base1
        ├── Tail  → Never                  (terminal marker — no further hops)
        └── value → \Base1.i              (KeyPath<Base1, Int>)
```

Every intermediate type — `Parent1`, `Base1` — is now statically accessible through the type hierarchy. There is no existential or type erasure anywhere in the structure.

The invariant that ties the levels together:

```swift
// At every branch level:
value == step.appending(path: Tail.value)
```

This is not an implementation detail — it is the guarantee that the inductive type faithfully represents the original composed key path at every level of nesting.

## What the Macro Generates

`@Inductive` is an **attached macro** that fills in a struct declaration with an `InductivePath` conformance. It accepts two input syntaxes:

**Variadic single-hop** (canonical form): each hop is a separate argument with an explicit root type.
```swift
@Inductive(\GrandParent.parent1, \Parent1.base1, \Base1.i)
struct GrandParentToInt {}
```
Writing the root type explicitly in every argument — `\T.property` rather than `\.property` — allows the macro to read off each intermediate type (`Parent1`, `Base1`) purely from the syntactic argument list, without consulting the type checker. This is what enables the correctly-typed `_Tail` hierarchy to be constructed at macro expansion time.

**Composed single-hop**: a one-component key path, identical to the variadic form with one argument.
```swift
@Inductive(\Base1.i)
struct Base1ToInt {}
```

**Composed multi-hop**: a multi-component key path literal with an explicit root. The macro generates the same nested struct hierarchy as the variadic form. Because intermediate root types are not syntactically available in the argument list, inner `step` and `value` declarations use relative key paths (`\.base1`, `\.i`). Swift infers the intermediate root types through the `step.appending(path: _Tail.value)` composition chain. A fixit note suggests the equivalent variadic form, where every argument carries its root type explicitly.
```swift
// Works. A note suggests the explicit variadic form.
// note: prefer: @Inductive(\GrandParent.parent1, \Parent1.base1, \Base1.i)
@Inductive(\GrandParent.parent1.base1.i)
struct GrandParentToInt {}
```

For a three-hop variadic path the macro generates:

```swift
struct GrandParentToInt: InductivePath {
    typealias Root  = GrandParent
    typealias Value = Int            // inferred by the type checker via the composition chain
    static let  step: KeyPath<GrandParent, Parent1> = \GrandParent.parent1
    static var  value: KeyPath<GrandParent, Int>    { step.appending(path: Tail.value)! }
    static var  componentKeyPaths: [AnyKeyPath]     { [step] + Tail.componentKeyPaths }
    static var  pathCase: InductivePathCase<Root, Value> { .branch(step, Tail()) }

    struct Tail: InductivePath {
        typealias Root  = Parent1
        typealias Value = Int
        static let  step: KeyPath<Parent1, Base1>   = \Parent1.base1
        static var  value: KeyPath<Parent1, Int>    { step.appending(path: Tail.value)! }
        static var  componentKeyPaths: [AnyKeyPath] { [step] + Tail.componentKeyPaths }
        static var  pathCase: InductivePathCase<Root, Value> { .branch(step, Tail()) }

        struct Tail: InductivePath {   // leaf — Tail = Never signals termination
            typealias Root  = Base1
            typealias Value = Int
            typealias Tail  = Never     // ← no further hops
            static let value: KeyPath<Base1, Int>  = \Base1.i
            static var componentKeyPaths: [AnyKeyPath] { [value] }
            static var pathCase: InductivePathCase<Root, Value> { .leaf(value) }
        }
    }
}
```

The `Tail` name is always the same at each level — each one is scoped inside its parent type, so there are no naming collisions regardless of path depth. Swift's member lookup resolves `Tail` within any struct body to the nested type named `Tail` (a member of the current type), not to the enclosing type itself, so `Tail.value` at a branch node correctly reaches the next level's `value` property. The recursion terminates when there is only one component left: the leaf sets `typealias Tail = Never`, which is the uniform signal that the chain ends here.

Natural nesting handles arbitrary path depth with no fixed arity limit.

## The Protocol

```swift
public protocol InductivePath: Hashable, Sendable, ~Copyable, ~Escapable {
    associatedtype Root:  ~Copyable & ~Escapable
    associatedtype Value: ~Copyable & ~Escapable
    associatedtype Tail:  InductivePath           // Never for leaf, concrete type for branch
    static var value:             KeyPath<Root, Value>          { get }
    static var componentKeyPaths: [AnyKeyPath]                  { get }
    static var pathCase:          InductivePathCase<Root, Value> { get }
}
```

The `~Copyable` and `~Escapable` annotations on the protocol and its associated types mean that conforming types are **not required** to be copyable or escapable — the protocol accepts both. Our zero-property structs are trivially copyable and conform without issue. This mirrors the design of the `DependentTypes` protocol in the related macros package and ensures future non-copyable path types can also conform.

`Tail: InductivePath` is a uniform requirement on every conforming type. For branches it holds the next level of the chain. For leaves it is `Never` — the conventional Swift sentinel for "this cannot go further." Because `Never` is uninhabited (no value of type `Never` can be constructed), its conformance to `InductivePath` is vacuously safe:

```swift
// Provided by the library — never actually called since Never is uninhabited
extension Never: InductivePath {
    public typealias Root  = Never
    public typealias Value = Never
    public typealias Tail  = Never
    public static var value: KeyPath<Never, Never>              { fatalError("unreachable") }
    public static var componentKeyPaths: [AnyKeyPath]           { [] }
    public static var pathCase: InductivePathCase<Never, Never> { fatalError("unreachable") }
}
```

This makes `where P.Tail == Never` a valid compile-time constraint meaning "leaf paths only," and `where P.Tail: InductivePath, P.Tail != Never` selectable for "branch paths only."

Default implementations on the protocol:

```swift
extension InductivePath {
    // Intensional equality: one value per type — always true for same-type comparison
    public static func == (lhs: Self, rhs: Self) -> Bool { true }

    // Extensional hash: determined by component sequence, aligned with ~=
    // Same components → same hash, regardless of declared type name
    public func hash(into hasher: inout Hasher) {
        for kp in Self.componentKeyPaths { hasher.combine(kp) }
    }

    // Named form of extensional equality (cross-type)
    public func isEqual<Other: InductivePath>(to other: Other) -> Bool {
        Self.componentKeyPaths == Other.componentKeyPaths
    }

    // Prefix relationship: self is a superpath of other if self's components
    // are a prefix of other's components
    public func isSuperpath<Other: InductivePath>(of other: Other) -> Bool {
        let mine   = Self.componentKeyPaths
        let theirs = Other.componentKeyPaths
        guard mine.count <= theirs.count else { return false }
        return zip(mine, theirs).allSatisfy { $0 == $1 }
    }
    public func isSubpath<Other: InductivePath>(of other: Other) -> Bool {
        other.isSuperpath(of: self)
    }
}

// Extensional pattern-match operator: the primary cross-type equality relation.
// ~= is true when pattern and value have the same component sequence — i.e.,
// they represent the same morphism in the free category, regardless of declared type.
public func ~= <L: InductivePath, R: InductivePath>(pattern: L, value: R) -> Bool {
    L.componentKeyPaths == R.componentKeyPaths
}
```

`==` is **intensional** — true only within a single type (and trivially so, since each type has exactly one value). `~=` is **extensional** — true across any two types whose component sequences are identical. `hash(into:)` is aligned with `~=`: same components → same hash. The `Hashable` contract is satisfied because `a == b` (same type) implies same components implies same hash.

```swift
@Inductive(\GrandParent.parent1, \Parent1.base1, \Base1.i) struct PathA {}
@Inductive(\GrandParent.parent1, \Parent1.base1, \Base1.i) struct PathB {}

PathA() == PathB()           // does not compile — different types, == is homogeneous
PathA() ~= PathB()           // true  — same component sequence
PathA().isEqual(to: PathB()) // true  — named form of ~=
```

## Runtime Pattern Matching: The Sum Type View

Each path is structurally one of two cases — a single hop (leaf) or a first hop followed by more hops (branch). This is a sum type. For runtime pattern matching the protocol exposes it as an enum:

```swift
public enum InductivePathCase<Root, Value> {
    case leaf(KeyPath<Root, Value>)
    case branch(AnyKeyPath, any InductivePath)
}

// Required by the InductivePath protocol — see "The Protocol" above.
// @Inductive generates the implementation for each struct; Never uses fatalError.
static var pathCase: InductivePathCase<Root, Value> { get }
```

The type erasure in `.branch` is unavoidable at the runtime layer — Swift cannot carry the full nested type chain into a runtime enum. But the erasure is contained here, in this single runtime projection. The type-level layer remains entirely existential-free.

## What This Enables

**Paths as dictionary keys with structural equality:**
```swift
var observerTable: [AnyHashable: () -> Void] = [:]
observerTable[AnyHashable(GrandParentToInt())] = { print("changed") }
```

**Type-constrained path parameters where intermediate types matter:**
```swift
// The compiler knows P.Tail.Root is the first intermediate type
func registerObserver<P: InductivePath>(
    on root: P.Root,
    path: P,
    handler: (P.Value) -> Void
) { ... }
```

**Compile-time leaf vs. branch distinction via `where Tail == Never`:**
```swift
// Only accepts single-hop paths — the compiler rejects multi-hop paths at the call site
func directAccess<P: InductivePath>(path: P) where P.Tail == Never {
    // P is guaranteed to be a leaf — one hop from Root to Value
}

// Only accepts paths that continue further
func withContinuation<P: InductivePath>(path: P) where P.Tail: InductivePath, P.Tail != Never {
    // P.Tail.Root is the first intermediate type, statically known
}
```

**Prefix path relationships with no existential overhead:**
```swift
let full    = GrandParentToInt()
let partial = GrandParentToParent1()   // \GrandParent.parent1

full.isSubpath(of: partial)     // true
partial.isSuperpath(of: full)   // true
```

**Extensional matching across independently declared types:**
```swift
// ~= checks component sequence — same morphism in the free category
@Inductive(\GrandParent.parent1, \Parent1.base1, \Base1.i) struct PathA {}
@Inductive(\GrandParent.parent1, \Parent1.base1, \Base1.i) struct PathB {}

PathA() ~= PathB()           // true  — same components
PathA().isEqual(to: PathB()) // true  — named form
PathA() ~= GrandParentToParent1()  // false — different components
```

## Relationship to the Macros Package

This design is a specific application of the general dependent type pattern from the `compositional-ai/macros` package:

```
DependentTypes<D>            — "a type that IS a specific value of type D"
        ↑
InductivePath<Root, Value>   — D = KeyPath<Root, Value>, with inductive structure added
```

`Functions<A, R>: DependentTypes` lifts a **structural** function type constructor `(A) -> R` to the type level. `InductivePath<Root, Value>: DependentTypes<KeyPath<Root, Value>>` lifts a **nominal** type constructor — `KeyPath` — to the type level. The additional inductive structure (`Tail`, `step`, `componentKeyPaths`) recovers the composition evidence that `KeyPath`'s nominal constructor discards.

A future `@InductiveType` macro in the macros package will generalise this pattern to any inductively structured nominal type. `@Inductive` is the prototype, with the KeyPath decomposition schema baked in.
