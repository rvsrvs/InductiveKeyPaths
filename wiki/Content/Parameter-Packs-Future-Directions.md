---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: medium
source: ingest
url: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0393-parameter-packs.md
---

# Parameter Packs — Future Directions

Open work after the shipped Swift 5.9–6.0 pack stack. Collected from SE-0393 / 0398 / 0399 / 0408 “Future directions” sections. **Shipped baseline:** [[TypeTheory/Parameter-Packs]].

Status tags below are **relative to those proposals** (not a guarantee of Swift release order).

---

## 1. Variadic generic enums (and finishing classes)

**Source:** [[Content/SE-0398-Variadic-Generic-Types]] future directions.

SE-0398 allows packs on **structs, classes, actors, typealiases**. **Enums are deferred** to a follow-up. Classes need completed subclassing rules (today, subclassing a variadic class is restricted at use; making every variadic class `final` was rejected as an ABI trap).

### Why enums matter for the lift story

Nominal products are only half of ADTs ([[TypeTheory/ProductCoproduct]]). A pack-parameterized **sum** would look like:

```swift
// Illustrative future — not shipped SE-0398
enum Either<each Case> {
  // payload / case shape over a pack — design TBD
}
```

Or pack-indexed case lists for free heterogeneous “one of N” types. Until then:

| Product (shipped) | Sum (still awkward) |
|---|---|
| `struct Tuple<each T>` | Fixed enums / overloads / type erasure |
| Abstract tuple storage | No pack-native enum payload story |

**IKP angle:** inductive paths are **sums of products** (leaf vs branch). Packs help multi-field products; they do **not** replace [[GADT]] for per-case intermediate types. Variadic enums would still not be GADTs unless cases introduce their own type variables.

---

## 2. Stored property packs

**Source:** SE-0398 future directions.

Today a variadic type stores a pack only **inside** a tuple (or function type / nested variadic type):

```swift
struct S<each T> {
  var a: (repeat each T)        // required wrapper
  // var b: repeat each T       // future: stored property pack
}
```

Future sketch:

```swift
struct S<each T> {
  var a: repeat each Array<T>
}
```

**Expressivity:** SE-0398 claims little is lost *today* because abstract tuples convert to packs ([[Content/SE-0399-Tuple-of-Value-Pack-Expansion]]). The win is **syntax and layout clarity** — no obligatory product wrapper field when the nominal type *is* the pack.

For `Tuple<each T>`, the field `value: (repeat each T)` is exactly this workaround made into the public model.

---

## 3. Concrete-tuple expansion (and mixed tuples)

**Source:** [[Content/SE-0399-Tuple-of-Value-Pack-Expansion]] future directions.

Shipped SE-0399 expands only **abstract** tuples `(repeat each T)`. Invalid today:

```swift
let concrete = (true, "two", 3)
// repeat print(each concrete)           // future
let mixed = (1, repeat each value)
// repeat print(each mixed)              // future (pack among other elements)
```

Also listed:

- **Packs into `Array`** when elements share a type/conformance  
- **Lift “single pack, no label” restriction** so a pack can sit among labeled sibling tuple elements and still expand  

### Why this matters

Unifies “every tuple is expandable” with pack syntax. Reduces the gap between concrete products and abstract pack boxes. Until then, libraries either:

1. Stay in the abstract-tuple / nominal-`Tuple` world, or  
2. Manually index concrete tuples (`.0`, `.1`, …) or use fixed overloads  

---

## 4. Pack element projection

**Source:** SE-0393 future directions.

Expansions iterate **all** elements. Projection needs random access or cross-function break-up:

| Style | Idea |
|---|---|
| **Dynamic** `t[i: Int]` | Element as opaque/`any` opened type; erase to return |
| **Typed** key-path / `PackIndex` | Know the element type up front |

SE-0393 ties typed projection to **positional tuple key-paths** + pack-as-tuple:

```swift
struct Tuple<each Elements> {
  var elements: (repeat each Elements)
  subscript<Value>(keyPath: KeyPath<(repeat each Elements), Value>) -> Value {
    elements[keyPath: keyPath]
  }
}
```

Natural extension of the nominal-lift pattern: `Tuple` becomes a key-path root over its structural product.

---

## 5. Local value packs & explicit pack syntax

**Source:** SE-0393.

```swift
// Local pack (future generalization of value packs)
let tt: repeat each T = repeat each t

// Explicit concrete pack in constraints (strawman)
extension Variadic where T == {Int, String} {}
```

Today packs are mostly **inferred** via matching rules, not written as `{Int, String}` literals.

---

## 6. Value expansion operator / pack destructuring

**Source:** SE-0393.

- **Expansion operator** for scalars that *represent* lists (tuple → pack, array → pack) — SE-0399 shipped the abstract-tuple case without a required `.element` label.  
- **Destructuring** with known shape:

```swift
// Strawman from SE-0393
func firstRemoved<First, each Rest>() -> List<repeat each Rest>
  where (repeat each Element) == (First, repeat each Rest)
```

Enables head/tail on pack-backed lists — product-level recursion complementary to path GADTs.

---

## 7. Structural tuple conformances (language-level)

**Source:** SE-0393 “Tuple conformances”; [[Content/SE-0283-Tuples-Equatable-Comparable-Hashable]] history.

```swift
extension<each T: Equatable> (repeat each T): Equatable {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    for (l, r) in repeat (each lhs, each rhs) {  // + SE-0408
      guard l == r else { return false }
    }
    return true
  }
}
```

Depends on **parameterized extensions over non-nominal types** ([[Content/Generics-Manifesto-Parameterized-Declarations]], [[Content/Generics-Manifesto-Major-Extensions]]).

Until this exists, prefer:

1. Pack-based **free functions** on abstract tuples, and/or  
2. **Nominal** `Tuple<each T>: Equatable`  

SE-0283 attempted EHC via runtime magic and was revised/reverted — evidence that structural conformance is non-trivial.

---

## 8. Pack iteration follow-ons

**Source:** [[Content/SE-0408-Pack-Iteration]] future directions.

- **`guard let` over pack expansions** — e.g. variadic `zip`’s `next()` collecting `Optional` elements without scalar boilerplate  

SE-0408 already unlocked natural `for`/`return` short-circuit for `==`-style algorithms.

---

## 9. Multiple packs per type / labeled packs

**Source:** SE-0398 alternatives.

Today: **one** pack parameter per generic type (nest types for more). Futures:

- Multiple packs with **labels** (`struct S<each T, each U>`)  
- Or multi-pack types only constructible by inference (rejected as primary design)  

Affects APIs that are naturally binary products of packs (e.g. parallel argument packs without nesting).

---

## Priority map for “Tuple lift” authors

| Need | Use now | Wait for future |
|---|---|---|
| Named product over N fields | `struct Tuple<each T>` (SE-0398) | — |
| Store pack | `(repeat each T)` field | Stored property packs |
| Expand stored pack | SE-0399 | Concrete/mixed tuples |
| Elementwise `==` | SE-0408 on abstract tuple / nominal type | Structural `extension (repeat each T)` |
| Sum / case lists over packs | enums + overloads / erasure | Variadic enums |
| Random element access | manual / tuple key-paths where available | Pack subscripts / PackIndex |

## Related pages

[[TypeTheory/Parameter-Packs]] · [[Content/SE-0393-Parameter-Packs]] · [[Content/SE-0398-Variadic-Generic-Types]] · [[Content/SE-0399-Tuple-of-Value-Pack-Expansion]] · [[Content/SE-0408-Pack-Iteration]] · [[Content/SE-0283-Tuples-Equatable-Comparable-Hashable]] · [[Content/Generics-Manifesto-Major-Extensions]] · [[TypeTheory/ProductCoproduct]] · [[GADT]] · [[People/Holly-Borla]] · [[People/Slava-Pestov]]
