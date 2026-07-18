---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2022
url: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0353-constrained-existential-types.md
---

# SE-0353: Constrained existential types

**Proposal:** [SE-0353](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0353-constrained-existential-types.md)  
**Author:** Robert Widmann  
**Review manager:** Joe Groff  
**Status:** **Implemented (Swift 5.7)**  
**Impl note:** parameterized existentials (`-enable-parameterized-existential-types` during development)  
**Decision:** [Accepted](https://forums.swift.org/t/accepted-se-0353-constrained-existential-types/57560)

Gives **`any`** the same lightweight primary-associated-type constraints that [[Content/SE-0346-Primary-Associated-Types]] gave **`some`** / generics:

```swift
any Collection<String>
// ≈ any Collection where Element == String
```

Builds on [[Content/SE-0309-Unlock-Existentials]] (PAT protocols as existentials) and SE-0346 (PAT declaration + angle-bracket constraints). Pairs with [[Content/SE-0335-Existential-Any]] / [[Content/SE-0352-Implicit-Open-Existentials]]. Knowledge: [[TypeTheory/Opaque-Types]].

## Motivation

After SE-0309 you can write `any Producer` / `any Consumer`, but you **cannot** say they share an `Event` type — so you cannot safely pipe producers to consumers. Options were:

1. Homogenize to one concrete type + hand-written type erasers (`AnyProducer<Event>`), or  
2. Stay fully generic and lose heterogeneous lists.

Constrained existentials express: **type of producer doesn’t matter; event type does**.

```swift
struct EventSystem<Event> {
  var producers: [any Producer<Event>]
  var consumers: [any Consumer<Event>]
  mutating func add(_ producer: any Producer<Event>) { … }
}
```

## Solution

Primary associated type arguments on an existential become **same-type requirements**:

```swift
protocol P<T, U, V> { }
var xs: [any P<B, N, J>]
// "equivalent" to any P where P.T == B, P.U == N, P.V == J
```

Casts:

```swift
var x: any Sequence<T>
_ = x as any Sequence              // upcast — drop constraints
_ = x as! any Sequence<String>     // downcast — runtime Element check
```

### Member access (interaction with SE-0309)

If an associated type is made **concrete** by the existential, it no longer blocks members that use it in non-covariant positions:

```swift
// error: Element unknown
var c: any RangeReplaceableCollection = [1, 2, 3]
c.append(4)

// okay: Element == Int is known
var ic: any RangeReplaceableCollection<Int> = [1, 2, 3]
ic.append(4)
```

Covariant erasure of results can also land on constrained existentials:

```swift
// intSequence.lazyFilter { … } → any Sequence<Int>
```

Same story with [[Content/SE-0352-Implicit-Open-Existentials]] erasure after open.

### Variance

**Invariant** (like ordinary generics). This fails:

```swift
func up(from values: any Collection<NSView>) -> any Collection<Any> { return values } // rejected
```

(No free “map the box’s Element” coercion — would bake surprising ABI if implemented as `Array` reboxing.)

### Type equality

Logically equivalent spellings may be **distinct types** (e.g. `any P & Q<Int>` vs `any P<Int> & Q`) with **implicit conversions** both ways. Same “shape” + same substitutions (`any P<Int>` vs `any P<T>` where `T == Int`) are the same type.

## ABI / deployment

- Conceptually **additive** (no ABI break to existing symbols).  
- Needs **runtime / ABI support** for parameterized existentials — **not** backwards-deployable to older OS runtimes without availability constraints.

## Alternatives / future

| Rejected / deferred | Note |
|---|---|
| `any (Collection where Element == Int)` | Verbose; fights SE-0346 direction |
| Generalized constraints `any Collection<.Index == …>` | Future |
| `any Collection<some View>` | Opaque + constrained existential combo — future |
| Nested openers `any<T: View> Collection<T>` | “Even more generalized existentials” — future |

## Relationship to InductiveKeyPath

IKP’s recursive child **is** a constrained existential:

```swift
any InductiveKeyPathElement<Next, Value>
// Root == Next, Value == Value  (primary associated types bound)
```

| SE-0353 idea | IKP |
|---|---|
| Bind PATs on `any` | Endpoints of the tail are **known** (`Next`, `Value`) |
| More members usable when ATs concrete | Operations on the box that need `Root`/`Value` stay type-safe |
| Heterogeneous concrete types, shared params | Many concrete path shapes, same endpoint types |
| Still a box | Plan 6 still needed for Embedded / zero-cost identity |
| Invariance | No free subtype between different `Next`/`Value` bindings |

Stack position:

1. [[Content/SE-0346-Primary-Associated-Types]] — declare PATs; constrain in generics/`some`  
2. [[Content/SE-0335-Existential-Any]] — write `any`  
3. [[Content/SE-0309-Unlock-Existentials]] — PAT protocols as types  
4. **SE-0353** — `any P<Args…>` same-type constraints  
5. [[Content/SE-0352-Implicit-Open-Existentials]] — open into generics at calls  

---

## WWDC22 teaching

[[Content/WWDC22-Design-Protocol-Interfaces]]: when a result may be **eager or lazy** (different underlying types), return `any Collection<any Animal>` instead of `some Collection<…>` — constrained existential for varying representation with fixed Element.

## Related pages

[[Content/SE-0346-Primary-Associated-Types]] · [[TypeTheory/Opaque-Types]] · [[Content/WWDC22-Design-Protocol-Interfaces]] · [[People/Slava-Pestov]] · [[KeyPathElement]] · [[GADT]] · [[InductiveKeyPath]] · [[Content/SE-0309-Unlock-Existentials]] · [[Content/SE-0335-Existential-Any]] · [[Content/SE-0352-Implicit-Open-Existentials]] · [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] · [[TypeTheory/Existential-Types]]
