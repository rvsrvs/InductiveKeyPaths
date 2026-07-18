---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
url: https://docs.swift.org/swift-book/documentation/the-swift-programming-language/opaquetypes/
---

# TSPL: Opaque and Boxed Protocol Types

**Source:** [*The Swift Programming Language* — Opaque and Boxed Protocol Types](https://docs.swift.org/swift-book/documentation/the-swift-programming-language/opaquetypes/)  
**Repo source (markdown):** [swiftlang/swift-book …/OpaqueTypes.md](https://raw.githubusercontent.com/swiftlang/swift-book/main/TSPL.docc/LanguageGuide/OpaqueTypes.md)  
**Abstract:** *Hide implementation details about a value’s type.*

Canonical Apple language-guide chapter for **`some`** (opaque types) and **`any`** (boxed protocol / existential types). Primary knowledge landing: [[TypeTheory/Opaque-Types]].

## Why this page exists in the wiki

InductiveKeyPath’s recursive `.branch` case uses `any InductiveKeyPathElement<Next, Value>` — a **boxed protocol type**. Understanding when that choice is required (vs `some` / generics) is core to [[GADT]] cost analysis and Plan 6’s existential elimination.

## Chapter map

| Section | Claim | Wiki |
|---|---|---|
| Intro | Two ways to hide types: opaque (`some`) vs boxed protocol (`any`) | [[TypeTheory/Opaque-Types]] |
| Problem opaque types solve | Generic wrappers leak implementation types (`JoinedShape<Triangle, FlippedShape<Triangle>>`) | same |
| Returning an opaque type | `some` is the reverse of generics; single underlying type; can depend on type params | same |
| Boxed protocol types | `any` = existential (“there exists a type *T* …”); box/indirection cost; mixed arrays | [[GADT]], [[KeyPathElement]] |
| Differences | Identity preserved vs erased; nesting/`==`/associated types | [[TypeTheory/Opaque-Types]] |
| Opaque parameter types | `some` in *parameter* position = lightweight generics, not opaque returns | same |

## Worked motif (ASCII `Shape`)

Protocol `Shape` with `draw() -> String`; wrappers `FlippedShape<T>`, `JoinedShape<T,U>`. Public API should expose “a shape,” not the construction stack. Chapter shows:

```swift
func makeTrapezoid() -> some Shape { /* JoinedShape of Triangle/Square… */ }
func flip<T: Shape>(_ shape: T) -> some Shape { FlippedShape(shape: shape) }
```

vs boxed:

```swift
func protoFlip<T: Shape>(_ shape: T) -> any Shape { /* can return different types */ }
struct VerticalShapes: Shape { var shapes: [any Shape] }
```

## Three ways to write “a list of shapes”

| Spelling | Meaning |
|---|---|
| `VerticalShapes<S: Shape>` + `[S]` | One concrete shape type; identity **visible** |
| `[some Shape]` | One concrete shape type; identity **hidden** (opaque) |
| `[any Shape]` | **Many** shape types mixed; identities hidden (boxed) |

Only `any` supports mixed elements in one array.

## Hard rules extracted

1. **Opaque return = one underlying type** — all `return` paths must match (may still be parametric in `T`, e.g. always `[T]`).
2. **`some` return is reverse generic** — implementation picks the type; caller is written generically over the protocol interface.
3. **Boxed protocol = looser contract** — may return different concrete types; loses `Self`/`==`/associated-type inference and often **does not nest** (`protoFlip(protoFlip(x))` fails because `any Shape` does not conform to `Shape`).
4. **`some` on parameters ≠ opaque** — sugar for an unnamed generic type parameter (`func f(_ x: some P)` ≅ `func f<T: P>(_ x: T)`); multiple `some` params are **independent** types; no `where` / same-type constraints in the lightweight form.
5. **Protocols with associated types** — cannot return bare `Container`; can return `some Container` and associated types still **infer** for the caller.

## Relationship to InductiveKeyPath

| TSPL concept | Project use |
|---|---|
| `any InductiveKeyPathElement` | Current `.branch` child — boxed existential ([[GADT]], [[KeyPathElement]]) |
| Box / performance cost | Heap + witness table; Embedded Swift forbids |
| Identity erasure | Child’s inner `Next` lost; only endpoints `Next`/`Value` kept |
| `some` opaque return | Not the recursive encoding; useful for public API surfaces later |
| Plan 6 `IKPBranch<…, Tail: …>` | Replace box with **concrete generic** type parameter (closer to visible generics than to `any`) |

## Evolution companion

| Document | Role |
|---|---|
| [[TypeTheory/Swift-Existential-Evolution]] | **Timeline:** ObjC id<P> → PAT wall → some/any → 5.7 stack |
| [[Content/Swift-Generics-Manifesto]] (2016) | **Roadmap:** generalized existentials + opening (pre-SE) |
| [[Content/SE-0244-Opaque-Result-Types]] (Swift 5.1) | **some returns:** reverse generics / opaque results |
| [[Content/Groff-Improving-UI-of-Generics-2019]] (2019) | **Vision:** type- vs value-level; `some`/`any`; direct constraints roadmap |
| [[Content/SE-0335-Existential-Any]] (Swift 5.6) | **Syntax:** explicit `any`; required for PAT existentials; dual of `some` |
| [[Content/SE-0346-Primary-Associated-Types]] (Swift 5.7) | **PAT list:** `protocol P<A>`; `some P<A>` / `T: P<A>` same-type sugar |
| [[Content/SE-0309-Unlock-Existentials]] (Swift 5.7) | **Semantics:** PAT protocols may be existential types; per-member access limits |
| [[Content/SE-0353-Constrained-Existentials]] (Swift 5.7) | **Constraints on any:** `any P<Args…>` (IKP’s `<Next, Value>`) |
| [[Content/SE-0352-Implicit-Open-Existentials]] (Swift 5.7) | **Interop:** open `any P` into generic `T: P` at call sites; re-erase results |
| [[Content/WWDC22-Embrace-Swift-Generics]] (WWDC22) | **Talk:** farm/`Animal` workflow; box; prefer `some`; unbox into generics |
| [[Content/WWDC22-Design-Protocol-Interfaces]] (WWDC22) | **Talk:** PAT produce/consume; constrained some/any; same-type protocols |

TSPL’s `any` / boxed-protocol chapter is the reference-manual view of this stack; WWDC22 is the live demo.

## Related pages

[[TypeTheory/Opaque-Types]] · [[TypeTheory/Swift-Existential-Evolution]] · [[Content/Swift-Generics-Manifesto]] · [[Content/SE-0244-Opaque-Result-Types]] · [[Content/Groff-Improving-UI-of-Generics-2019]] · [[Content/WWDC22-Embrace-Swift-Generics]] · [[Content/WWDC22-Design-Protocol-Interfaces]] · [[Content/SE-0309-Unlock-Existentials]] · [[Content/SE-0335-Existential-Any]] · [[Content/SE-0346-Primary-Associated-Types]] · [[Content/SE-0352-Implicit-Open-Existentials]] · [[Content/SE-0353-Constrained-Existentials]] · [[GADT]] · [[KeyPathElement]] · [[InductiveKeyPath]] · [[Optics/Composition]] · [[TypeTheory/Monad]]
