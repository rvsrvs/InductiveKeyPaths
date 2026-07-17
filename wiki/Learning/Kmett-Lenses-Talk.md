---
type: knowledge
domain: tech
created: 2026-07-15
updated: 2026-07-15
confidence: high
source: ingest
---

# Kmett — Lenses, Folds, and Traversals (NYC, 2012)

**Title:** "Lenses, Folds, and Traversals"  
**Speaker:** [[People/Edward-Kmett]]  
**Venue:** New York Haskell User Group  
**Date:** 2012 (exact month varies by source; commonly cited as late 2012)  
**Slides:** `http://comonad.com/haskell/Lenses-Folds-and-Traversals-NYC.pdf`

The canonical reference for the [[Optics/Van-Laarhoven]] encoding of the full optic hierarchy.
First public presentation of a single parameterised type family covering every optic in Haskell's
`lens` library.

## What Was Novel

Prior to this talk, optics in Haskell were ad-hoc: the `data-lens` and `fclabels` libraries each
had their own bespoke types. Kmett showed that:

1. All optics share the shape `(a -> f b) -> s -> f t`.
2. Composition falls out for free from ordinary function composition `(.)`.
3. A single operator set (`.~`, `%~`, `^.`, etc.) works uniformly across all tiers.
4. The subtyping hierarchy emerges naturally from functor-constraint subsumption.

## Talk Structure (Key Sections)

### 1 — Motivation: the problem with bespoke lens types
- `data-lens`, `fclabels`, `lenses` all required explicit `Lens` wrapper types
- Composition required library-specific operators; no interop
- Introduced the "functional references" framing (Twan van Laarhoven, 2009)

### 2 — The Van Laarhoven insight
```haskell
type Lens s t a b = forall f. Functor f => (a -> f b) -> s -> f t
```
Composition is just `(.)`. No new typeclass needed.

### 3 — Constructing lenses
```haskell
lens :: (s -> a) -> (s -> b -> t) -> Lens s t a b
lens getter setter f s = setter s <$> f (getter s)
```
Any getter + setter pair becomes a `Lens` automatically.

### 4 — The functor trick for get and set
```haskell
-- view (uses Const):      f = Const a
view   :: Lens s t a b -> s -> a
view l = getConst . l Const

-- over (uses Identity):   f = Identity
over   :: Lens s t a b -> (a -> b) -> s -> t
over l f = runIdentity . l (Identity . f)
```

### 5 — Traversal: weakening to Applicative
```haskell
type Traversal s t a b = forall f. Applicative f => (a -> f b) -> s -> f t
```
Every `Lens` is a `Traversal`. `Data.Traversable.traverse` is a `Traversal` for free. See [[Optics/Traversal]].

### 6 — Fold and Getter (read-only tiers)
```haskell
type Fold    s a = forall f. (Contravariant f, Applicative f) => (a -> f a) -> s -> f s
type Getter  s a = forall f. (Contravariant f, Functor f)     => (a -> f a) -> s -> f s
```
`Const r` is both `Contravariant` and `Functor` → any `Getter` can be used as a `Fold`.

### 7 — Prism: Choice profunctor + partial matching
```haskell
type Prism s t a b = forall p f. (Choice p, Applicative f) => p a (f b) -> p s (f t)
```
Introduces the profunctor form for optics that need case discrimination. `preview :: Prism s t a b -> s -> Maybe a` and `review :: Prism s t a b -> b -> s` are the canonical operations. See [[Prism]], [[PrismLaws]].

### 8 — Setter: write-only
```haskell
type Setter s t a b = (a -> Identity b) -> s -> Identity t
```
No constraint on `f` beyond `Identity`; only `over` and `set` are meaningful.

### 9 — Operators and naming conventions
```haskell
(^.)  :: s -> Getter s a -> a           -- view
(.~)  :: Setter s t a b -> b -> s -> t  -- set
(%~)  :: Setter s t a b -> (a -> b) -> s -> t  -- over
(^..) :: s -> Fold s a -> [a]           -- toListOf
(^?)  :: s -> Fold s (First a) -> Maybe a  -- preview
```

### 10 — The optic lattice (full hierarchy)
```
Iso ──── Lens ─────────── AffineTraversal ──── Traversal ──── Fold ──── Getter
  \                      /                          |
   ──── Prism ──────────                            └── Setter
```

## Key Takeaways for InductiveKeyPath

| Kmett insight | How it applies to InductiveKeyPath |
|---|---|
| VL encoding unifies all optics | Swift must use separate types but can mirror the lattice |
| Composition via `(.)` | `branch(keyPath:child:)` + inductive structs play this role |
| Laws are the interface, not the representation | LensLaws P1–P8 and PrismLaws are the spec |
| Prism requires Choice (partial/sum-type selection) | `CaseKeyPath` / `@CasePathable` is Swift's answer |
| `Traversable ↔ Traversal` | Swift `Sequence.map` is the analog; full Traversal is future work |

## Related Pages

[[Optics/Van-Laarhoven]] · [[Optics/Traversal]] · [[People/Edward-Kmett]] · [[Lens]] · [[LensLaws]] · [[Prism]] · [[PrismLaws]] · [[AffineTraversal]] · [[Optics/Iso]] · [[OpticsAlgebra]]
