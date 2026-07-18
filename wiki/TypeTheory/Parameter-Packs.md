---
type: knowledge
domain: tech
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
---

# Parameter Packs and Nominal Tuples

Swift **parameter packs** (Swift 5.9+) abstract over a *variable number* of types and values. This page frames the stack around one design goal:

> **Lift** an arbitrary structural tuple `(T₀, T₁, …)` into a **nominal** generic type `Tuple<each T>` (or any other `struct Foo<each T>`) so the heterogeneous list can gain extensions, conformances, and API that bare tuples historically could not.

**SE stack:** [[Content/SE-0393-Parameter-Packs]] → [[Content/SE-0398-Variadic-Generic-Types]] → [[Content/SE-0399-Tuple-of-Value-Pack-Expansion]] → [[Content/SE-0408-Pack-Iteration]]  
**Earlier wishlist:** [[Content/Generics-Manifesto-Major-Extensions]] (variadic generics + structural extensions)  
**People:** [[People/Holly-Borla]], [[People/Slava-Pestov]]

---

## Why lift tuples?

Structural tuples are lightweight product types ([[TypeTheory/ProductCoproduct]]), but for years they were second-class:

| Pain | Consequence |
|---|---|
| Fixed-arity overloads | `==` / `<` / `zip` copied up to N=6 in the stdlib |
| No user conformances | “Only struct/enum/class types can conform to protocols” |
| No natural extension site | Cannot write `extension (…): Equatable` as ordinary user code |
| Erase or overload | `Any…`, single-tuple args, or N overloads |

The Generics Manifesto wanted **variadic generics** and **extensions of structural types** (tuple `Equatable` if all elements are). Packs deliver the first; **nominal lift** is how libraries get the second without waiting for full structural extension of every tuple shape.

```swift
/// Conceptual target: a *named* product over an arbitrary pack
struct Tuple<each Element> {
  var value: (repeat each Element)   // structural storage
}

extension Tuple: Equatable where repeat each Element: Equatable {
  static func == (lhs: Self, rhs: Self) -> Bool {
    for (l, r) in repeat (each lhs.value, each rhs.value) {
      guard l == r else { return false }
    }
    return true
  }
}
```

`Tuple<each Element>` is a **real type constructor**: you can put it in APIs, constrain it, specialize it, and document it. The structural `(repeat each Element)` remains the efficient packing of the elements.

---

## Three layers (do not collapse them)

```text
type parameter pack   each T          // list of types (not a first-class type)
value parameter pack  each value      // list of values (not a first-class value)
pack expansion        repeat each T   // expands into a surrounding *list* context

abstract tuple type   (repeat each T) // structural *container* for one pure pack
nominal variadic type struct S<each T> { var x: (repeat each T) }  // named lift
```

### Packs are not tuples

[[Content/SE-0393-Parameter-Packs]] **rejects** modeling packs as “tuples with abstract elements.” Reasons:

1. **Splat ambiguity** — pass-as-one-tuple vs flatten-to-arguments; easy footgun once tuples conform to protocols.  
2. **Zip** needs a clear pack/tuple distinction.  
3. Packs are not first-class values/types; they only appear in expansion / requirement positions.

So the language keeps packs *distinct*, then **uses abstract tuples as the standard box** when you need a first-class value (return type, stored property, local binding).

### Abstract tuple = pack as a value

[[Content/SE-0399-Tuple-of-Value-Pack-Expansion]]: a tuple whose *only* element structure is `repeat each T` (unlabeled) is an **abstract tuple**. You can:

```swift
func tuplify<each T>(_ value: repeat each T) -> (repeat each T) {
  (repeat each value)          // pack → abstract tuple
}

func expand<each T>(_ t: (repeat each T)) {
  repeat print(each t)         // abstract tuple → pack again (SE-0399)
}
```

Restrictions (as shipped): expand only pure abstract tuples, not concrete `(1, "x")` or mixed `(1, repeat each T)` — those are future directions.

---

## Capability ladder

| SE | Swift | What it unlocks for the lift story |
|---|---|---|
| [[Content/SE-0393-Parameter-Packs]] | 5.9 | `each` / `repeat each` on **functions**; same-shape inference; abstract tuple *types* in params/results of functions |
| [[Content/SE-0398-Variadic-Generic-Types]] | 5.9 | `struct`/`class`/`typealias` with `each` — **`Tuple<each T>`**, `ZipSequence<each S>`, stored `(repeat each T)` |
| [[Content/SE-0399-Tuple-of-Value-Pack-Expansion]] | 5.9 | Treat abstract tuple **values** as packs inside `repeat` — round-trip pack ↔ tuple |
| [[Content/SE-0408-Pack-Iteration]] | 6.0 | `for x in repeat each …` — implement elementwise `==`, validation, short-circuit without throw hacks |

### Minimal “lift” sketch (end-to-end)

```swift
// 1. Function-level pack (SE-0393)
func makeTuple<each T>(_ xs: repeat each T) -> Tuple<repeat each T> {
  Tuple(value: (repeat each xs))
}

// 2. Nominal type abstracting the pack (SE-0398)
struct Tuple<each Element> {
  var value: (repeat each Element)
}

// 3. Operate on stored abstract tuple (SE-0399 + SE-0408)
extension Tuple {
  func forEach(_ body: (Any) -> Void) {
    // element types differ → often map via pack expansion into typed helpers
    repeat body(each value as Any)  // illustrative; real code uses typed helpers
  }
}

extension Tuple: Equatable where repeat each Element: Equatable {
  static func == (lhs: Self, rhs: Self) -> Bool {
    for (l, r) in repeat (each lhs.value, each rhs.value) {  // SE-0408
      guard l == r else { return false }
    }
    return true
  }
}
```

SE-0398 rules that matter for this pattern:

- At most **one** pack parameter per type (`struct S<each T, each U>` illegal; nest types for multiple packs).  
- Stored properties may contain expansions **inside** tuples/functions/other variadic types — not a bare `var x: repeat each T` (no “stored property packs” yet).  
- Empty pack: `Tuple<>` / `V< >` is a valid empty product.

---

## Structural extension vs nominal lift

| Approach | Status |
|---|---|
| Manifesto `extension<each T: Equatable> (repeat each T): Equatable` | Future — see [[Content/Parameter-Packs-Future-Directions]] § structural tuple conformances |
| Stdlib magic / [[Content/SE-0283-Tuples-Equatable-Comparable-Hashable]] | Accepted then **implementation revised/reverted**; not a stable structural-EHC story |
| **`struct Tuple<each T>` + conditional conformances** | Available with SE-0398 + packs; library-controlled |

For library authors, **nominal lift is the reliable path**: you control the type, ABI, and conformances; the pack lives in a field of abstract tuple type.

---

## Same-shape and single-element unwrapping

From SE-0393 (inferred, not user-spelled):

- Parallel packs in one expansion / same-type-pack requirement → **same shape** (same length).  
- `(repeat each T)` with a **one-element** pack substitutes as a **scalar**, not a 1-tuple — keeps the programming model free of ubiquitous `.0` unwraps.

These rules keep `Tuple` / `zip` APIs ergonomic when packs collapse to 0 or 1 elements.

---

## Map to InductiveKeyPath / optics

| Pack idea | Optics angle |
|---|---|
| Variable-arity products | Multi-focus / “parts of” as packs of fields rather than fixed N overloads |
| Nominal `Tuple<each T>` | A place to hang `Equatable` / optics algebras that bare tuples refuse |
| Not a GADT | Packs abstract **arity of a product**, not per-case intermediate types of a sum/path — still need [[GADT]] for inductive paths |
| Variadic `zip` of sequences | Multi-optic combination; free category still path-shaped, not pack-shaped |

IKP’s spine remains binary (`Root`/`Next`/`Value`); packs are the language answer to the manifesto’s **variadic** half, complementary to the existential half ([[TypeTheory/Swift-Existential-Evolution]]).

---

## Source chain

1. [[Content/Generics-Manifesto-Major-Extensions]] — pre-history  
2. [[Content/SE-0283-Tuples-Equatable-Comparable-Hashable]] — structural EHC attempt (accepted → revised/reverted)  
3. [[Content/SE-0393-Parameter-Packs]] — packs on functions  
4. [[Content/SE-0398-Variadic-Generic-Types]] — packs on types (**nominal lift**)  
5. [[Content/SE-0399-Tuple-of-Value-Pack-Expansion]] — abstract tuple ↔ pack  
6. [[Content/SE-0408-Pack-Iteration]] — `for-in` over packs  
7. [[Content/Parameter-Packs-Future-Directions]] — enums, stored packs, concrete expansion, projection  

## Related pages

[[Content/SE-0393-Parameter-Packs]] · [[Content/SE-0398-Variadic-Generic-Types]] · [[Content/SE-0399-Tuple-of-Value-Pack-Expansion]] · [[Content/SE-0408-Pack-Iteration]] · [[Content/SE-0283-Tuples-Equatable-Comparable-Hashable]] · [[Content/Parameter-Packs-Future-Directions]] · [[Content/Generics-Manifesto-Major-Extensions]] · [[Content/Swift-Generics-Manifesto]] · [[TypeTheory/ProductCoproduct]] · [[TypeTheory/Higher-Kinded-Types]] · [[TypeTheory/Swift-Existential-Evolution]] · [[GADT]] · [[People/Holly-Borla]] · [[People/Slava-Pestov]]
