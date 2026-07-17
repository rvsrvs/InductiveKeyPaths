---
type: knowledge
domain: tech
created: 2026-07-17
updated: 2026-07-17
confidence: high
source: ingest
---

# Polymorphic Optics

**Simple** vs **polymorphic** optic types — when modifying a focus can change the type of the surrounding structure. Source: [[Content/Penner-Optics-By-Example-2020]] ch. 4; also foundational for Bow’s `P*` types in [[Reference/bow-optics]].

## Simple form

```haskell
type Lens' s a = Lens s s a a
-- structure and focus types do not change under set/over
```

Actions (simplified):

```haskell
view :: Lens' s a -> s -> a
set  :: Lens' s a -> a -> s -> s
over :: Lens' s a -> (a -> a) -> s -> s
```

## Polymorphic form

```haskell
Lens s t a b
```

| Param | Meaning |
|---|---|
| `s` | Structure **before** the action |
| `t` | Structure **after** the action |
| `a` | Focus **before** |
| `b` | Focus **after** |

```haskell
over :: Lens s t a b -> (a -> b) -> s -> t
set  :: Lens s t a b -> b -> s -> t
-- view typically still takes a simple lens (read-only; no type change required)
```

### Example: type-changing tuple slot

```haskell
_1 :: Lens (a, other) (b, other) a b
over _1 show (1, True)  -- → ("1", True)  :: (String, Bool)
```

### Example: type variable on a record

```haskell
data Promotion a = Promotion { _item :: a, _discountPercentage :: Double }

item :: Lens (Promotion a) (Promotion b) a b
```

Setting `_item` from `String` to `[String]` yields `Promotion [String]`.

## When you cannot use a lens

If **two** fields share one type parameter and you need to change both at once, a single Lens is the wrong optic — you need a [[Optics/Traversal]] (multiple foci, same type variable). Penner’s `Preferences a` (`_best`, `_worst`) is the textbook illustration.

## Same idea for other optics

Prisms, Traversals, Isos, etc. also have simple (`'`) and polymorphic forms. Example:

```haskell
_Right :: Prism (Either c a) (Either c b) a b
```

Unmatched side can still type-shift under polymorphic prism operations (`matching`).

## InductiveKeyPath / Bow mapping

| Encoding | Status |
|---|---|
| IKP `InductiveKeyPath<Root, Next, Value>` | 2-param monomorphic **read** (Getter-shaped) |
| Plan 3 writable paths | Still monomorphic `Root`/`Value` unless designed otherwise |
| Bow `PLens<S,T,A,B>` | Full 4-param polymorphic write-back — see [[Reference/bow-optics]] |
| Future IKP | Polymorphic write-back would mirror Penner/`PLens` `s t a b` |

Type-changing updates are **orthogonal** to intermediate-type preservation (`Next`): you can want both, either, or neither.

---

## Foundational polymorphic forms (profunctor paper)

[[Content/Pickering-Gibbons-Wu-Profunctor-Optics]] opens with four-parameter concrete optics (order **`a b s t`**):

```haskell
data Lens  a b s t = Lens  { view :: s → a, update :: b × s → t }
data Prism a b s t = Prism { match :: s → t + a, build :: b → t }
```

Monomorphic lenses/prisms are the special case `a = b`, `s = t`. The paper chooses `a b s t` (not the
common `s t a b`) so `Lens a b` / `Prism a b` can be instances of `Profunctor` / `Cartesian` /
`Cocartesian` in the concrete↔profunctor translations. See [[Optics/Profunctor-Optics]].

## Related

[[Lens]] · [[Optics/Composition]] · [[Optics/Traversal]] · [[Prism]] · [[Reference/bow-optics]] · [[Content/Penner-Optics-By-Example-2020]] · [[Learning/Optics-By-Example]] · [[Content/Pickering-Gibbons-Wu-Profunctor-Optics]] · [[Optics/Profunctor-Optics]]
