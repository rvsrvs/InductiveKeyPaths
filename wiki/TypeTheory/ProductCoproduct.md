---
type: knowledge
domain: tech
created: 2026-07-15
updated: 2026-07-18
confidence: high
source: ingest
---

# Product and Coproduct Types

The two fundamental algebraic data types. Their instance counts obey arithmetic laws that give
"algebraic" its meaning. See [[Content/Rocca-ADTs-Swift-2018]] for pragmatic Swift implementations
and [[CategoryTheory]] for the categorical perspective.

## Type Shape / Isomorphism by Instance Count

Types with the same number of possible instances are **isomorphic** — their domain-specific names
are irrelevant when analysing composition patterns.

| Type | Instance count | Algebra |
|---|---|---|
| `Never` | 0 | `Zero` |
| `Void` / `()` | 1 | `One` |
| `Bool` | 2 | `Two` |
| `enum E { case a, b, c, d }` | 4 | `Four` |

## Product (`A * B`)

A product of two types `A` and `B` contains **one value of each**. The number of possible instances
equals `|A| × |B|` (multiplication).

```swift
struct Product<A,B> {
    let first: A
    let second: B
}
```

Swift struct with named fields is sugar for `Product`. Projection functions:

```swift
func first<A,B>(_ p: Product<A,B>) -> A { p.first }
func second<A,B>(_ p: Product<A,B>) -> B { p.second }
```

Category-theoretically: a product `A × B` is defined by two projection morphisms `π₁: A×B → A`
and `π₂: A×B → B` satisfying a universal property. In Swft these are `KeyPath<(A,B), A>` and
`KeyPath<(A,B), B>`. See [[CategoryTheory#Swft]].

**Derived structures:**
- **Functor** via `map` on the second component
- **Bifunctor** via independent `mapLeft`/`mapRight`
- **Comonad** (CoReader) via `extend` + `extract`
- **Monad** (Writer) via `flatMap` + `pure` when first component is a `Monoid`

## Coproduct (`A + B`)

A coproduct (sum type / disjoint union) of `A` and `B` holds **one value of either type**. The
number of possible instances equals `|A| + |B|` (addition).

```swift
enum Coproduct<A,B> {
    case left(A)
    case right(B)
}
```

Swift enum with associated values is sugar for `Coproduct`. Injection functions (dual of
projections):

```swift
func left<A,B>(_ a: A) -> Coproduct<A,B>  { .left(a) }
func right<A,B>(_ b: B) -> Coproduct<A,B> { .right(b) }
```

**Key isomorphism:** `Optional<T>` ≅ `Coproduct<(),T>`. The `.none` case carries no data (`()`),
and `.some` carries the value.

**Derived structures:**
- **Functor** via `map` on the `.right` component
- **Bifunctor** via independent `mapLeft`/`mapRight` + `fold`
- **Monad** (Either / Result) via `flatMap` + `pure`

## Algebraic Laws

| Law | Statement |
|---|---|
| Commutativity (up to iso) | `A * B ≅ B * A`; `A + B ≅ B + A` |
| Associativity (up to iso) | `(A * B) * C ≅ A * (B * C)` |
| Unit | `A * One ≅ A`; `A + Zero ≅ A` |
| Distributivity | `A * (B + C) ≅ (A * B) + (A * C)` |
| Absorption | `A * Zero ≅ Zero`; `A + One` adds one instance |

## Connection to Optics

| ADT | Optic | Step type |
|---|---|---|
| Product (`A * B`) | [[Lens]] | `KeyPath<A, B>` — total projection |
| Coproduct (`A + B`) | [[Prism]] | `CaseKeyPath<A, B>` — partial injection |
| Mixed sequence | [[AffineTraversal]] | `[AnyKeyPath]` — heterogeneous |

Struct fields (product projections) generate `KeyPath` steps — total morphisms in [[CategoryTheory#Swft]].  
Enum cases (coproduct injections) generate `CaseKeyPath` steps — partial morphisms in [[CategoryTheory#Kleisli(Maybe)]].

---

## Parameter packs: variable-arity products

Structural products of **unknown length** use type parameter packs and abstract tuples `(repeat each T)`. To hang conformances and API on such a product, lift to a nominal type:

```swift
struct Tuple<each Element> {
  var value: (repeat each Element)
}
```

Full stack and design rationale (packs ≠ tuples; SE-0393–0408): [[TypeTheory/Parameter-Packs]].

---

## MLTT / HoTT presentation (Rijke 2019)

Rijke develops the same algebra as **inductive types** in Martin-Löf type theory ([[Content/Rijke-Introduction-to-HoTT-2019]] §§4–4.7):

| Notes | Constructor / elim sketch |
|---|---|
| Unit `1` | `★`; induction like `Void`/`()` |
| Empty `∅` | no constructors; induction = explosion |
| Booleans `2` | two points |
| Coproduct `A + B` | `inl`, `inr`; `ind₊` / case analysis |
| Σ `∑(x:A) B(x)` | dependent pairs `(a,b)`; `pr₁`, `pr₂` |
| Product `A × B` | Σ with constant family *B* |
| Π `∏(x:A) B(x)` | dependent functions; `A → B` when *B* constant |

Under propositions-as-types: `×` ≈ conjunction, `+` ≈ disjunction, `∏` ≈ ∀, Σ ≈ (proof-relevant) ∃. For the PL existential package vs open Σ, see [[TypeTheory/Existential-Types]]. Paths between pairs live in Id of Σ — [[TypeTheory/Identity-Types]].
