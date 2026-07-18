---
type: knowledge
domain: tech
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: manual
aliases:
  - History of Swift Existentials
  - HistoryOfProtocols
---

# Swift Existential Evolution

How Swift’s **existential types** grew out of Objective-C protocols, hit the PAT wall, gained `some`/`any`, and finally unlocked constrained PAT existentials. Deep reference for the dual: [[TypeTheory/Opaque-Types]]. Classical ∃ theory: [[TypeTheory/Existential-Types]].

> Narrative adapted from repo root `HistoryOfProtocols.md`, expanded with first-class wiki sources (Generics Manifesto, SE stack, WWDC22).

## Timeline (at a glance)

| Era | What you wrote | What it meant | Wiki |
|---|---|---|---|
| Objective-C | `id<Drawable>` | Any object that draws; type hidden | (this section) |
| Swift 1–5.5 | `var shape: Drawable` | Same idea; **implicit** existential; looks like a concrete type | below |
| Swift 4.1 | recursive `SubSequence: Sequence` | PAT *constraints* honest; still no PAT-as-type | [[Content/SE-0157-Recursive-Protocol-Constraints]] |
| ~2016 | (roadmap) | Generalized existentials + opening | [[Content/Swift-Generics-Manifesto]] |
| ~2019 | (UI vision) | Type- vs value-level; `some`/`any` dual | [[Content/Groff-Improving-UI-of-Generics-2019]] |
| Swift 5.1 | `-> some Drawable` | Opaque result; **compiler** knows type | [[Content/SE-0244-Opaque-Result-Types]] |
| Swift 5.6 | `any Drawable` | Explicit box; dual of `some` | [[Content/SE-0335-Existential-Any]] |
| Swift 5.7 | `any Collection<Int>`, open into generics | PAT wall falls; constrained `any`; unbox | SE-0309 · 0346 · 0352 · 0353 |
| WWDC22 | pedagogy | Prefer `some`; produce vs consume; unbox | [[Content/WWDC22-Embrace-Swift-Generics]] · [[Content/WWDC22-Design-Protocol-Interfaces]] |

---

## Objective-C starting point

In Objective-C, everything was an object pointer (`id`). Protocols were contracts — a list of methods an object agreed to implement. A variable that could hold *any* object as long as it implemented `Drawable`:

```objc
id<Drawable> shape = ...;
```

- `id` — “I have no idea what class this is.”  
- `<Drawable>` — “but it can draw itself.”

That pattern — “I don’t know the specific type; I only know it satisfies this interface” — is what type theorists call an **existential type**: *there exists* some concrete type behind this, hidden from the client. See [[TypeTheory/Existential-Types]] · [[Content/Mitchell-Plotkin-Abstract-Types-Existential-1988]].

---

## Swift 1.0 (2014): cleaning up the syntax

Swift kept the concept but dropped the `id<…>` noise. Instead of `id<Drawable>`, you wrote the protocol name as a type:

```swift
var shape: Drawable = Circle()
```

It *looked* like `Drawable` was a concrete type — it wasn’t. The compiler still **boxed** the value, hiding `Circle` behind the protocol interface. The existential nature was invisible (the problem SE-0335 later fixed with `any`).

### Associated types — new relative to ObjC

Objective-C protocols never had *associated types*. An ObjC Collection-like protocol could only return `id`:

```objc
@protocol Collection
- (id)objectAtIndex:(NSUInteger)index;
- (NSUInteger)count;
@end
```

No way to state that index 0 and the enumerator yield the **same** element kind — only documentation and discipline.

Swift’s `associatedtype` declares a placeholder all requirements must agree on:

```swift
protocol Collection {
    associatedtype Element
    subscript(index: Int) -> Element { get }
    // historically: associatedtype Iterator: IteratorProtocol where Iterator.Element == Element
}
```

A conforming type picks one concrete `Element` and stays consistent. Protocols with such placeholders (or non-covariant `Self` on requirements) are **PATs** — protocols with associated types.

| Protocol | Why PAT or not |
|---|---|
| `Drawable` / `draw()` | Pure capability; no type relationships → no AT needed |
| `Collection` | Family of relationships (subscript, iterator, … share `Element`) → needs AT for type-safe `map`/`filter` |

---

## The PAT wall (2014–~2022)

As soon as a protocol used `associatedtype` or referred to `Self` in the wrong way, Swift refused it as a plain type:

```text
Protocol 'Collection' can only be used as a generic constraint
because it has Self or associated type requirements
```

You could write `var shapes: [Drawable]` but not `var items: [Collection]`. Building the existential box for a PAT needs answers the box doesn’t store by default (what is `Element`?). That ban lasted years of library design.

**Partial progress without unlocking the wall:**

- **[[Content/SE-0157-Recursive-Protocol-Constraints]] (Swift 4.1)** — `SubSequence: Sequence` and friends; makes the stdlib hierarchy *expressible*, still no `Collection` as a type.  
- **[[Content/Swift-Generics-Manifesto]] (~2016)** — names the goal: *generalized existentials* + *opening*.  
- **[[Content/Groff-Improving-UI-of-Generics-2019]]** — type-level vs value-level matrix; roadmap for `some`/`any` and constraints.

---

## Swift 5.1 (2019): `some` — the other side of the coin

[[Content/SE-0244-Opaque-Result-Types]] introduces `some Protocol` in **return** position. This is the **opposite** of an existential:

| | Existential (today: `any Drawable`) | Opaque (`some Drawable`) |
|---|---|---|
| Who fixes the type | Runtime / may vary | Implementation; **one** underlying type |
| Caller knows concrete type? | No | No |
| Compiler knows identity? | No (erased) | Yes |
| Cost model | Box / dynamic when needed | Static identity; no identity erasure |

```swift
var body: some View { … }   // SwiftUI: compiler knows the concrete View graph type
```

Classic generics: **caller** chooses type arguments. Opaque results: **implementation** chooses (“reverse generics”). Full note: [[Content/SE-0244-Opaque-Result-Types]]. Later: `some` in parameter position (Swift 5.7).

**Does not solve the PAT wall** for heterogeneous storage — and does not replace a recursive GADT encoding ([[GADT]]).

---

## Swift 5.6–5.7 (2022): making the box visible and usable

### Explicit `any` (5.6) — [[Content/SE-0335-Existential-Any]]

```swift
var shape: any Drawable   // clearly a runtime box
var shape: some Drawable  // clearly opaque — fixed underlying type
```

Before this, bare `Drawable` as a type was an **implicit** existential — cost without spelling. `any` makes erasure intentional (dual of `some`). For PAT protocols, `any` becomes **required** when they become usable as types.

### Unlock PAT existentials (5.7) — [[Content/SE-0309-Unlock-Existentials]]

Removes the type-level ban: every protocol may form an existential. Limits move to **per-member access** (non-covariant `Self` / abstract ATs still blocked on the box).

### Primary associated types (5.7) — [[Content/SE-0346-Primary-Associated-Types]]

```swift
protocol Sequence<Element> { associatedtype Element /* … */ }
func f() -> some Sequence<String> { … }
```

Angle-bracket constraints on protocols (caller-facing ATs). Does **not** alone give `any Sequence<String>` — that is SE-0353.

### Constrained existentials (5.7) — [[Content/SE-0353-Constrained-Existentials]]

```swift
any Collection<Int>
any InductiveKeyPathElement<Next, Value>
```

Closes the PAT wall for the common case: “a Collection **of Int**,” not “a Collection of unknown Element.” This is the spelling IKP uses on recursive path tails.

### Implicit open (5.7) — [[Content/SE-0352-Implicit-Open-Existentials]]

Pass `any P` into a generic / `some P` parameter: compiler **unboxes** for the call so associated types return. Manifesto “opening”; WWDC “unbox.” Consuming-position ATs on the existential still need this path ([[Content/WWDC22-Design-Protocol-Interfaces]]).

### Pedagogy — WWDC22

| Session | Focus |
|---|---|
| [[Content/WWDC22-Embrace-Swift-Generics]] | Prefer `some`; box; `any` for heterogeneous storage |
| [[Content/WWDC22-Design-Protocol-Interfaces]] | Produce vs consume erasure; constrained `some`/`any`; same-type protocols |

Language guide: [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]].

---

## Short spelling table

| Era | What you wrote | What it meant |
|---|---|---|
| Objective-C | `id<Drawable> shape` | Any object that can draw |
| Swift 1–5.5 | `var shape: Drawable` | Same, looks like a type (implicit box) |
| Swift 5.1+ | `-> some Drawable` / `var x: some Drawable` | Specific underlying type, compiler-known |
| Swift 5.6+ | `var shape: any Drawable` | Any conforming type, runtime box, visible cost |
| Swift 5.7+ | `any Collection<Int>` | PAT existential with known primary ATs |

---

## Map to InductiveKeyPath

| Evolution fact | IKP |
|---|---|
| PAT wall | Without SE-0309, recursive path tails could not be `any InductiveKeyPathElement` |
| Constrained `any` (SE-0353) | `any InductiveKeyPathElement<Next, Value>` keeps endpoints; erases child’s own intermediates |
| `some` (SE-0244+) | Useful at API boundaries; **cannot** store *varying* branch shapes as one opaque payload |
| Open (SE-0352) | Path algorithms on boxed tails |
| Still no GADT | Existential stack is the **language** answer; Plan 6 concrete generics is the **library** answer — [[GADT]] |

The whole modern stack makes the existential **workaround** for missing GADTs usable — it does not remove the need for that workaround when intermediate types must be existentially quantified inside a constructor ([[GADT]], `GeneralizedAlgebraicDataTypes.md`).

---

## Source chain (read in order)

1. [[TypeTheory/Existential-Types]] — classical ∃  
2. This page — Swift history  
3. [[Content/Swift-Generics-Manifesto]] — pre-SE wishlist  
4. [[Content/SE-0244-Opaque-Result-Types]] — `some`  
5. [[Content/Groff-Improving-UI-of-Generics-2019]] — UI dual  
6. [[Content/SE-0335-Existential-Any]] → [[Content/SE-0309-Unlock-Existentials]] → [[Content/SE-0346-Primary-Associated-Types]] → [[Content/SE-0353-Constrained-Existentials]] → [[Content/SE-0352-Implicit-Open-Existentials]]  
7. [[TypeTheory/Opaque-Types]] — mechanism deep dive  
8. [[GADT]] — why optics still need more than existentials  

## Related pages

[[TypeTheory/Opaque-Types]] · [[TypeTheory/Existential-Types]] · [[Content/Swift-Generics-Manifesto]] · [[Content/SE-0244-Opaque-Result-Types]] · [[Content/Groff-Improving-UI-of-Generics-2019]] · [[Content/SE-0157-Recursive-Protocol-Constraints]] · [[Content/SE-0335-Existential-Any]] · [[Content/SE-0309-Unlock-Existentials]] · [[Content/SE-0346-Primary-Associated-Types]] · [[Content/SE-0353-Constrained-Existentials]] · [[Content/SE-0352-Implicit-Open-Existentials]] · [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] · [[Content/WWDC22-Embrace-Swift-Generics]] · [[Content/WWDC22-Design-Protocol-Interfaces]] · [[People/Doug-Gregor]] · [[People/Joe-Groff]] · [[People/Holly-Borla]] · [[People/Slava-Pestov]] · [[GADT]] · [[InductiveKeyPath]] · [[KeyPathElement]]
