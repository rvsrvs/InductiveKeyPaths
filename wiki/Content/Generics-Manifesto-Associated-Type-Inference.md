---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
url: https://github.com/apple/swift/blob/main/docs/GenericsManifesto.md
---

# Generics Manifesto — Associated Type Inference (potential removal)

**Parent:** [[Content/Swift-Generics-Manifesto]]  
**Category in manifesto:** Potential removals  

## What it is

Infer associated-type bindings from other requirements so conformers need not write `typealias` everywhere:

```swift
protocol IteratorProtocol {
  associatedtype Element
  mutating func next() -> Element?
}

struct IntIterator: IteratorProtocol {
  mutating func next() -> Int? { … }  // infers Element == Int
}
```

## Why keep it

- Used pervasively in the standard library.  
- Keeps associated types less visible for simple conformances.

## Why consider removing it

- **Only** place Swift has a **global type-inference** problem.  
- Historical source of compiler bugs; full correctness needs a different type-checker architecture.  
- Elsewhere Swift deliberately avoids global inference.

## Outcome

[SE-0108](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0108-remove-assoctype-inference.md) (remove associated-type inference) was **rejected**. The feature remains; the tension in the manifesto is still a fair description of compiler complexity.

## Related pages

[[Content/Swift-Generics-Manifesto]] · [[Content/Generics-Manifesto-Minor-Extensions]] · [[Content/SE-0157-Recursive-Protocol-Constraints]] · [[People/Doug-Gregor]]
