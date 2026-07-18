---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2022-06
url: https://wwdcnotes.com/documentation/wwdc22-110353-design-protocol-interfaces-in-swift/
---

# WWDC22: Design protocol interfaces in Swift (110353)

**Session:** [WWDC 2022 · 110353](https://developer.apple.com/videos/play/wwdc2022/110353/)  
**Speaker:** [[People/Slava-Pestov]] (Swift Compiler team)  
**Community notes:** [wwdcnotes.com](https://wwdcnotes.com/documentation/wwdc22-110353-design-protocol-interfaces-in-swift/) (zntfdr)  
**Picks up from:** [[Content/WWDC22-Embrace-Swift-Generics]] (Holly Borla, 110352)  
**Era:** Swift **5.7** features — PAT existentials, constrained `some`/`any`, same-type protocol design

Advanced protocol design: **when type erasure is safe**, **constrained opaque/existential results**, and **same-type requirements** that collapse infinite associated-type towers into real data-model relationships. Knowledge landing: [[TypeTheory/Opaque-Types]]. Spec siblings: [[Content/SE-0309-Unlock-Existentials]], [[Content/SE-0346-Primary-Associated-Types]], [[Content/SE-0353-Constrained-Existentials]], [[Content/SE-0352-Implicit-Open-Existentials]].

## Three themes

1. **PATs + `any` — result type erasure** (producing vs consuming position)  
2. **Opaque results for encapsulation** — constrained opaque / constrained existential (`some`/`any` + PATs)  
3. **Same-type requirements** across related protocols (`AnimalFeed` ↔ `Crop`)

## 1. Type erasure of associated types on existentials

Farm model: `any Animal` array; `produce() -> CommodityType` where `CommodityType: Food`.

When you call a method that returns an associated type on an **existential**, Swift 5.7 **erases** that AT to an existential upper bound:

| Call | Static result |
|---|---|
| `(any Animal).produce()` | `any Food` (upper bound of `CommodityType`) |
| `(any Cloneable).clone()` → `Self` | `any Cloneable` (upper bound of `Self` is the protocol) |

### Producing position (safe erase)

Associated type on the **right of the arrow** (result). Calling produces a value of unknown concrete type that is always a subtype of the upper bound → store in `any Food` / etc. Always safe.

```swift
animals.map { animal in
  animal.produce()  // any Food — relationship to concrete Animal erased
}
```

### Consuming position (cannot erase)

Associated type in a **parameter** list (`eat(_: FeedType)`). Need a value of the *actual* concrete feed type. Upper bound `any AnimalFeed` does **not** convert into unknown `Hay` / etc.

```swift
// cannot safely pass arbitrary any AnimalFeed into animal.eat(...)
// unbox: pass any Animal into feed(_: some Animal) instead
```

**Rule:** type erasure helps **produce** AT values; for **consume**, unbox via `some` / generics ([[Content/SE-0352-Implicit-Open-Existentials]], same story as 110352).

Notes example protocol:

```swift
protocol Animal {
  associatedtype CommodityType: Food
  associatedtype FeedType: AnimalFeed
  func produce() -> CommodityType   // producing
  func eat(_: FeedType)             // consuming
  var isHungry: Bool { get }
}
```

## 2. Hide implementation details (opaque + PATs)

### Problem

`hungryAnimals` implemented with `lazy.filter` has concrete type  
`LazyFilterSequence<[any Animal]>` — exposes implementation; clients only need “iterable collection of animals.”

### Opaque result

```swift
var hungryAnimals: some Collection { lazy.filter { $0.isHungry } }
```

Hides concrete type **but** may hide *too much* — without Element, cannot call `Animal` methods on elements.

### Constrained opaque result (Swift 5.7)

```swift
var hungryAnimals: some Collection<any Animal> { … }
```

- Hides `LazyFilterSequence…`  
- Exposes `Element == any Animal` via **primary associated type** ([[Content/SE-0346-Primary-Associated-Types]])  
- Client loops get `any Animal` and can use protocol API  

### Constrained existential when underlying type varies

If the implementation may return **different** collection types across calls (eager array vs lazy filter), `some Collection<any Animal>` fails (single underlying type required). Use:

```swift
var hungryAnimals: any Collection<any Animal> { … }
```

→ [[Content/SE-0353-Constrained-Existentials]]. Signals: API may change representation; still fixed Element bound.

### Declaring PATs

Best primary ATs are those **usually chosen by the caller** (e.g. `Collection.Element`), not implementation details (`Iterator`). Often mirror generic parameters of concrete conformers (`Array<Element>`, `Set<Element>`).

## 3. Identify type relationships (same-type requirements)

Goal: one `feedAnimal(_ animal: some Animal)` that grows the right crop and feeds the animal.

Without same-type constraints, naive protocols:

```text
AnimalFeed.CropType : Crop
Crop.FeedType : AnimalFeed
```

yield an **infinite tower** of nested ATs. Chaining  
`grow()` → `harvest()` returns  
`(some Animal).FeedType.CropType.FeedType`  
which is **not** guaranteed equal to `(some Animal).FeedType` that `eat` expects — program ill-typed even though “structurally” plausible.

Worse: accidental `Alfalfa.harvest() -> Scratch` can still satisfy unconstrained protocols while breaking the real invariant (grow then harvest returns original feed).

### Collapse with same-type requirements

```swift
protocol AnimalFeed {
  associatedtype CropType: Crop where CropType.FeedType == Self
  static func grow() -> CropType
}

protocol Crop {
  associatedtype FeedType: AnimalFeed where FeedType.CropType == Self
  func harvest() -> FeedType
}
```

Diagram collapses to a **pair** of related types per concrete family:

| Family | Animal | Feed | Crop |
|---|---|---|---|
| Cow | Cow | Hay | Alfalfa |
| Chicken | Chicken | Scratch | Millet |

Then:

```text
animal.FeedType.grow() → Crop
.harvest() → animal.FeedType   // same type by where clause
animal.eat(feed)
```

Generic code can **chain** protocol requirements safely. Same-type requirements encode data-model equivalences that unconstrained ATs leave too general.

## Map to InductiveKeyPath

| Session idea | IKP |
|---|---|
| Producing AT on `any` | Endpoint ops that return `Value` / known types can work through constrained existentials |
| Consuming AT on `any` | Ops that need a fixed intermediate `Next` / same concrete tail → open or Plan 6 generics |
| `some P<A>` / `any P<A>` | `some`/`any InductiveKeyPathElement<Next, Value>` |
| Same-type across protocols | Path algebra / composition where intermediate types must match; protocol `where` clauses on optics |
| Prefer precise relationships over “general” ATs | Don’t leave recursive path interfaces under-specified — erase only where safe |
| Hide lazy/concrete collection types | Opaque API boundaries for path views without exposing internal enums |

## Related pages

[[Content/WWDC22-Embrace-Swift-Generics]] · [[People/Slava-Pestov]] · [[People/Holly-Borla]] · [[TypeTheory/Opaque-Types]] · [[Content/SE-0309-Unlock-Existentials]] · [[Content/SE-0346-Primary-Associated-Types]] · [[Content/SE-0353-Constrained-Existentials]] · [[Content/SE-0352-Implicit-Open-Existentials]] · [[Content/SE-0335-Existential-Any]] · [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] · [[Content/Groff-Improving-UI-of-Generics-2019]] · [[GADT]] · [[KeyPathElement]] · [[InductiveKeyPath]]
