---
type: knowledge
domain: tech
created: 2026-07-15
updated: 2026-07-17
confidence: high
source: ingest
---

# Van Laarhoven Encoding

The representation of optics as higher-rank polymorphic functions first described by Twan van Laarhoven
(2009 blog post) and systematised by [[People/Edward-Kmett]] in the `lens` library. All optic types share
the same shape; only the **type-class constraint on `f`** varies.

Source: [[Learning/Kmett-Lenses-Talk]] (NYC Haskell User Group, 2012).

## Core Signature

```haskell
(a -> f b) -> s -> f t
```

- `s` = source type (the whole)
- `t` = modified source type after update
- `a` = focus type (the part)
- `b` = modified focus type after update
- `f` = functor — constrained differently per optic tier

**Monomorphic simplification** (read-only / same-type modification):

```haskell
(a -> f a) -> s -> f s
```

## Optic Hierarchy by Functor Constraint

| Optic | Constraint on `f` | Notes |
|---|---|---|
| `Iso s t a b` | `Profunctor p, Functor f` | Full profunctor form; lossless both directions |
| `Lens s t a b` | `Functor f` | Exactly one focus; total |
| `Prism s t a b` | `Choice p, Applicative f` | 0-or-1 focus; partial + constructor |
| `AffineTraversal s t a b` | `Functor f, Pointed f` | 0-or-1 focus (no constructor) |
| `Traversal s t a b` | `Applicative f` | 0-or-more foci |
| `Fold s a` | `Contravariant f, Applicative f` | Read-only traversal |
| `Getter s a` | `Contravariant f, Functor f` | Read-only lens |
| `Setter s t a b` | `f = Identity` | Write-only |

Stricter constraint ↔ more specific optic. Weaker constraint ↔ more general (fewer guarantees).

## The Functor Trick

The same optic value plays different roles depending on which concrete `f` the caller substitutes:

```haskell
-- view  (getter):   f = Const a
view l s = getConst (l Const s)

-- over  (modifier): f = Identity
over l f s = runIdentity (l (Identity . f) s)

-- toList (fold):    f = Const [a]
toListOf l s = getConst (l (\a -> Const [a]) s)

-- traverse action: f = an Applicative effect
traverseOf l act s = l act s
```

The type system enforces which uses are legal: a `Fold` (Contravariant + Applicative) cannot be
used for modification because `Const r` is contravariant — it rejects `Identity`.

## Composition

Because each optic is just a function, optic composition is ordinary function composition `(.)`:

```haskell
-- lens . lens = lens
--   (Functor ∩ Functor = Functor)
-- lens . traversal = traversal
--   (Functor ∩ Applicative = Applicative, since Applicative ⊂ Functor)
-- prism . prism = prism
-- lens . prism = affine traversal
```

The functor constraint of a composed optic is the **intersection** (most specific common supertype)
of the constraints of its components. This gives composition its subtyping semantics for free.

## Comparison with Profunctor Encoding

An alternative encoding replaces the functor `f` with a profunctor `p`:

```haskell
type OpticP p f s t a b = p a (f b) -> p s (f t)
```

Both encodings are equivalent in expressiveness. The Van Laarhoven form is more common in practice
(easier for GHC to infer, simpler operator API). The profunctor form makes the categorical structure
more explicit.

## Relevance to InductiveKeyPath (Swift)

Swift `KeyPath<Root, Value>` is a compiler-native encoding that cannot be user-defined in the same
polymorphic way. InductiveKeyPath approximates the hierarchy:

| VL optic | Swift analogue |
|---|---|
| `Getter s a` | `KeyPath<S, A>` / `InductiveKeyPath` |
| `Setter s t a b` | `WritableKeyPath<S, A>` |
| `Lens s t a b` (mono) | `WritableKeyPath` + getter = `WritableLensTypes` (Plan 3) |
| `Prism s t a b` | `CaseKeyPath<S, A>` + `InductiveCasePath` |
| `Traversal` | not yet in InductiveKeyPath |

The key difference: Haskell's VL encoding achieves composition through the type system alone;
Swift must build composition via the `branch(keyPath:child:)` API and inductive struct types.

## Related Pages

[[Optics/Iso]] · [[Optics/CaseKeyPath]] · [[Optics/Traversal]] · [[People/Edward-Kmett]] · [[Lens]] · [[Prism]] · [[LensLaws]] · [[PrismLaws]] · [[Learning/Kmett-Lenses-Talk]]

---

## Optic ingredients chart (Penner appendix)

[[Content/Penner-Optics-By-Example-2020]] §18.4 summarises VL constraints for reading type errors:

| Optic | Constraints on `f` / `p` |
|---|---|
| Lens | `Functor f` |
| Fold | `Contravariant f`, `Applicative f` |
| Traversal | `Applicative f` |
| Setter | `Settable f` |
| Getter | `Contravariant f`, `Functor f` |
| Iso | `Functor f`, `Profunctor p` |
| Prism | `Applicative f`, `Choice p` |
| Review | `Settable f`, `Profunctor p`, `Bifunctor p` |

Common action “runners”: `view` → `Const`; `set`/`over` → `Identity`; fold queries → `Const`; `review` → `Tagged`. Composing optics **unions** constraints; the action picks a concrete `f` that satisfies the union.
