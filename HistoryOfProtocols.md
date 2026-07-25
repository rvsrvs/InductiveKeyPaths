# How Swift's Existential Types Grew Out of Objective-C Protocols

## The Objective-C starting point

In Objective-C, everything was an object pointer (`id`). Protocols were just informal
contracts — a list of methods an object agreed to implement. If you wanted a variable
that could hold *any* object as long as it implemented `Drawable`, you wrote:

```objc
id<Drawable> shape = ...;
```

The `id` part means "I have no idea what class this is." The `<Drawable>` part means
"but it must be able to draw itself." This pattern — "I don't know the specific type,
I only know it satisfies this interface" — is what type theorists call an *existential
type*. The term just means: "there *exists* some concrete type behind this, but it's
hidden from me."

---

## Swift 1.0 (2014): cleaning up the syntax

Swift kept the same concept but made it look cleaner. Instead of `id<Drawable>`, you
just wrote `Drawable` as a type:

```swift
var shape: Drawable = Circle()
```

It looked like `Drawable` was a real concrete type — but it wasn't. The compiler was
still boxing the value, hiding the specific `Circle` type behind the `Drawable`
interface. The existential nature was invisible.

Swift also added something Objective-C protocols never had: *associated types*. This was
a genuinely new capability, not just a syntax clean-up.

An Objective-C protocol could list method signatures, but it had no way to express
*relationships* between the types in those signatures. A `Collection`-like protocol in
ObjC would look roughly like:

```objc
@protocol Collection
- (id)objectAtIndex:(NSUInteger)index;
- (NSUInteger)count;
@end
```

Every element comes back as `id` — any object, untyped. The compiler cannot tell you
whether the thing at index 0 is the same kind of thing as the thing at index 1, let
alone connect them to whatever an `NSEnumerator` would produce. The type relationship
exists only in documentation and programmer discipline.

Swift's `associatedtype` lets a protocol declare a placeholder type that *all* of the
protocol's requirements must agree on:

```swift
protocol Collection {
    associatedtype Element
    subscript(index: Int) -> Element { get }
    func makeIterator() -> some IteratorProtocol<Element>
}
```

Now the compiler knows: the subscript, the iterator, and every other requirement all
speak about the *same* `Element`. A conforming type picks one concrete type for
`Element` and must be consistent throughout. This is why these protocols are called
*PATs* — Protocols with Associated Types.

**Why `Drawable` doesn't need one.** The `draw()` method takes nothing
type-dependent and returns nothing. The protocol is a pure capability — "this thing
can draw itself" — with no type relationships to express. Any type that can draw can
conform without the compiler needing to track what other types it relates to.

**Why `Collection` does.** `Collection` is not just a capability; it is a *family of
type relationships*. The element you get from `subscript` must be the same kind as
what the iterator yields. Without an associated type, there is no way to state that
constraint, and no way to write generic algorithms (like `map` or `filter`) that are
both type-safe and reusable across all collections.

---

## The PAT wall (2014–2022)

The moment a protocol used `associatedtype` or referred to `Self`, Swift refused to let
you use it as a plain type:

```text
Protocol 'Collection' can only be used as a generic constraint
because it has Self or associated type requirements
```

This was a major ergonomics problem for years. You could write `var shapes: [Drawable]`
but not `var items: [Collection]`. The reason: when the element type is part of the
protocol's contract, the compiler can't build that hidden box without knowing what the
element type actually is. Doug Gregor named this as an implementation limit — not a
design decision — in the 2016 Generics Manifesto, calling the goal "generalized
existentials."

---

## Swift 5.1 (2019): the `some` keyword — the other side of the coin

SE-0244 introduced `some Protocol` for function return types. This is actually the
*opposite* of an existential:

- **Existential** (`any Drawable`): "I, the caller, don't know the specific type — the
  function can return anything that's `Drawable`."
- **Opaque** (`some Drawable`): "I, the *compiler*, know the exact type — it's always
  `Circle` or always `Square` — but the caller doesn't need to know."

`some` enabled SwiftUI's `var body: some View` — the compiler knows exactly what `View`
type your `body` returns; callers just see `View`.

---

## Swift 5.6–5.7 (2022): making the box visible and usable

SE-0335 introduced the `any` keyword to mark existentials explicitly:

```swift
var shape: any Drawable   // clearly an existential — a runtime box
var shape: some Drawable  // clearly opaque — compiler knows the type
```

Before this, writing `Drawable` as a type was an *implicit* existential — you were
paying for a hidden runtime box without knowing it. The `any` keyword makes the cost
visible and intentional.

Swift 5.7 also closed the PAT wall entirely. SE-0309 removed the blanket ban on using
PAT protocols as types; SE-0346 and SE-0353 added the constrained spelling — so
`any Collection<Int>` became legal, specifying both the protocol and its element type
in one shot.

### Produce vs consume: why `any` is still sometimes frustrating

Unlocking PAT existentials doesn't mean you can call every method on them freely. There
is a directional rule that explains most of the remaining friction.

When you have `any Animal` and call a method whose associated type appears in *return
position* — say `produce() -> CommodityType` — the compiler safely erases the result to
`any Food` (the upper bound of `CommodityType`). That always works.

When the associated type appears in *parameter position* — say `eat(_ feed: FeedType)`
— the compiler can't help. It would need to conjure a specific `Hay` or `Scratch` from
an unknown `FeedType`. In that case you have to unbox the existential first: pass it
into a generic function that takes `some Animal`, so the compiler works with the
concrete type directly. SE-0352 makes this unboxing implicit in many common cases.

Short version: `any T` works fine for *getting* associated-type values out; it needs
extra help for *putting* associated-type values in.

---

## The short version

| Era | What you wrote | What it meant |
|---|---|---|
| Objective-C | `id<Drawable> shape` | Any object that can draw |
| Swift 1–5.5 | `var shape: Drawable` | Same, but looks like a type |
| Swift 5.1+ | `var shape: some Drawable` | Specific type, compiler-known |
| Swift 5.6+ | `var shape: any Drawable` | Any type, runtime-boxed, visible cost |
| Swift 5.7+ | `var items: any Collection<Int>` | PAT existential with element type fixed |

---

## Supporting links

- **SE-0244** — Opaque Result Types (the `some` keyword):
  https://github.com/apple/swift-evolution/blob/main/proposals/0244-opaque-result-types.md

- **SE-0335** — Introduce existential `any`:
  https://github.com/apple/swift-evolution/blob/main/proposals/0335-existential-any.md

- **SE-0309** — Unlock existentials for all protocols:
  https://github.com/apple/swift-evolution/blob/main/proposals/0309-unlock-existential-types-for-all-protocols.md

- **SE-0352** — Implicitly Opened Existentials:
  https://github.com/apple/swift-evolution/blob/main/proposals/0352-implicit-open-existentials.md

- **SE-0353** — Constrained Existential Types:
  https://github.com/apple/swift-evolution/blob/main/proposals/0353-constrained-existential-types.md

- **Swift book — Protocols**:
  https://docs.swift.org/swift-book/documentation/the-swift-programming-language/protocols
