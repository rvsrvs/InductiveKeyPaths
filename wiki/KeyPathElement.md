---
type: knowledge
domain: tech
created: 2026-07-12
updated: 2026-07-18
confidence: high
source: memory-migration
---

# KeyPathElement

Base protocol `InductiveKeyPathElement<Root, Value>` for all path types. Covers only the two endpoints; the full inductive structure lives in the concrete enum.

```swift
public protocol InductiveKeyPathElement<Root, Value>: Sendable, Hashable, Equatable {
    associatedtype Root
    associatedtype Value
    var keyPath: KeyPath<Root, Value> { get }
}
```

**SE-0346:** The `<Root, Value>` on the protocol name declares **primary associated types** ([[Content/SE-0346-Primary-Associated-Types]]) — the endpoints “usually provided by the caller,” analogous to `KeyPath<Root, Value>` / `Array<Element>`. Use in generics/`some` is SE-0346; use on `any` is SE-0353.

**Design intent:** Intentionally carries no `Next` or `Tail`. Generic code that doesn't need intermediate types is written against `InductiveKeyPathElement`; code that inspects intermediate types constrains on `InductiveKeyPath<Root, Next, Value>` directly.

`KeyPath<Root, Value>` itself conforms to `InductiveKeyPathElement` via an extension in `LensTypes.swift` — making it a leaf endpoint of the type hierarchy.

**Parallel:** `InductiveCasePathElement<Root, Value>` is the equivalent for [[InductiveCasePath]].

**Used in:** `.branch` case of [[InductiveKeyPath]] as `any InductiveKeyPathElement<Next, Value>` — the existential that enables the inductive recursion at the cost of erasing the child's inner `Next` type. See [[GADT]].

**TSPL name:** `any InductiveKeyPathElement<…>` is a **boxed protocol type** ([[TypeTheory/Opaque-Types]]). TSPL’s three-way contrast for “list of shapes” maps directly:

| If the child were… | Meaning for path tails |
|---|---|
| Generic `Tail: InductiveKeyPathElement` on a **struct** | Concrete identity retained (Plan 6 `IKPBranch`) |
| `some InductiveKeyPathElement` | One fixed concrete child type, identity hidden — not enough for *varying* path shapes in one enum |
| `any InductiveKeyPathElement` | Bare existential — too weak; endpoints unbound |
| `any InductiveKeyPathElement<Next, Value>` | **Current** — [[Content/SE-0353-Constrained-Existentials]]; mixed concrete tails, **bound** Root/Value |

**SE stack on this protocol:** [[Content/SE-0346-Primary-Associated-Types]] (declare PATs) → [[Content/SE-0309-Unlock-Existentials]] (PAT as existential type) → [[Content/SE-0335-Existential-Any]] (`any`) → [[Content/SE-0353-Constrained-Existentials]] (`any …<Next, Value>`) → [[Content/SE-0352-Implicit-Open-Existentials]] (open into generics). Still a runtime box — Plan 6 replaces it with a concrete generic `Tail`.

**Protocol stack:**
```
InductiveKeyPathElement<Root, Value>   — base: keyPath endpoint
     ↑ conformed to by
InductiveKeyPath<Root, Next, Value>    — full inductive structure
     ↑ conformed to by  
DependentTypes-bearing structs         — type-level encoding
```
See [[DependentTypes]].
