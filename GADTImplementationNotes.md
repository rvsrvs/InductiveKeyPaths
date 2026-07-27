# GADT Implementation Notes

Realizations from design investigation into GADTs, heap allocation, Embedded Swift, and the optic algebra. These notes inform future plan work on `InductiveKeyPath` and its extensions.

---

## 1. The Free Category Insight

Swift's `KeyPath.appending(path:)` computes composition in a **quotient** of the free category over property access. It collapses the chain of property offsets into a single opaque blob, erasing the intermediate type `Next`. This is fast for `root[keyPath:]` but structurally lossy.

`InductiveKeyPath` is the **free category itself** — no quotienting, no erasure. `Branch<Root, Next, Tail>` preserves `Next` as a first-class type parameter.

This distinction is not optional — it is the reason the full optics algebra is expressible here:

| Optic | Why the free category is required |
|---|---|
| Lens | `Next` needed to reconstruct through each intermediate during `set` |
| Prism | Enum cases have no stable memory offset; offset-based `appending` is architecturally impossible |
| Traversal | Branching through collections; no single offset exists; must recurse structurally |

`KeyPath.appending` works only because Lenses over stored properties happen to have stable memory offsets. The moment you add Prisms or Traversals, the offset model fails completely.

---

## 2. Type Erasure and Heap Allocation Are Inseparable _(implemented in 0.2.9: `AnyInductiveKeyPath` removed)_

Changing `Match.branch` from `any InductiveKeyPathElement<Root, Value>` to a concrete wrapper type (`AnyInductiveKeyPathElement`) cannot avoid heap allocation. Two hard barriers:

1. **Mutual value-type size cycle.** `AnyInductiveKeyPath<Root, Value>` stores `_match: Match<Root, Value>`. If `Match.branch` carries `AnyInductiveKeyPath`, the two value types mutually contain each other and Swift cannot compute either type's size.

2. **Init-time infinite recursion.** `AnyInductiveKeyPath.init` calls `ikp.match` to capture `_match`. `Branch.match` would return `.branch(AnyInductiveKeyPath(self))`, which calls `AnyInductiveKeyPath.init` again — infinite recursion.

**Conclusion:** Any approach that produces a fixed-size, named type in `Match.branch` must box the concrete value — whether via existential fat pointer, `indirect` enum case, or class. Heap allocation is inherent to type erasure, not an artifact of using `any`.

---

## 3. `AnyInductiveKeyPath` Is an Accidental Escapable Type _(implemented in 0.2.9: removed)_

`AnyInductiveKeyPath` exists solely to give `Match.branch` a concrete, nameable type instead of `any InductiveKeyPathElement`. Its `Escapable` conformance is purely incidental — Swift structs are `Escapable` by default.

No caller actually needs `AnyInductiveKeyPath` to be `Escapable`. With the redesign outlined in §5 and §6, `AnyInductiveKeyPath` has no remaining purpose and should be removed.

---

## 4. `match` Is a Boolean Discriminator, Not a Value Carrier _(implemented in 0.2.9: `Match` redesigned as `enum Match { case leaf; case branch }`)_

The current `Match<Root, Value>` enum attempts two things simultaneously: tagging the GADT constructor AND carrying the associated value for callers who want to inspect it. These are separate concerns.

The tag is `Bool`-shaped. The value access belongs to `fold` and the visitor protocol.

**Redesign:**

```swift
// Match becomes a simple discriminator — no type parameters, no associated values
public enum Match {
    case leaf
    case branch
}

// Or simply:
var isLeaf: Bool { get }
```

`Leaf` returns `true`/`.leaf`. `Branch` returns `false`/`.branch`. No existential, no `AnyInductiveKeyPath`, no generic parameters on the enum.

---

## 5. `fold` Is the Optic Algebra's Catamorphism _(implemented in 0.2.9: `fold` is a protocol requirement with non-escaping closures)_

A catamorphism (fold) over an inductive type is the canonical elimination form. Two inductive structures are observationally equivalent — equal in the optic algebra — if and only if they produce the same result under every fold algebra.

In this library:

- `componentKeyPaths: [String]` is a specific fold algebra (name extraction)
- All extensional equality operators reduce to comparing `componentKeyPaths` — they are the same fold, specialized
- `isSuperpath`, `isSubpath` are prefix comparisons on the same reduction

`fold` should be a **protocol requirement** with non-escaping closures, not a default extension implemented via `match`:

```swift
protocol InductiveKeyPathElement<Root, Value> {
    func fold<R>(
        leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R,
        branch: (Self) -> R   // concrete Self, not any InductiveKeyPathElement
    ) -> R
}

// Leaf:
func fold<R>(leaf: (Leaf<Root, Value>) -> R, branch: (Self) -> R) -> R { leaf(self) }

// Branch:
func fold<R>(leaf: (Leaf<Root, Value>) -> R, branch: (Self) -> R) -> R { branch(self) }
```

Non-escaping is the key property that makes this **structural**:

- Non-escaping → closure lives only during fold's execution → stack-allocated → no heap
- Escaping → closure outlives fold → heap-allocated captures → not structural

The optic algebra operations become default protocol extension implementations on top of this single structural primitive.

---

## 6. The Visitor Protocol Is the Allocation-Free GADT Elimination Form _(implemented in 0.2.9: `InductiveKeyPathVisitor`/`InductiveCasePathVisitor` + `accept` protocol requirement)_

For Embedded Swift and performance-critical contexts, the visitor protocol provides full static dispatch without any heap allocation:

```swift
protocol InductiveKeyPathVisitor {
    associatedtype Root
    associatedtype Value
    associatedtype Result

    mutating func visitLeaf(
        _ leaf: InductiveKeyPath.Leaf<Root, Value>
    ) -> Result

    mutating func visitBranch<Next, Tail: InductiveKeyPathElement>(
        _ branch: InductiveKeyPath.Branch<Root, Next, Tail>
    ) -> Result where Tail.Root == Next, Tail.Value == Value
}
```

`visitBranch` is generic over `Next` and `Tail` — the compiler generates a monomorphized copy for every `(VisitorType, concrete element type)` pair. No existential, no heap, fully static dispatch.

**`fold` is built on top of `accept` as explicit convenience sugar:**

```swift
// fold wraps accept — existential and closure allocations are explicit opt-ins
func fold<R>(
    leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R,
    branch: (any InductiveKeyPathElement<Root, Value>) -> R
) -> R {
    var v = FoldVisitor(onLeaf: leaf, onBranch: branch)
    return accept(&v)
}
```

The allocation happens inside `FoldVisitor` — not in the visitor protocol itself. Embedded callers use `accept` directly with concrete visitor structs; non-embedded callers use `fold` for ergonomics.

**API layering:**

| API | Allocation | Target |
|---|---|---|
| `accept` (visitor) | None | Embedded + standard |
| `fold(leaf:branch:(Self)->R)` | None | Standard (structural) |
| `fold(leaf:branch:(any)->R)` | Closures + existential | Standard (ergonomic) |
| `any InductiveKeyPathElement` | Heap | Durable storage only |

---

## 7. Swift 6.4 `Ref`/`MutableRef` and Hand-Rolled Borrowed Existentials _(implemented in 0.2.9–0.2.10: `@BorrowedWitness` macro, `BorrowedInductiveKeyPathElement`/`BorrowedInductiveCasePathElement`, `withBorrowedWitness`; `~Escapable` and `MutableBorrowedP`/`withMutableBorrowedWitness` added in 0.2.10)_

SE-0519 (Swift 6.4) introduces:

- `Ref<Value>`: `Copyable & ~Escapable` — shared (read-only) borrow
- `MutableRef<Value>`: `~Copyable & ~Escapable` — exclusive (mutable) borrow aka `inout`

These enable hand-rolling a "borrowed existential" — the Rust `&dyn Trait` pattern — without heap allocation. The design:

1. **Static vtable** (per concrete type, generated by macro):

```swift
struct _InductiveKeyPathElementVTable<Root, Value> {
    let keyPath: @convention(thin) (UnsafeRawPointer) -> KeyPath<Root, Value>
    let componentKeyPaths: @convention(thin) (UnsafeRawPointer) -> [String]
}
```

1. **Borrowed witness struct** — a fat pointer, `~Escapable & ~Copyable`:

```swift
struct BorrowedInductiveKeyPathElement<Root, Value>: ~Escapable, ~Copyable {
    private let _ptr: UnsafeRawPointer
    private let _vtable: _InductiveKeyPathElementVTable<Root, Value>
    // protocol requirements forwarded through vtable
}
```

1. **Scoped entry point** — prevents escape:

```swift
extension InductiveKeyPathElement {
    func withBorrowedWitness<R>(
        _ body: (borrowing BorrowedInductiveKeyPathElement<Root, Value>) -> R
    ) -> R
}
```

**What this achieves:** A 2-word stack value (data pointer + vtable pointer) with compiler-enforced lifetime. Zero heap allocation. This is what a hypothetical `~Escapable any Protocol` would give you automatically — we implement it explicitly.

**A `@BorrowedWitness` attached macro** on a protocol would generate all three components automatically.

**Replacement scope:**

| Site | Replaceable with borrowed witness? |
|---|---|
| `fold` branch closure parameter | Yes |
| `Match.branch` associated value | Yes, if `Match: ~Escapable` |
| `AnyInductiveKeyPath._match` | No — stored in `Escapable` type |
| Return values | No — `~Escapable` cannot escape |

---

## 8. `~Escapable` Existentials Are Architecturally Impossible

Swift's `~Escapable` (SE-0446, Swift 6.2) does NOT enable stack-allocated existentials. `any Protocol` existential containers are defined as `Escapable` — they cannot hold `~Escapable` values. This is an architectural constraint, not a current limitation.

The fat-pointer "borrowed existential" (`&dyn Trait` in Rust) is not on Swift's roadmap. The `@BorrowedWitness` macro approach in §7 is the correct explicit implementation of this pattern in current Swift.

### 8.1 A non-copyable existential is a distinct case _(Plan 3.1, `0.3.1`)_

The constraint above is about `~Escapable`, and it is unchanged: a `~Escapable` existential remains impossible. It does **not** extend to `~Copyable`. A non-copyable existential — `any (P & ~Copyable)`, where `P` is itself `~Copyable`— _does_ type-check under Swift 6.4: the container stays `Escapable` (so §8 is not violated) but is permitted to hold a non-copyable conformer. Plan 3.1's Phase 0 gate confirmed the carrier shape `protocol E: ~Copyable & ~Escapable {}` / `struct Carrier: ~Copyable { let child: any (E & ~Copyable) }` compiles cleanly under the project flags.

That carrier shape is nonetheless **not** what the `.borrowed` families ship. Phase 1's full build proved a `~Copyable` `Inductive` carrier is not backward-compatible: `Inductive<…>` is embedded as a case payload in the shipping `Copyable` spec enums (`InductiveKeyPath.Signature` etc.), and a `Copyable` enum rejects a non-copyable associated value. Plan 3.1 therefore adopted the fully specified **split-base fallback** (D3): `Inductive` stays `Copyable` with `child: any (InductiveElement & Copyable)`, while `InductiveElement` widens to `~Copyable & ~Escapable` so the non-copyable `.borrowed`-generated `Induction` may refine it. The non-copyable `.borrowed` families simply do not participate in the erased-carrier walk. The lesson: gate a type shape _as used_ (inside its real embedding), not standalone.

---

## 9. Embedded Swift Compatibility

### What is available

- `KeyPath<Root, Value>` literals as **compile-time constants** — available
- Single-hop `root[keyPath: leaf.step]` — available
- `KeyPath ==` equality for compile-time constant keypaths — available

### What is unavailable

- `KeyPath.appending(path:)` — runtime metadata operation, unavailable
- `WritableKeyPath._projectMutableAddress` — marked `@_unavailableInEmbedded`
- `Array`, `String` — heap-allocated, unavailable
- `ReferenceWritableKeyPath` — requires classes

### The `var keyPath` computed property

```swift
// Branch:
public var keyPath: KeyPath<Root, Tail.Value> {
    step.appending(path: tail.keyPath)  // standard Swift only — unavailable in Embedded
}
```

This property is a **convenience** for `object[keyPath:]` subscript syntax in standard Swift. It is not fundamental to the algebra. In Embedded Swift, value access uses `fold`/visitor traversal step-by-step:

```swift
func get(from root: Root) -> Value {
    fold(
        leaf: { leaf in root[keyPath: leaf.step] },           // single-hop compile-time constant
        branch: { branch in branch.tail.get(from: root[keyPath: branch.step]) }
    )
}
```

### Replacing `componentKeyPaths: [String]`

`Array` and `String` are unavailable in Embedded Swift. Replace with a structural `Components` associated type — a nested tuple of keypaths encoding identity without heap allocation:

```swift
protocol InductiveKeyPathElement<Root, Value> {
    associatedtype Components: Equatable
    var components: Components { get }
}

// Leaf:
typealias Components = KeyPath<Root, Value>
var components: KeyPath<Root, Value> { step }

// Branch:
typealias Components = (KeyPath<Root, Next>, Tail.Components)
var components: (KeyPath<Root, Next>, Tail.Components) { (step, tail.components) }
```

A 3-hop path's `Components` = `(KeyPath<Root, A>, (KeyPath<A, B>, KeyPath<B, Value>))` — a nested tuple, fully stack-allocated. `Equatable` conformance falls out structurally because `KeyPath` is `Equatable`.

Cross-type equality requires matching `Components` types (same structural type = same hop sequence). Paths of different lengths fail at compile time rather than returning `false` at runtime.

### Standard vs. Embedded target split

| | Standard Swift | Embedded Swift |
|---|---|---|
| `var keyPath` | `step.appending(path: tail.keyPath)` | absent / `#if !Embedded` |
| `componentKeyPaths` | `[String]` | absent / `#if !Embedded` |
| `Components` | `(KeyPath<Root, Next>, Tail.Components)` | same |
| Value access | `root[keyPath: path.keyPath]` | `path.get(from: root)` via fold |
| Identity/equality | `componentKeyPaths: [String]` | `components: Components` |

---

## 10. Macro Work Implied

The analysis pointed toward three macros worth implementing:

1. **`@BorrowedWitness`** _(implemented 0.2.9–0.2.10)_ — attached macro on a protocol. Generates the static vtable struct, the `~Escapable & ~Copyable` borrowed witness struct (`BorrowedP`), the mutable variant (`MutableBorrowedP`), and `withBorrowedWitness`/`withMutableBorrowedWitness` scoped entry points. Handles non-generic functions, `throws` functions, subscripts, associated-type constraints/defaults, and protocol `where` clauses. Replaces heap-allocating `any Protocol` at function argument sites.

2. **`@GADT`** _(redesigned 0.2.13, Plan 2.13)_ — attached peer macro on a readable ADT `Signature` enum. Generates the full mechanical **induction scaffolding**, emitted as peers into a required `@GADT(namespace:)` namespace: the family-bound `Induction` protocol (refining the user's domain protocol and `InductiveElement`), the parameter-free `Match` discriminator, the `Visitor` protocol, one struct per case, and `match`/`fold`/`accept` wiring — the user writes only the domain semantics. Recursive slots are marked with the library `Inductive<each Index>` carrier; the macro lifts each slot to a constrained generic tail (`Branch<Root, Next, Tail: Induction> where Tail.Root == Next`, `Value = Tail.Value`), resolving the Plan 2.10 `Branch` generic-parameter blocker (OQ3). Multi-recursive constructors (e.g. `node(left:right:)`) lift to multiple independent tails. Access modifier and extra conformances (`@unchecked Sendable`, `Equatable`, `Hashable`) propagate from the spec enum. An `Inductive` in a function-argument (negative) position is a strict-positivity error. **Breaking vs. 0.2.10:** the deprecation extension is dropped (the ADT is kept), recursive `any P` slots become generic tails, and `namespace:` is required. **Extended in 0.2.14 (Plan 2.14):** the spec enum is a bare case list (no required marker/domain protocol in its inheritance clause — the `noTargetProtocol` requirement was removed); a new optional `@GADT(operations:)` argument names the protocol the generated `Induction` refines; and each generated case struct now carries a public memberwise `init`. The **dogfooding onto `InductiveKeyPath.{Leaf,Branch}` / `InductiveCasePath.{Leaf,Branch}` is complete** — both families are `@GADT`-generated, the hand-written structs and the vestigial `First` type are removed, and the Plan 2.13 `@BorrowedWitness` blocker is resolved by applying `@BorrowedWitness` to a hand-written operations protocol (`KeyPathOperations` / `CasePathOperations`) named via `operations:` (its extension role delivers `withBorrowedWitness`; the generated `Induction` refines it). `InductiveKeyPathElement` / `InductiveCasePathElement` and the `*Visitor` protocols are now typealiases to the generated `Induction` / `Visitor`. See Plan 2.14 and `Evolution.md`.

3. **Embedded-compatible `@inductive`** _(future)_ — freestanding expression macro variant that omits `var keyPath` (requires `appending`) and `componentKeyPaths` (requires `Array`/`String`), using `components` for identity instead. Conditioned on `#if Embedded` or a separate macro name.

---

## 11. Spec-Enum Authoring Constraints _(0.2.14)_

Two properties of the `@GADT` generation model constrain how a spec `Signature` enum must be
written. Neither is a bug — both fall out of how the macro lifts recursive slots and how it
parameterises each generated case struct — but both are non-obvious and easy to trip over when
writing a new family, so they are recorded here. The shipping `InductiveKeyPath` /
`InductiveCasePath` families satisfy both by construction, which is why they never surfaced during
dogfooding.

### 11.1 A recursive family must be generic — monomorphic recursion is not expressible

A recursive slot is written with the library carrier `Inductive<each Index>`, and Swift requires
explicit generic arguments at every use: `Inductive<Value>`, `Inductive<Next, Value>`. There is no
valid spelling for the empty pack — `Inductive<>` does not parse — so a slot must carry **at least
one index**. Consequently a fully **monomorphic** recursive ADT (e.g. an arithmetic-expression tree
fixed to `Double`, `add(left: Inductive, right: Inductive)`) cannot be written: the spec enum
itself fails to type-check before the macro ever runs. The family must be generic over at least the
index its recursive slots carry. This is invisible to the optic families, which are already generic
over `Root, Next, Value`.

### 11.2 A base case must carry the family's type parameters — a nullary case cannot bind them

`@GADT` makes each generated case struct generic only over the spec-enum type parameters that the
case **actually mentions**. A base case that references none of them therefore generates a
_non-generic_ struct with no way to bind the family's associated type. Because the generated
`Induction` carries those parameters as associated types (e.g. `associatedtype Value`), a
non-generic case struct cannot conform to it — the build fails inside the generated source with
`Type 'NS.Empty' does not conform to protocol 'Induction'`.

The practical rule: a base case must **carry** the family's parameters rather than be nullary. A
cons-list `case empty` in a `Signature<Element>` is rejected; a tree `case tip(Value)` or a keypath
`case leaf(step: KeyPath<Root, Value>)` — where the base case holds the value that pins the type
parameters — is the correct shape. Both shipping families obey this: their `leaf` carries the
`KeyPath` (or case path) and the `Root`/`Value` endpoints.

---

## Summary

The design space reduces to this hierarchy:

```text
Free category (InductiveKeyPath)
  ↕ fold / catamorphism
Optic algebra (Lens, Prism, Traversal)
  ↕ fold with non-escaping closures (structural, heap-free)
Bool discriminator (isLeaf)
  ↕ visitor protocol (allocation-free, Embedded-compatible)
Static dispatch per concrete type
```

Swift's native `KeyPath` is a quotient of this free category — optimized for single-hop stored-property access via memory offsets. The quotient is insufficient for Prisms and Traversals; it is also incompatible with Embedded Swift's restrictions on runtime metadata. `InductiveKeyPath` is the correct representation for the full optics algebra across all Swift targets.
