---
type: knowledge
domain: tech
created: 2026-07-15
updated: 2026-07-18
confidence: high
source: ingest
---

# Traversal

A **Traversal** targets **zero or more foci** inside a structure, supporting both read (fold) and
update (map) in a single composable optic. It generalises both [[Lens]] (exactly one focus) and
[[Prism]] (zero-or-one focus with construction).

Source: [[Learning/Kmett-Lenses-Talk]] (NYC Haskell User Group, 2012).

## Van Laarhoven Definition

```haskell
type Traversal s t a b = forall f. Applicative f => (a -> f b) -> s -> f t
```

The constraint is `Applicative f` — strictly weaker than `Functor f` (Lens), which means every
`Lens` is automatically a `Traversal`, but not vice versa. See [[Optics/Van-Laarhoven]].

## Formal Laws

Let `l :: Traversal s t a b`.

**Naturality** — for any natural transformation `η : F ~> G`:

```
η ∘ traverseOf l f  =  traverseOf l (η ∘ f)
```

**Purity** (identity functor):

```
traverseOf l pure  =  pure          -- where pure :: a -> Identity a
```

**Fusion** (composition of effects):

```
fmap (traverseOf l f) ∘ traverseOf l g
  =  getCompose ∘ traverseOf l (Compose ∘ fmap f ∘ g)
```

These are the standard `Traversable` laws lifted to the optic level. They ensure effects compose
properly and the traversal visits each focus exactly once.

## Position in the Optic Hierarchy

```
Iso
 ├─ Lens ──────────────┐
 │                     ├─ AffineTraversal ─── Traversal ─── Fold
 └─ Prism ─────────────┘                                  └── Setter
```

- Every `Lens` is a `Traversal` (single mandatory focus satisfies the multi-focus contract)
- Every `Prism` is a `Traversal` (zero-or-one focus satisfies multi-focus)
- `AffineTraversal` = `Lens` ∩ `Prism` (zero-or-one focus without constructor)
- `Fold` = read-only `Traversal` (returns `Const r`, not a new structure)
- `Setter` = write-only `Traversal` (uses `Identity`)

## Operations

```haskell
-- Apply an effectful action to each focus
traverseOf :: Applicative f => Traversal s t a b -> (a -> f b) -> s -> f t

-- Collect all foci into a list (uses Const [a])
toListOf   :: Traversal s t a b -> s -> [a]

-- Update every focus purely
over       :: Traversal s t a b -> (a -> b) -> s -> t

-- Count foci
lengthOf   :: Traversal s t a b -> s -> Int
```

## Canonical Examples

```haskell
-- Both elements of a pair
both :: Traversal (a, a) (b, b) a b
both f (x, y) = (,) <$> f x <*> f y

-- Every element in a list
traversed :: Traversable t => Traversal (t a) (t b) a b
traversed = traverse   -- Data.Traversable.traverse IS a Traversal

-- Composing traversals: all characters in a list of strings
allChars :: Traversal [String] [String] Char Char
allChars = traversed . traversed
```

## Relationship to `Traversable`

Haskell's `Traversable` typeclass `traverse :: Applicative f => (a -> f b) -> t a -> f (t b)`
is exactly a `Traversal (t a) (t b) a b`. The `lens` library exposes this as `traversed`.

This means any `Traversable` container (lists, trees, `Maybe`, etc.) immediately gives a `Traversal`
over its elements — no additional work required.

## Relevance to InductiveKeyPath (Swift)

InductiveKeyPath does not yet have a `Traversal` type. Candidate future directions:

| Haskell | Swift equivalent (planned) |
|---|---|
| `traversed` over `[A]` | `ForEach` / `map` over a `WritableKeyPath` to an array element |
| `both` over `(A, A)` | product traversal over two `WritableKeyPath`s with same focus type |
| `traverse` over `Optional<A>` | `InductiveCasePath` used as an `AffineTraversal` |

The [[AffineTraversal]] page covers the zero-or-one case already present in the project.

A full `Traversal` would require Swift to support `Applicative`-style effect composition, which
maps to the `sequence` / `reduce` patterns in async Swift.

## Related Pages

[[Optics/Van-Laarhoven]] · [[Optics/Profunctor-Optics]] · [[Optics/Iso]] · [[AffineTraversal]] · [[Lens]] · [[Prism]] · [[LensLaws]] · [[PrismLaws]] · [[People/Edward-Kmett]] · [[Learning/Kmett-Lenses-Talk]] · [[Content/Pickering-Gibbons-Wu-Profunctor-Optics]]

---

## Penner notes ([[Content/Penner-Optics-By-Example-2020]] ch. 7)

### Laws (practical form)

1. **Respect purity** — `traverseOf t pure == pure` (Identity / pure effect is a no-op on structure).
2. **Consistent focuses** — the set of foci should not depend on the effectful action chosen (same positions visited).

### `partsOf`

`partsOf` turns a Traversal into a **Lens onto a list of all foci**: get collects foci in order; set zips replacements back into those positions (excess list elements ignored; shortfall leaves tails). Enables bulk reorder/sort across word boundaries, etc. Polymorphic `partsOf` can type-change all foci together.

### Hierarchy reminder (book)

Fold is Traversal without write; Traversal generalises Lens (1 focus) and Prism (0–1). Composition with weaker optics yields the more general type — see appendix table on [[Optics/Composition]].

---

## Profunctor / FunList view ([[Content/Pickering-Gibbons-Wu-Profunctor-Optics]])

Concrete traversal is characterised by an isomorphism with a **hole list** (`FunList A B T`): a structure
is a finite ordered sequence of `A` foci plus a pure way to refill holes with `B`s to rebuild `T`.

Profunctor form (needs the full triple of strengths):

```haskell
type TraversalP a b s t =
  ∀p. (Cartesian p, Cocartesian p, Monoidal p) ⇒ p a b → p s t
```

`Monoidal` (`par` / `empty`) sequences multi-focus effects; Lens∘Prism alone only needs Cartesian+Cocartesian
(paper’s fifth lattice point — see [[AffineTraversal]], [[Optics/Profunctor-Optics]]). Equivalence of
concrete `Traversal` records and `TraversalP` is Theorem 4 in the paper (via `traverse` / `fuse` on `FunList`).

---

## Swift `Sequence` / `Collection` nesting ([[Content/SE-0157-Recursive-Protocol-Constraints]])

Swift 4.1+ allows recursive associated-type constraints such as
`SubSequence: Sequence where SubSequence.SubSequence == SubSequence`. That makes
nested collection shapes **compiler-enforced**, so traversals over
collections-of-collections (or `dropFirst`/`slice` pipelines) do not restate
“subsequence is still a sequence” at every generic use site. Distinct from IKP’s
value-level path induction, but essential for Collection-shaped multi-focus optics.
