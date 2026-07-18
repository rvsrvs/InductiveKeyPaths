---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2019
url: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0244-opaque-result-types.md
---

# SE-0244: Opaque Result Types

**Proposal:** [SE-0244](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0244-opaque-result-types.md)  
**Authors:** [[People/Doug-Gregor]], [[People/Joe-Groff]]  
**Review manager:** Ben Cohen  
**Status:** **Implemented (Swift 5.1)**  
**Impl:** [apple/swift#22072](https://github.com/apple/swift/pull/22072)  
**Design parent:** [[Content/Groff-Improving-UI-of-Generics-2019]] (*Improving the UI of generics*) — first shipped piece of that vision

Introduces **`some P` in result position**: type-level abstraction for returns (“reverse generics”). The dual of value-level existentials. Knowledge landing: [[TypeTheory/Opaque-Types]]. Evolution siblings: [[Content/Swift-Generics-Manifesto]] (earlier existential roadmap), then SE-0335 `any` and the 5.7 stack.

## Motivation

Composable generic adapters (`Union<A,B>`, `Transformed<S>`, …) produce **verbose, brittle** concrete return types that reveal implementation and invite client coupling:

```swift
var shape: Union<Rectangle, Transformed<Rectangle>> { … }  // ugly + leaks design
```

Pre-SE-0244 options to hide the type:

| Option | Cost |
|---|---|
| Existential `Shape` / protocol type | Dynamism, box, lost identity / associated-type relationships |
| Hand-written type eraser | Boilerplate; still erases identity |

Libraries wanted: **hide the concrete type from clients** while **keeping type identity** for specialization and same-type reasoning (e.g. `Collection` APIs, `==` when identity is fixed).

## Solution: `some Protocol`

```swift
struct EightPointedStar: GameObject {
  var shape: some Shape {
    Union(Rectangle(), Transformed(Rectangle(), by: .fortyFiveDegrees))
  }
}
```

- Underlying concrete type chosen by the **implementation**, fixed for that declaration (and generic args).  
- Clients see only constraints (`Shape`, compositions with `&`, `Any`/`AnyObject`, class bounds).  
- Not an existential: identity is preserved — reverse of caller-chosen generics.

### Reverse-generics mental model

```text
// Classic generics: caller chooses T
func generic<T: Shape>() -> T

// Opaque result: implementation chooses; caller sees abstracted type
func reverseGeneric() -> some Shape  // sugar for “reverse” generic signature
```

Strawman “full” reverse-generic form (`-> <T: Shape> T`) deferred; `some` is the concise common case. Initial ship: **`some` in return position only** (parameters / structural positions later — Swift 5.7 `some` args).

## Semantics (essentials)

| Rule | Detail |
|---|---|
| **Identity** | Same function + same generic args → same opaque type; values comparable / same-type APIs work |
| **Depends on inputs** | Different generic args → different opaque types (`makeOpaque(Int.self)` ≠ `makeOpaque(Double.self)`) |
| **Associated types** | Identity of ATs preserved → full `Collection` surface usable on `some Collection` |
| **Positions (as shipped)** | Function/property/subscript **result** (or variable type); not nested in optionals etc. at first |
| **Protocols** | Cannot write `func f() -> some P` as a *requirement* — use associated types |
| **Classes** | Opaque results only on **`final`** methods (override would pin same underlying type) |
| **Optimizer** | Clients treat as resilient unknown layout; inlining can recover concrete type |

## Future directions named in the proposal

Points at Groff 2019 for the rest of the program:

1. Fully general reverse generics  
2. `some` as shorthand for **arguments** and structural returns  
3. Compact constraint syntax (later PATs / constrained existentials)  
4. Explicit **`any` as dual of `some`** → [[Content/SE-0335-Existential-Any]]

## Alternatives rejected (summary)

- **`-> auto` return-type inference** — solves verbosity, not *interface precision*; couples separate compilation / global inference pain. Nested collection types *are* the interface; adapter stacks are not.  
- Existentials alone — wrong cost model for “hide wrapper, keep static identity.”

## Map to InductiveKeyPath

| SE-0244 | IKP |
|---|---|
| Hide long adapter types behind `some P` | Public APIs can return `some InductiveKeyPathElement<…>` / opaque path views without exposing concrete enums |
| Identity preserved | Callers can still use same-type / Collection-like operations on the opaque path type |
| **Not** a recursive storage solution | Stored `.branch` child with *varying* concrete shapes still needs `any` or Plan 6 generics — see [[GADT]] |
| Dual of existentials | Clarifies why “just use a protocol type for the child” was the wrong default |

## Related pages

[[TypeTheory/Swift-Existential-Evolution]] · [[People/Doug-Gregor]] · [[People/Joe-Groff]] · [[Content/Groff-Improving-UI-of-Generics-2019]] · [[Content/Swift-Generics-Manifesto]] · [[TypeTheory/Opaque-Types]] · [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] · [[Content/SE-0335-Existential-Any]] · [[Content/SE-0346-Primary-Associated-Types]] · [[Content/WWDC22-Embrace-Swift-Generics]] · [[GADT]] · [[InductiveKeyPath]]
