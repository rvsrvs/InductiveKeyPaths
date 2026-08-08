# The Diagonal Functor and the Type-Indexing Behind `DependentTypes`

## Why this document exists

`Vision.md` §"Optics as Instances of a Single GADT" observes that
`InductiveKeyPath` (product access) and `InductiveCasePath` (sum access) are
**one construction applied to two step types**, and `VisionSupplement.md` §14
relates the concrete/inductive encoding to the coend (`∃M`) and end (`∀P`)
presentations of profunctor optics. `TypeFamilies`' own guide frames
`DependentTypes` as *"type as index, value as element."*

What none of those documents make explicit is the single categorical object
that ties those three statements together: the **diagonal functor**

```text
Δ : Set → [I, Set]
```

that sends a type to the constant family over an index category `I`. The two
shipped optic families are its **two adjoints**; `DependentTypes` is a *point*
of a family over `I`; and the "one construction, two step types" framing is
exactly the statement that both families sit on opposite sides of the *same*
`Δ`. This document develops that, in Swift.

It is a conceptual companion to `VisionSupplement.md`. Where §14 formalises the
coend over the *optic residual* `M`, this note is about the (different) coend
and end over the *type index* `A` that a GADT case refines — the `Next`
parameter of `Leaf`/`Branch`, promoted to the object of an index category. Keep
the two apart: §14's `∃M`/`∀P` quantify the residual; this note's `∃A`/`∀A`
quantify the index. They are the same *shape* of construction on two different
variables.

## 1. The index category, and families over it

Start with the thing being indexed. An **index category** `I` is, for our
purposes, a category whose objects are "type indices" — the values the GADT
type parameter can take (`Int`, `Bool`, a peripheral tag, a session state) —
and whose morphisms are the reindexings the design permits. For a phantom-type
GADT, `I` is *discrete*: the only morphisms are identities, so a family is just
an assignment of a type to each index with no coherence conditions between
indices.

A **family over `I`** is a functor `F : I → Set` — "a `Set`-valued thing that
varies with the index." In Swift we present one index at a time, by a witness
type that fixes an object of `I` and names the fiber `F(A)` assigned to it:

```swift
// A witness type IS an object of I. Its associated `Fiber` is F applied there.
protocol FiberIndex {
    associatedtype Fiber
}

struct IntIndex: FiberIndex {
    typealias Fiber = Int
}

struct BoolIndex: FiberIndex {
    typealias Fiber = Bool
}
```

This is already the shape of `DependentTypes`: a zero-stored-property struct
whose *type* is the index and whose associated data names what lives there. The
category `[I, Set]` is the category of all such families; its morphisms are
natural transformations (index-wise maps that respect reindexing).

## 2. The diagonal functor `Δ`

`Δ : Set → [I, Set]` takes a single type `X` and returns the **constant
family**: every index's fiber is `X`, and every reindexing morphism acts as the
identity on `X`. It is the most degenerate family there is — one that ignores
its index entirely.

```swift
// Δ(X): the family whose fiber is X at every index, ignoring the index.
struct Constant<X> {
    let value: X
}

// Read as a family: for ANY index I, Constant<X>.fiber(at:) == X.
func fiber<I: FiberIndex, X>(at index: I, of constant: Constant<X>) -> X {
    return constant.value
}
```

`Δ` is the categorical spelling of *"a value that does not depend on which
index you are at."* That single functor is the hinge for everything below,
because the two operations you actually care about — building a value at a
chosen index, and reading a value at a supplied index — are precisely the two
**adjoints** of `Δ`.

## 3. The adjoint triple `∃ ⊣ Δ ⊣ ∀`

`Δ` has a left adjoint and a right adjoint, and they are the coproduct (sum) and
product of the fibers, taken over the whole index category:

```text
        colim  ⊣  Δ  ⊣  lim
          Σ            Π
          ∃            ∀
```

- **Left adjoint `Σ = colim = ∫^A F(A) = ∃A. F(A)`** — the coproduct of the
  fibers. A value is built by *choosing* an index `A` and supplying an element
  of `F(A)`; the index is then *forgotten* (existential). This is the sum side.
- **Right adjoint `Π = lim = ∫_A F(A) = ∀A. F(A)`** — the product of the fibers.
  A value must be *ready for every* index; the consumer *supplies* an index `A`
  and reads the `F(A)` component (universal). This is the product side.

This is Lawvere's characterisation of the quantifiers as adjoints to
substitution: `∃ ⊣ reindexing ⊣ ∀`. The `∃`/`∀`, producer-chooses /
consumer-chooses split you feel when you write a generic constructor versus a
generic projector is not something you impose — it is forced by which side of
`Δ` you are on.

### 3.1 The two families in Swift

The sum is a value carrying one fiber at a hidden index; the product is a value
carrying every fiber, projectable at any supplied index. A single witness
protocol carries **both** directions — one method per adjoint — which is exactly
what a macro wants to emit per index:

```swift
enum Fibered {                    // Σ = colim F = ∃A. F(A)     (the coproduct / existential)
    case int(Int)
    case bool(Bool)
}

struct Product {                  // Π = lim F   = ∀A. F(A)     (the product / universal)
    let int: Int
    let bool: Bool
}

protocol Index {
    associatedtype Fiber
    func inject(_ fiber: Fiber) -> Fibered           // η_A : F(A) → Σ   (unit component)
    func project(from product: Product) -> Fiber     // ε_A : Π → F(A)   (counit component)
}

struct IntFiber: Index {
    typealias Fiber = Int
    func inject(_ fiber: Int) -> Fibered {
        return Fibered.int(fiber)
    }
    func project(from product: Product) -> Int {
        return product.int
    }
}

struct BoolFiber: Index {
    typealias Fiber = Bool
    func inject(_ fiber: Bool) -> Fibered {
        return Fibered.bool(fiber)
    }
    func project(from product: Product) -> Bool {
        return product.bool
    }
}
```

The two generic families are the **unit** and **counit** of the two
adjunctions. `inject` is the component at `A` of the unit `η : F ⇒ ΔΣ` of
`colim ⊣ Δ` (the universal cocone into the coproduct). `project` is the
component at `A` of the counit `ε : ΔΠ ⇒ F` of `Δ ⊣ lim` (the universal cone out
of the product). "The injector/projector is a *generic function*" is precisely
"it is a component of a (co)unit natural transformation":

```swift
func inject<I: Index>(_ index: I, _ fiber: I.Fiber) -> Fibered {
    return index.inject(fiber)
}

func project<I: Index>(_ index: I, from product: Product) -> I.Fiber {
    return index.project(from: product)
}
```

The same two functions, written point-free with unapplied method references (no
closures, so nothing anonymous escapes into the family), read as their
categorical roles:

```swift
func unit<I: Index>(_ index: I) -> (I.Fiber) -> Fibered {        // η_A
    return index.inject
}

func counit<I: Index>(_ index: I) -> (Product) -> I.Fiber {      // ε_A
    return index.project(from:)
}
```

Note the asymmetry the adjunction forces. `Fibered` can *erase* the index (a
plain two-case enum, no type parameter) because the left adjoint is existential.
`Product`'s projector **cannot** be erased to a fixed signature: the counit is
natural in `A`, so `project` must stay generic `<I: Index>`. If you ever find
yourself storing the index inside the product to drop the generic, you have
turned the `∀` back into an `∃` and lost the dual.

## 4. There is no `Σ ⊣ Π`; the bridge is the comparison map

`Σ` and `Π` are **not** adjoint to each other. They are conjugate *through* `Δ`,
each adjoint on the opposite side. `inject` and `project` therefore do not
compose head-to-tail on their own — they meet at the **fiber** `F(A)`, not at
the sum or product, which are different objects. A map `f : Σ → Π` (`(Fibered)
-> Product`) is what bridges them, and only in one order:

```swift
func forward<A, B, C>(_ f: @escaping (A) -> B, _ g: @escaping (B) -> C) -> (A) -> C {
    func composed(_ input: A) -> C {
        return g(f(input))
    }
    return composed
}

// inject at A, cross the bridge, project at the SAME A: an endo on the fiber.
func roundTrip<I: Index>(
    _ index: I,
    through bridge: @escaping (Fibered) -> Product
) -> (I.Fiber) -> I.Fiber {
    return forward(unit(index), forward(bridge, counit(index)))
}
```

Letting the index range, `roundTrip` is a family of maps `F(A) → F(A)` — a
natural transformation `F ⇒ F`, one element of the end `∫_A [F(A), F(A)]`. In
general `Hom(Σ, Π) = ∫_A ∫_{A'} Hom(F(A'), F(A))` is the full **matrix** of maps
`F(A') → F(A)`; `roundTrip` only ever reads the **diagonal** `A = A'` (the
natural part), and the off-diagonal cells are content a bridge can carry that no
diagonal round-trip can see. The canonical `Σ → Π` you get when the family is
index-disjoint (below) is the comparison map that corresponds, across the
adjoint hom-iso, to `id_F ∈ Nat(F, F)` — the block-diagonal bridge whose blocks
are identities.

The practical rule for the optics layer: a lawful optic wants the bridge to be
**block-diagonal** — `f` commuting with `inject`/`project` at every index. An
arbitrary `(Fibered) -> Product` is strictly more than a natural transformation,
and the round-trip laws you want to prove hold only on the diagonal.

## 5. `0 ↔ 1`: the refinement dual and the biproduct

GADT constructors *refine* the index — a case may exist only at some indices.
In a sum, a constructor absent at an index contributes the **empty** fiber `0`
there. Dualise `0` and you get `1`: the product's projector is defined at *every*
index but returns **Unit** where the corresponding sum branch was absent.
Missing-case in the coproduct ⟺ trivial-case in the product.

When each concrete index is produced by **at most one** constructor — the
branches are *index-disjoint* — the off-diagonal is all `0` on the sum side and
all `1` on the product side, and `Σ` and `Π` become pointwise isomorphic: a
**biproduct**. `inject at A` and `project at A` are then two views of the *same*
data, and the canonical comparison `Σ ≅ Π` of §4 is an isomorphism.

This is exactly why the library gets away with a single `Leaf`/`Branch` shape
for both a sum-flavoured family and a product-flavoured one (next section): the
per-hop index structure is disjoint, so the sum and product presentations
coincide at each hop.

## 6. Where this lands in the library

The two shipped families instantiate the two adjoints of `Δ`, with the **step
type** of each hop playing the role of the (co)unit component:

| Adjoint side | Family | Step | Step is a… | (Co)unit |
|:--|:--|:--|:--|:--|
| Left — `Σ = ∃`, coproduct | `InductiveCasePath` (prism) | `CasePath<Root, Next>` | `review: Next → Root` injection (plus partial `preview`) | **unit** `η` |
| Right — `Π = ∀`, product | `InductiveKeyPath` (lens) | `KeyPath<Root, Next>` | `Root → Next` projection | **counit** `ε` |

A `KeyPath<Root, Next>` *is* a projector out of a product-of-fields — the
counit component `Root → Next`. A prism's `review: Next → Root` *is* an injector
into a sum-of-cases — the unit component. So `InductiveKeyPath` is the `∀`/`Π`
side and `InductiveCasePath` is the `∃`/`Σ` side of one and the same `Δ`.

The shared scaffolding — the `Induction` family bound, `Match`, the `Visitor`,
`fold`/`accept`, and the whole `componentKeyPaths` algebra — is the part that
**does not depend on which step/fiber you chose**. That is the role `Δ` plays
here: the index-agnostic diagonal both families are adjoint to. `Vision.md`'s
"one construction, two step types" is, read categorically, "the two families are
the two adjoints of the common diagonal." (This is the intuition, not an
equation: the rigorous content is the adjoint triple over the index category;
the scaffold-as-`Δ` is why a single generator emits both.)

One nuance worth stating, because it connects to `VisionSupplement.md` §14.2:
the library keeps the index (`Next`) **concrete on both sides**, even though the
`∃` side would *permit* erasing it. That is the deliberate "keep the residual
concrete" choice — the library sits on the concrete/inductive side of §14 for
inspectability. The `Δ`-adjoint story here explains the *duality of the two
families' roles* (inject-flavoured prism vs. project-flavoured lens); §14
explains why neither erases what it could.

## 7. `DependentTypes` is a point of a family over `I`

Recall the protocol:

```swift
public protocol DependentTypes<D>: ~Copyable, ~Escapable {
    associatedtype D
    static var value: D { get }
}
```

Read against the machinery above: the conforming **type is an object of the
index category `I`**, and `static var value: D` is *the element that index
selects* — a point of the family `D`. That is the library's own "type as index,
value as element," now with a name for the family (`[I, Set]`) and for the
selection.

Two cases sit at the ends of a spectrum:

- **Constant family `D = Δ(X)`.** When `value` does not vary with the index —
  a global constant lifted to the type level — the family is `Δ(X)` itself.
  This is the simplest possible `DependentTypes` conformer.
- **Index-refined family `D` a GADT.** When `@Lens(keyPath:)` synthesises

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
  ```

  the family `D` is the index-refined `InductiveKeyPath.Branch<Company,
  Division, …>` — the `Next` type parameters *are* the indices, refined hop by
  hop. `CompanyToHub` is the index; `value` is the element the projector reads
  at that index. The type-checker enforcing that a different key path yields a
  different `D` is the counit's naturality made mechanical.

So `Δ` is not an exotic addition to the design — it is the degenerate,
index-independent instance of the exact pattern `DependentTypes` already
encodes, and the two optic families are the two adjoints that sit over the same
index category `DependentTypes` indexes into.

## 8. Laws and coherence, in the library's terms

- **Triangle identities.** The unit/counit satisfy the adjunction triangle
  identities; restricted to the diagonal these are the round-trip laws — the
  `Vision.md` **composition invariant** (`keyPath == step.appending(path:
  tail.keyPath)`) on the lens side, and the **prism laws**
  (`preview`-after-`review`, `review`-after-`preview`) from
  `TypeFamiliesProtocolStack.md` on the prism side. Same identities, two step
  types.
- **Beck–Chevalley.** The coherence that `Σ` and `Π` commute with reindexing —
  substituting one type index in terms of another — is Beck–Chevalley. In the
  code it is the statement that `inject`/`project` commute with type-index
  substitution: the naturality square a `@GADT`-generated family must respect for
  its constructors and projectors to compose *across* index changes, not merely
  at a fixed index. It is the value-level face of "`U : FreeKeyPath → Swft` is a
  functor" (`VisionSupplement.md` §3.3): a functor commutes with substitution.

## 9. Summary

| Concept | Category theory | Swift / library |
|:--|:--|:--|
| Index | object of `I` | a `DependentTypes`/witness *type* |
| Family | `F : I → Set`, object of `[I, Set]` | the associated `D` / `Fiber` |
| Constant family | `Δ(X)`, `Δ : Set → [I, Set]` | index-independent `value` |
| Sum, left adjoint | `Σ = colim = ∃A. F(A)` | `InductiveCasePath` (prism), `review` = unit |
| Product, right adjoint | `Π = lim = ∀A. F(A)` | `InductiveKeyPath` (lens), `KeyPath` = counit |
| Generic injector | unit `η_A : F(A) → Σ` | case constructor / `review` |
| Generic projector | counit `ε_A : Π → F(A)` | `KeyPath` projection / `get` |
| `Σ → Π` bridge | comparison map; `id_F` on the diagonal | lawful block-diagonal optic |
| Refinement dual | `0 ↔ 1`; biproduct when index-disjoint | one `Leaf`/`Branch` shape serves both |
| Substitution coherence | Beck–Chevalley | `inject`/`project` commute with reindexing |

The one sentence: **the two optic families are the left and right adjoints of
the diagonal functor `Δ`, `DependentTypes` indexes into the category `Δ` maps
into, and the generic constructors and projectors are the unit and counit of the
two adjunctions.**

See also: `Vision.md` §"Optics as Instances of a Single GADT";
`VisionSupplement.md` §14 (coend/end optic presentations) and §3.3 (the
forgetful functor); `Sources/TypeFamilies/TypeFamilies.docc/TypeFamiliesProtocolStack.md`
(the protocol stack and prism laws); [`EigenspacesOfACategory.md`](EigenspacesOfACategory.md)
(`Δ` as eigenprojection and trace — the constant families as the eigenvalue-1
eigenspace of the reindexing symmetry).
