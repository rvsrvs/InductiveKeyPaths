---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2022-06
url: https://wwdcnotes.com/documentation/wwdc22-110352-embrace-swift-generics/
---

# WWDC22: Embrace Swift generics (110352)

**Session:** [WWDC 2022 · 110352](https://developer.apple.com/videos/play/wwdc2022/110352/)  
**Speaker:** [[People/Holly-Borla]] (Swift Compiler team)  
**Community notes:** [wwdcnotes.com](https://wwdcnotes.com/documentation/wwdc22-110352-embrace-swift-generics/) (Jeehut / zntfdr)  
**Companion session:** [[Content/WWDC22-Design-Protocol-Interfaces]] (Slava Pestov, 110353) — PAT erasure, constrained `some`/`any`, same-type protocol design  
**Era:** ships the Swift **5.7** pedagogy for `some` / `any` (with 5.6 `any` spelling)

Pedagogical walkthrough of generalizing concrete code → protocols → generic/`some`/`any`. Knowledge landing: [[TypeTheory/Opaque-Types]]. Vision parent: [[Content/Groff-Improving-UI-of-Generics-2019]]. Spec stack: SE-0335 / 0309 / 0346 / 0352 / 0353.

## Workflow (session structure)

1. **Start concrete** — model with real types first (farm: `Cow`, `Hay`, `Alfalfa`, `Farm.feed`).  
2. **Notice repetition** — overloads of `feed` for `Horse` / `Chicken` with near-identical bodies → signal to generalize.  
3. **Identify common capabilities** — each animal has a food type + `eat` operation.  
4. **Protocol interface** — `Animal` with `associatedtype Feed` + `func eat(_:)`.  
5. **Write abstract code** — prefer `some`; use `any` only for heterogeneous storage; open back into generics when you need associated types.

Slogan: abstraction separates *ideas* from *details*. Prefer `some` like you prefer `let` until you need mutation / flexible storage.

## Polymorphism forms (session vocabulary)

| Form | Swift mechanism | Notes from talk |
|---|---|---|
| **Ad-hoc** | Overloading | Same call, different meanings by argument type; scales poorly (repetitive impls) |
| **Subtype** | Class hierarchy / `override` | Runtime dispatch; forces reference semantics; hard to express *per-subtype* associated data (food type) safely |
| **Parametric** | Generics / opaque types | Type parameters as arguments; one body, many concrete types |

**Why not class hierarchy for animals?** Talk’s red flags: unwanted shared state (reference semantics); override mistakes only at runtime; elevating `Food` to a class type parameter pollutes every `Animal` mention even when callers don’t care about food; `eat(Any)` pushes checks to runtime. **Protocols** separate capability interface from data type.

## Protocols and associated types

- Protocol = category of types + **requirements** (capabilities).  
- `associatedtype` = placeholder **dependent on the conforming type** (unlike a free class type parameter forced on every mention of the base).  
- Compiler checks conformance; can infer associated types from method signatures (or write `typealias` explicitly).  
- Works with structs / enums / actors — not class-only.

Farm example shape:

```text
protocol Animal {
  associatedtype Feed
  func eat(_: Feed)
}
// Cow.Feed = Hay, Horse.Feed = …, etc.
```

Static relationships between `Animal`, `Feed`, and crop/`harvest` types keep “wrong food” errors **compile-time** when the underlying type is fixed.

## Opaque types (`some`) vs underlying type

| Term | Meaning (Holly’s definitions) |
|---|---|
| **Opaque type** | Abstract placeholder for a **specific** concrete type |
| **Underlying type** | The concrete type substituted for that opaque |

Rules:

- Underlying type is **fixed for the scope** of the value (same each access).  
- **`some P` and named `<T: P>` both declare opaque types.**  
- Opaque types appear on **both sides** of the function arrow; **who chooses** the underlying type depends on position:

| Position | Who supplies the value | Who sees the abstract type |
|---|---|---|
| Parameter `some P` | Caller (argument) | Implementation |
| Result `some P` | Implementation (return) | Caller |
| Local `some P` | RHS initializer | Rest of scope |

- Named type parameters **must** be used when the opaque type is referenced **more than once** in a signature (e.g. `func habitat(for a: A) -> A.Habitat`) or on **generic types** (opaque types on type decls must be named).  
- Swift 5.7: `some` in **parameter** position (sugar for single-use type params).

```swift
// Pre-5.7 style
func feed<A: Animal>(_ animal: A)
func feed<A>(_ animal: A) where A: Animal

// Swift 5.7+ sugar (identical meaning)
func feed(_ animal: some Animal)
```

`some View` (SwiftUI) is the same idea in **result** position: fixed underlying view type, hidden from callers.

## Existentials (`any`) — box and type erasure

When you need a **heterogeneous** `[Animal]` (`feedAll`):

- `[some Animal]` is wrong: element underlying type is **fixed** → all elements same concrete type.  
- Use `[any Animal]`: one **static** type that can hold **any** conforming dynamic type.

Talk model:

- `any Animal` has a special **box** representation (inline if small; pointer if large).  
- Strategy = **type erasure**: concrete type erased at compile time, known only at runtime.  
- Formally: **existential type**.  
- Enables subtype-polymorphism-like use for **value types**.  
- PAT existentials with `any` spelling / unlock: **Swift 5.7** story (see [[Content/SE-0309-Unlock-Existentials]], [[Content/SE-0335-Existential-Any]]).

Cost of erasure: **type relationships involving associated types are lost**. Calling `eat` on `any Animal` fails — you no longer know `Feed`.

### Recovering generics: unbox into `some` (Swift 5.7)

```text
any Animal  →  (unbox / open)  →  some Animal  /  generic A: Animal
```

Compiler converts `any` → `some` parameter by **unboxing** the underlying value for the scope of the call. That is the session’s user-facing story for [[Content/SE-0352-Implicit-Open-Existentials]]. Inside `feed(_ animal: some Animal)`, associated types and static crop/feed relationships return.

## `some` vs `any` (session summary)

| | `some` | `any` |
|---|---|---|
| Underlying type | Fixed for scope | May vary at runtime |
| Type relationships | Preserved | Erased |
| Use | Default for APIs / algorithms | Heterogeneous storage, optional absence, hide concrete as impl detail |
| Cost | Static | Box / indirection / lost assoc types until opened |

**Guideline:** write `some` by default; switch to `any` only when you need arbitrary concrete values in one place — analogous to `let` until you need `var`.

## Map to InductiveKeyPath

| Session idea | IKP |
|---|---|
| Prefer `some` / generics | Prefer monomorphic path types / generic `Tail` when possible (Plan 6) |
| `any` for heterogeneous recursion | Today’s `child: any InductiveKeyPathElement<Next, Value>` |
| Box + type erasure | Heap + dynamic dispatch on recursive branch; intermediate types gone |
| Unbox into generic/`some` | Open existential at call sites (SE-0352) for algorithms that need a fixed `Next`/`Value` |
| Associated-type relationships | Path `Root` / `Next` / `Value` — need fixed type params, not bare existential ops |
| Start concrete, generalize | `@Inductive` generates concrete path types from real models |

Landing pages: [[TypeTheory/Opaque-Types]], [[GADT]], [[KeyPathElement]], [[InductiveKeyPath]].

## Related pages

[[People/Holly-Borla]] · [[Content/WWDC22-Design-Protocol-Interfaces]] · [[People/Slava-Pestov]] · [[TypeTheory/Opaque-Types]] · [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] · [[Content/Groff-Improving-UI-of-Generics-2019]] · [[Content/SE-0335-Existential-Any]] · [[Content/SE-0309-Unlock-Existentials]] · [[Content/SE-0346-Primary-Associated-Types]] · [[Content/SE-0352-Implicit-Open-Existentials]] · [[Content/SE-0353-Constrained-Existentials]] · [[TypeTheory/Existential-Types]] · [[GADT]] · [[InductiveKeyPath]]
