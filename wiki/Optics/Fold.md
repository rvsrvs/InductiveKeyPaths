---
type: knowledge
domain: tech
created: 2026-07-17
updated: 2026-07-17
confidence: high
source: ingest
---

# Fold

A **Fold** focuses **zero or more** values in a structure for **reading / querying only**. It does not update. In the hierarchy it is the read-only half of a [[Optics/Traversal]].

Primary source for this page: [[Content/Penner-Optics-By-Example-2020]] ch. 6 (Haskell `lens`). Encoding background: [[Optics/Van-Laarhoven]], [[Learning/Kmett-Lenses-Talk]].

## Simplified type

```haskell
-- Simple fold: no polymorphic write-back
Fold s a
-- "Given structure s, focus zero or more a's"
```

A fold specifies **how to find** foci, not **how to combine** them. Combining is the **action** (`toListOf`, `sumOf`, `lengthOf`, …).

## Position in the hierarchy

```
Lens  ──► Getter ──► Fold
Traversal ───────────► Fold
Prism  ──► (as fold: 0 or 1 focus)
```

Every [[Lens]] is a Fold (exactly one focus). Every Traversal is a Fold. Drops write capability.

Van Laarhoven (constraint form): `Contravariant f, Applicative f` — see [[Optics/Van-Laarhoven]].

## Core combinators (lens)

| Combinator | Idea |
|---|---|
| `folded` | `Foldable f => Fold (f a) a` — each element of a foldable container |
| `toListOf` / `(^..)` | Collect foci as `[a]` |
| `both` | Both sides of a same-type bitraversable (e.g. `(a,a)`, `Either a a`) |
| `each` | “Break into same-typed pieces” (tuples, lists, `Text`, …) |
| `folding` | `(s -> f a) -> Fold s a` with `Foldable f` — custom projection |
| `to` | `(s -> a) -> Getter s a` — interleave pure functions in a path |

**Rule of thumb for actions:** take a list function name and add `-Of` — `sum` → `sumOf`, `minimum` → `minimumOf`, …

## Composition

Folds compose like other optics: `roster ^.. folded . role` focuses each crew member’s role. A Lens used as a Fold mentally becomes `Fold s a` from `Lens' s a`.

## `view` / `(^.)` on folds

Possible but surprising: with multiple foci, monoidal `<>` / `mempty` is used. Prefer `toListOf` / `foldOf` when intent is multi-focus.

## Relevance to InductiveKeyPath

| Haskell Fold idea | Swift / project status |
|---|---|
| `folded` over collections | No first-class Fold type; collection work is ordinary Swift + future [[Optics/Traversal]] (Plan 4) |
| Lens-as-Fold | Read-only `InductiveKeyPath` / `LensTypes` already acts as a single-focus getter |
| Multi-focus queries | Would fall out of Traversal + fold actions, not intermediate-type algebra |

Folds do **not** need intermediate-type preservation for most queries; the IKP value-add is path identity and prefix algebra on **single** paths (see [[OpticsAlgebra]]).

## Related

[[Optics/Traversal]] · [[Lens]] · [[Optics/Composition]] · [[Optics/Van-Laarhoven]] · [[Content/Penner-Optics-By-Example-2020]] · [[Learning/Optics-By-Example]] · [[Reference/bow-optics]]
