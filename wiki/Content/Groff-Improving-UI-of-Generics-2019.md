---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2019-04-08
url: https://forums.swift.org/t/improving-the-ui-of-generics/22814
---

# Improving the UI of generics (Joe Groff, 2019)

**Author:** [[People/Joe-Groff]] (`@Joe_Groff`)  
**Venue:** [Swift Forums](https://forums.swift.org/t/improving-the-ui-of-generics/22814) (2019-04-08 / edited 2019-04-10)  
**Scope of ingest:** **Original post only** (not the full 99-post thread)  
**Context:** Consolidates thinking from SE-0244 opaque-result pitches; roadmap *after* [[People/Doug-Gregor]]’s [[Content/Swift-Generics-Manifesto]]. First shipped piece of this vision: [[Content/SE-0244-Opaque-Result-Types]] (Swift 5.1).

Strategic vision for making Swift generics/existentials approachable. Nearly every modern generics-UI SE in the wiki stack cites this thread. Knowledge: [[TypeTheory/Opaque-Types]].

## Section map (OP)

| § | Title | Core claim |
|---|---|---|
| 1 | Type-level and value-level abstraction | Generics preserve type identity; existentials erase it |
| 2 | Limitations of value-level abstraction | Multi-value relationships + Collection Index/Element break on bare existentials |
| 3 | Type-level abstraction missing for returns | Caller-bound generics ≠ “hide my concrete return type” |
| 4 | “Reverse generics” for returns | Implementation-bound type params; identity preserved for callers |
| 5 | Improving the notation for generics | Angle-bracket blindness; existential form looks simpler but is weaker |
| 6 | Expressing constraints directly on args/returns | `some` + associated-type constraints without distant `where` |
| 7 | Clarifying existential types | Explicit `any`; `extension any P` |
| 8 | Moving forward | Phased SE roadmap |

## Agenda (three themes)

1. **Existentials are not a panacea** — value-level abstraction cannot replace type-level relationships between multiple values.  
2. **Gap for return-type abstraction** — need “reverse generics” (implementation chooses type; caller keeps identity) → opaque `some`.  
3. **Notation** — reduce “angle bracket blindness”; separate protocol-as-constraint from protocol-as-type (`any`).

## Type-level vs value-level abstraction

| | Type-level (generics) | Value-level (existentials) |
|---|---|---|
| Who chooses types | Caller (classic generics) | Dynamic / erased at value |
| Identity | Preserved; related values share type variables | Erased; independent boxes |
| Multi-value relationships | Expressible (`A.Element == B.Element`) | Lost across separate existentials |
| Best for | Algorithms with related inputs/outputs | Heterogeneous collections of “some P” |

### Feature matrix (from the post)

| | Arguments | Returns |
|---|---|---|
| **Value-level** abstraction | Existentials | Existentials |
| **Type-level** abstraction | Generic arguments | **????** (hole → reverse generics / `some`) |

If an API wants to hide a concrete return type without value-level tradeoffs, Swift (in 2019) forced either full concrete exposure or an existential/`AnyCollection` eraser.

### Limitations of existentials (detail)

Bare `func bar(x: Collection, y: Collection) -> [Collection]` loses:

- same concrete type for `x` and `y`  
- element/index identity between values  

Knock-ons for `Collection`: `startIndex` from `x` cannot safely index `x` if the type system treats indices as erased `Comparable`-ish existentials; `index(of:)` fails for similar reasons.

**Three hoped-for generalized-existential upgrades** (still not full generics power):

1. **Constrain associated types** on existentials (`CollectionOf<T>` / later `any Collection<T>`).  
2. **Existential self-conformance** tricks (e.g. index with dynamic cast to `Self.Index` — like hand-written `AnyCollection`/`AnyIndex`).  
3. **Opening** one existential to a local type variable for a region of code.

Even with all three: computations from **one** opened value — not multi-value type-level relationships. Landed pieces: [[Content/SE-0309-Unlock-Existentials]], [[Content/SE-0353-Constrained-Existentials]], [[Content/SE-0352-Implicit-Open-Existentials]].

### Reverse generics (opaque returns)

Classic `func zim<T: P>() -> T` lets the **caller** pick `T`. Wanted: implementation picks the type; caller still gets a **stable identity**.

Strawman notation (second generic signature after `->`):

```swift
func evenValues<C: Collection>(in collection: C) -> <Output: Collection> Output
  where C.Element == Int, Output.Element == Int
{
  return collection.lazy.filter { $0 % 2 == 0 }
}
```

- Inside: `C` is a fixed unknown input type.  
- Outside: `Output` is a fixed unknown return type — **same** across calls, so Index/Element can be shared between results.  
- Roles of caller/callee **reversed** vs generic arguments.

Also multi-result same type:

```swift
func groupedValues<C: Collection>(in collection: C)
  -> <Output: Collection> (even: Output, odd: Output)
  where C.Element == Int, Output.Element == Int
```

Existentials/`AnyCollection` hide the type but lose that “same every time” identity. Landed UX: **`some Collection`** (SE-0244) rather than the full reverse-generics surface.

## Expressing constraints directly on arguments and returns

**Problem:** generic signatures introduce type variables and push constraints into distant `where` clauses — “angle bracket blindness” (Brent Simmons). Concrete → generic generalization grows unrecognizable:

```swift
// concrete
func concatenate(a: [Int], b: [Int]) -> [Int]

// fully general (2019) — far from the original shape
func concatenate<A: Collection, B: Collection>(a: A, b: B) -> [A.Element]
  where A.Element == B.Element
```

Existential spelling looks shorter but is **weaker** (no type relationships).

**Other languages:**

| Language | Abbreviated form |
|---|---|
| C++20 | `void bar(Regular auto x, Regular auto y)` |
| Rust | `fn concat(x: impl Iterator, y: impl Iterator) -> impl Iterator` |

**Proposed Swift aesthetic:** keyword **`some`** (“some unspecified yet unique type”) on arguments and returns:

```swift
func concatenate(a: some Collection, b: some Collection) -> some Collection
```

Still missing: **Element** same-type constraints without naming type variables. Strawmen in the post:

```swift
// value-name based (sketch)
where type(of: a).Element == type(of: b).Element

// associated-type constraint in angle brackets (Rust-like)
func concatenate<T>(
  a: some Collection<.Element == T>,
  b: some Collection<.Element == T>
) -> some Collection<.Element == T>
```

Goal: syntactic analogy  
`[T]` ↔ `some Collection<.Element == T>` so generalization from concrete code stays readable.

**Landed evolution of this idea:**

| Vision | Proposal |
|---|---|
| `some` on returns | SE-0244 opaque results |
| `some` on parameters | SE-0341 opaque parameters |
| Angle-bracket PAT constraints | [[Content/SE-0346-Primary-Associated-Types]] (`Collection<String>` not only `.Element ==`) |
| Same surface on existentials | [[Content/SE-0353-Constrained-Existentials]] |

## Clarifying existential types

Bare `Protocol` as a type was meant to “just work” (Java/C# style) but caused the infamous **“Protocol does not conform to Protocol”** confusion: constraint vs existential type are different. With nontrivial `Self`/associated types, an existential often **cannot** conform to its protocol.

**Proposal:** explicit keyword **`any`** (cf. Rust `dyn Trait`):

```swift
var x: any Collection = [1, 2, 3]
var y: any Collection<.Element == Int> = [1, 2, 3]
```

Also unlocks **`extension any Hashable: Hashable`** — today `extension Protocol` means “all conformers,” so there was no syntax to extend only the existential box (needed for nontrivial self-conformance / `==` via `AnyHashable`).

**Landed:** [[Content/SE-0335-Existential-Any]]; constrained form → SE-0353 (`any Collection<Int>` after SE-0346 PATs). Opening → [[Content/SE-0352-Implicit-Open-Existentials]]; PAT unlock → [[Content/SE-0309-Unlock-Existentials]].

## Moving forward (2019 strawman order)

1. [[Content/SE-0244-Opaque-Result-Types]] opaque results (`some` on returns) first — **shipped Swift 5.1**  
2. Generalize `some` to arguments — Swift 5.7 surface  
3. Richer reverse-generics notation if needed  
4. `Protocol<.Assoc>` / PAT constraint shorthand — [[Content/SE-0346-Primary-Associated-Types]]  
5. Explicit `any` for existentials — [[Content/SE-0335-Existential-Any]]

History largely followed this path through Swift 5.6–5.7. Earlier capability wishlist: [[Content/Swift-Generics-Manifesto]] (generalized existentials / opening).

## Map to InductiveKeyPath

| Vision claim | IKP |
|---|---|
| Prefer type-level when multi-value relationships matter | Path algebra / same-type ops → generics / Plan 6 `Tail` |
| Value-level for heterogeneous storage | `.branch` as `any InductiveKeyPathElement<…>` |
| Single-value open is the existential ceiling | SE-0352 helpers on one tail; not shared identity across two boxes |
| Direct constraints without noise | SE-0346 PATs on `InductiveKeyPathElement<Root, Value>` |
| Explicit existential spelling | `any` required for the recursive box |
| Reverse generics / `some` returns | API boundaries that hide concrete path types without full erasure |

---

## WWDC22 realization

[[Content/WWDC22-Embrace-Swift-Generics]] (Holly Borla) teaches the post-roadmap surface: `some` for type-level abstraction on args and results, `any` for value-level erasure, and Swift 5.7 unboxing as the everyday SE-0352 story. Good companion after reading this OP.

## Related pages

[[People/Joe-Groff]] · [[People/Doug-Gregor]] · [[People/Holly-Borla]] · [[TypeTheory/Opaque-Types]] · [[Content/Swift-Generics-Manifesto]] · [[Content/SE-0244-Opaque-Result-Types]] · [[Content/WWDC22-Embrace-Swift-Generics]] · [[Content/SE-0346-Primary-Associated-Types]] · [[Content/SE-0335-Existential-Any]] · [[Content/SE-0353-Constrained-Existentials]] · [[Content/SE-0352-Implicit-Open-Existentials]] · [[Content/SE-0309-Unlock-Existentials]] · [[TypeTheory/Existential-Types]] · [[GADT]] · [[KeyPathElement]] · [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]]
