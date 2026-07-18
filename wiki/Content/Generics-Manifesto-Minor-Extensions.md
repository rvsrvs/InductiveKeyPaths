---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
url: https://github.com/apple/swift/blob/main/docs/GenericsManifesto.md
---

# Generics Manifesto — Minor Extensions

**Parent:** [[Content/Swift-Generics-Manifesto]]  

Improve expressivity **without** fundamentally changing what generics can express.

## Arbitrary requirements in protocols (*)

**Landed:** [SE-0142](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0142-associated-types-constraints.md) (Swift 4)

Beyond inheritance + redeclaring ATs, protocols need general `where` constraints on associated types:

```swift
protocol Sequence {
  associatedtype SubSequence: Sequence
    where SubSequence.Element == Element
}
```

Builds on recursive constraints ([[Content/SE-0157-Recursive-Protocol-Constraints]]). Syntax of “`where` on the AT” was acknowledged as imperfect; the *capability* is what mattered.

## Typealiases in protocols and protocol extensions (*)

**Landed:** [SE-0092](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0092-typealiases-in-protocols.md) (Swift 3)

After `associatedtype` got its own keyword, plain `typealias` returns for convenience names:

```swift
protocol Sequence {
  associatedtype Iterator: IteratorProtocol
  typealias Element = Iterator.Element
}
```

## Default generic arguments

**Status:** partially available in modern Swift for some declarations; manifesto example:

```swift
class Promise<Value, Reason = Error> { … }
var p: Promise<Int>  // Reason defaults to Error
```

Interacts with **named generic parameters** ([[Content/Generics-Manifesto-Maybe]]).

## Generalized `class` constraints

**Related:** [SE-0156](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0156-subclass-existentials.md) (Swift 4)

Allow `class` / class-bound constraints on type parameters and associated types, not only protocol declarations. Vision: `AnyObject` as typealias for a class-bound existential (`protocol<class>` / modern composition). Ties to [[Content/Swift-Generics-Manifesto]] existentials section.

## Generalized supertype constraints

**Status:** design-level. Abstract over the **supertype** in constraints:

```swift
protocol P {
  associatedtype Base
  associatedtype Derived: Base  // any subtype of Base
}
```

Should cover class inheritance, existentials, optionality, function variance, etc., wherever generic constraints are allowed.

## Subclasses overriding defaulted protocol requirements (*)

When a superclass gets a requirement from a **protocol extension** default, subclasses historically could not properly `override` for dynamic dispatch through the existential/protocol type. Manifesto: require `override` and dynamic call — fixes the “gotcha” that `let p: P = D(); p.foo()` prints the extension default instead of `D.foo`.

## Related pages

[[Content/Swift-Generics-Manifesto]] · [[Content/SE-0157-Recursive-Protocol-Constraints]] · [[Content/Generics-Manifesto-Syntactic-Improvements]] · [[Content/Generics-Manifesto-Major-Extensions]] · [[People/Doug-Gregor]]
