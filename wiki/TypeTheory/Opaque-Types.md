---
type: knowledge
domain: tech
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
---

# Opaque Types and Boxed Protocol Types

Swift’s two standard ways to **hide a value’s concrete type** behind a protocol interface. Source: [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] (*The Swift Programming Language*). Strategic framing: [[Content/Groff-Improving-UI-of-Generics-2019]] — **type-level** (`some` / generics, identity preserved) vs **value-level** (`any` / existentials, identity erased).

**Evolution anchors:** chronological story [[TypeTheory/Swift-Existential-Evolution]] (ObjC → PAT wall → `some`/`any` → 5.7). Roadmap [[Content/Swift-Generics-Manifesto]] (2016); first `some` returns [[Content/SE-0244-Opaque-Result-Types]] (5.1); 5.6–5.7 stack below.

| Keyword | Name in TSPL | Type identity | Typical cost |
|---|---|---|---|
| `some P` | **Opaque type** | One specific type; compiler knows it, clients don’t | Static; no box required for the identity itself |
| `any P` | **Boxed protocol type** (existential) | Some type exists that conforms to `P`; may change | Box / indirection when needed; runtime flexibility |

> Existential etymology (TSPL): “there exists a type *T* such that *T* conforms to the protocol.”

**Type-theory dual:** universal polymorphism is <math>\forall\alpha.\tau</math> (“for all types”); an existential is <math>\exists\alpha.\tau</math> (“for some hidden type”). Wikipedia’s account (ADT/modules, Mitchell–Plotkin) lives on [[TypeTheory/Existential-Types]] · [[Content/Wikipedia-Existential-Types]].

## Opaque types (`some`) — reverse of generics

**SE-0244 (Swift 5.1):** ships `some P` in **result** position — [[Content/SE-0244-Opaque-Result-Types]]. Later generalized to parameters (Swift 5.7 pedagogy in [[Content/WWDC22-Embrace-Swift-Generics]]).

**Generics:** the *caller* picks type arguments; the implementation is written generically.

```swift
func max<T: Comparable>(_ x: T, _ y: T) -> T { … }
```

**Opaque return:** the *implementation* picks a concrete return type; the caller only sees the protocol.

```swift
func makeTrapezoid() -> some Shape { … }  // one fixed underlying type, hidden
```

Properties:

- Hides implementation wrapper stacks (`JoinedShape<Triangle, FlippedShape<Triangle>>`…) from the public API.
- **Single underlying type** for all return paths (may still depend on generic parameters — e.g. always return `[T]`).
- **Preserves type identity** — associated types can be inferred; nesting and same-type reasoning stay strong.
- Can combine with generics: `func flip<T: Shape>(_ shape: T) -> some Shape`.

Invalid pattern (two different underlying types):

```swift
func invalidFlip<T: Shape>(_ shape: T) -> some Shape {
    if shape is Square { return shape }           // type T
    return FlippedShape(shape: shape)             // type FlippedShape<T> — error
}
```

## Boxed protocol types (`any`) — existentials

```swift
struct VerticalShapes: Shape {
    var shapes: [any Shape]   // mixed concrete types OK
    func draw() -> String { shapes.map { $0.draw() }.joined(separator: "\n\n") }
}
```

Properties:

- Stores **any** conforming type; different elements can differ.
- Access limited to protocol requirements (unless you downcast with `as?`).
- Swift may insert a **box** (extra indirection) → performance cost.
- Looser API contract than `some`: return type need not be unique across paths.

### What you lose with boxing

Compared to opaque/`Self`-aware code:

- Operations needing **same concrete type** on both sides (e.g. `==` with `Self`) often unavailable.
- **`any P` does not conform to `P`** — the *box* is not a witness. Pre–SE-0352, that blocked `takeP(anyP)` for `takeP<T: P>`; **[[Content/SE-0352-Implicit-Open-Existentials]]** opens the box at the call so the generic sees the underlying type (local to the call; results re-erased).
- Nested / open-coded same-type uses can still fail without factoring into a generic function (two separately erased `any P` values are not known equal).
- Associated-type protocols historically awkward as bare return types; TSPL shows bare `Container` fails, while `some Container` works and still infers `Item`.

### SE-0309: unlocking PAT existentials (Swift 5.7)

Source: [[Content/SE-0309-Unlock-Existentials]].

**Before:** any protocol with associated types or non-covariant `Self` on a *requirement* could not be used as a type at all (`Protocol can only be used as a generic constraint…`).

**After:** every protocol may form an existential. Restrictions move to **individual member access**:

A member is usable on an existential **unless** its type (from the existential’s view) mentions `Self` or `Self`-rooted associated types in **non-covariant** position.

| Position | Treatment |
|---|---|
| Covariant (`-> Self`, `-> SubSequence`, `Optional`/`Array` carriers, …) | Type-erased to the existential / upper bound — **allowed** |
| Contravariant / invariant (params taking `Self`, `append(Element)`, `EnumeratedSequence<Self>`, …) | **Blocked** — prefer generics |
| Associated type with **known** concrete binding (`Element == Int`, superclass `typealias`) | Treated as concrete — **allowed** |

Still true after SE-0309:

- Existential **box** ⊭ protocol as a static witness; box cost remains.
- Open-coded multi-step same-type uses still limited without a generic function (see SE-0352).
- Call-site escape hatch: [[Content/SE-0352-Implicit-Open-Existentials]] (Swift 5.7).

This is why `any InductiveKeyPathElement<Next, Value>` is *legal* despite associated types: SE-0309 unlocked the existential; constraining the primary associated types keeps endpoint members in the “known implementation” regime where possible.

### SE-0157: recursive protocol constraints (Swift 4.1+)

Source: [[Content/SE-0157-Recursive-Protocol-Constraints]].

Associated types may be constrained to the **enclosing protocol** (and refinements), e.g.:

```swift
protocol Sequence {
    associatedtype SubSequence: Sequence
        where Element == SubSequence.Element,
              SubSequence.SubSequence == SubSequence
}
```

Pre-4.1 this was illegal; facts lived in docs. Stdlib `Sequence`/`Collection` hierarchy was updated to require recursive shape (fewer client `where` clauses; invalid conformances rejected). Foundation for later PAT / constrained-existential UI ([[Content/SE-0346-Primary-Associated-Types]], [[Content/SE-0353-Constrained-Existentials]]). Distinct from IKP’s **value-level** inductive recursion (`.branch`), but same “nested thing is still a Sequence/path” idea.

### SE-0346: primary associated types (Swift 5.7+)

Source: [[Content/SE-0346-Primary-Associated-Types]].

Protocols declare **primary** associated types in angle brackets; use sites constrain them like generics:

```swift
protocol Sequence<Element> { associatedtype Element; … }

func f() -> some Sequence<String> { … }
func g<S: Collection<String>>(_ s: S) { … }
// ≡ where S.Element == String
```

Unlocks same-type constraints on **opaque results** (no `where` on `-> some P` before). Does **not** alone enable `any Sequence<String>` (that’s SE-0353). No runtime/ABI dependency — fully back-deployable. IKP: `protocol InductiveKeyPathElement<Root, Value>`.

### SE-0353: constrained existentials (Swift 5.7+)

Source: [[Content/SE-0353-Constrained-Existentials]].

Same angle-bracket surface as SE-0346, on **`any`**:

```swift
any Collection<String>                    // Element == String
any InductiveKeyPathElement<Next, Value>  // Root == Next, Value bound
```

| Effect | Detail |
|---|---|
| Desugaring | PAT args → same-type requirements on the existential |
| Member access | Concrete PATs unlock members that SE-0309 would block when the AT was abstract (e.g. `append` on `any RangeReplaceableCollection<Int>`) |
| Variance | **Invariant** — no free `any Collection<NSView>` → `any Collection<Any>` |
| Erasure | Covariant results / SE-0352 opens can re-erase *to* constrained existentials (`any Sequence<Int>`) |
| Runtime | Needs parameterized-existential ABI (not freely back-deployable) — unlike SE-0346 |

This is the precise spelling of IKP’s `.branch` child — not bare `any InductiveKeyPathElement`.

### SE-0335: explicit `any` spelling (Swift 5.6+)

Source: [[Content/SE-0335-Existential-Any]].

Bare `P` as a type was “active harm”: same lightweight spelling as a constraint, but existential **costs and limits** (box, dynamic dispatch, missing members, non-conformance) were invisible. SE-0335 introduces the dual of opaque `some`:

```swift
let erased: any Shape = Triangle(size: 3)   // explicit existential
let opaque: some Shape = makeTrapezoid()  // single hidden concrete type
```

| Rule | Detail |
|---|---|
| Grammar | `any` + protocol / composition / (existential) metatype |
| Not valid | `any` on structs, type params, function types |
| `Any` / `AnyObject` | `any` optional (name already means erasure) |
| Metatypes | `any P.Type` = ∃ concrete metatype; `(any P).Type` = metatype of the existential |
| PAT / `Self` protocols | **`any` required immediately** even in Swift 5 mode (pairs with SE-0309 unlock) |
| Migration | `ExistentialAny` flag → future language mode requires `any` everywhere |

**Performance callout from the proposal (relevant to [[GADT]]):** unless the value fits an inline ~3-word buffer, existentials need dynamic allocation; plus RC, pointer indirection, and dynamic dispatch that cannot be optimized away.

IKP writes `any InductiveKeyPathElement<…>` deliberately: after SE-0335 this is not style preference — for a PAT protocol it is the **required** existential spelling.

### SE-0352: implicitly opened existentials (Swift 5.7+)

Source: [[Content/SE-0352-Implicit-Open-Existentials]].

**Problem:** once a value is `any P`, calling `f<T: P>(_: T)` failed because the box does not conform to `P`.

**Fix:** at the call, **open** the existential — bind `T` to the runtime underlying type (same idea as member access on `any P`). After the call, results involving `T` are type-erased to an existential upper bound.

| Swift mode | Opening policy |
|---|---|
| Swift 5 | Open only when the call would otherwise fail (if box already satisfies requirements, keep box binding — source-compatible) |
| Swift 6 / `ImplicitOpenExistentials` | Open more eagerly; force box with `as any P` on the argument |

Does **not** introduce user-visible opened types across statements; does **not** make two successive opens of the same variable share a static type. Storage of recursive path tails as `any …` still pays the box until Plan 6.

## Side-by-side: three array designs

| Declaration | Element types | Identity |
|---|---|---|
| `struct V<S: Shape> { var shapes: [S] }` | One type `S` | Visible to clients |
| `var shapes: [some Shape]` | One type | Hidden (opaque) |
| `var shapes: [any Shape]` | Many types | Hidden (boxed) |

## `some` in parameter position ≠ opaque return

```swift
func drawTwice(_ shape: some Shape) -> String { … }
// equivalent sugar for:
func drawTwice<SomeShape: Shape>(_ shape: SomeShape) -> String { … }
```

- Introduces an **unnamed generic parameter**, not an opaque type.
- Multiple `some` parameters are **independent** types (no implicit same-type constraint).
- Lightweight form cannot attach `where` / `==` constraints — use named generics for that.

## Mental model

```
                who chooses the concrete type?
                         │
          ┌──────────────┴──────────────┐
          ▼                             ▼
     caller chooses              implementation chooses
     (generics / `some`          (opaque return `some P`)
      on parameters)
                         │
                         ▼
              runtime may store many types
              (boxed `any P` existential)
```

## Relevance to InductiveKeyPath

The inductive path enum’s recursive case is a **boxed protocol type**:

```swift
case branch(
    keyPath: KeyPath<Root, Next>,
    child: any InductiveKeyPathElement<Next, Value>
)
```

| TSPL fact | IKP consequence |
|---|---|
| Box / indirection | Heap allocation + dynamic dispatch on the child |
| Identity erasure | Child’s internal intermediate types erased; only `Next`/`Value` remain |
| Nested `any` does not restore generics | You cannot recover a true GADT with nested boxes alone |
| Embedded Swift | Existentials / heap boxes disallowed → [[GADT]] Plan 6 rewrite |
| Prefer concrete generics when possible | `IKPBranch<Root, Next, Tail: InductiveKeyPathElement>` keeps identity without a box |

`some` opaque returns are still useful for **module boundaries** (hide path implementation types from clients) but do not replace the need for a recursive value encoding.

See [[GADT]], [[KeyPathElement]], [[InductiveKeyPath]], [[Optics/Composition]], [[TypeTheory/Monad]].

---

## WWDC22 pedagogy (Holly Borla)

Source: [[Content/WWDC22-Embrace-Swift-Generics]] (*Embrace Swift generics*, session 110352).

Session definitions that match this page’s table:

| Term | Talk meaning |
|---|---|
| Opaque type | Placeholder for a **specific** concrete type (`some P` **or** named `<T: P>`) |
| Underlying type | That concrete type; **fixed for the value’s scope** |
| Existential / `any P` | One static type; dynamic underlying type may vary; **box** + **type erasure** |
| Unbox | Swift 5.7: pass `any P` into `some P` / generic — open the box for the call ([[Content/SE-0352-Implicit-Open-Existentials]]) |

Workflow taught: concrete types → spot repetitive overloads → protocol + `associatedtype` → write `some` APIs → reach for `any` only for heterogeneous storage (e.g. `[any Animal]`), then open back into `some` when you need associated-type relationships.

Position rule (who chooses the underlying type):

| Position | Chooses underlying type |
|---|---|
| Parameter `some P` | Caller |
| Result `some P` | Implementation |
| Local `some P` | Initializer expression |

Guideline slogan (session): prefer `some` like prefer `let`; switch to `any` only when you need flexible storage.

### PAT result erasure + constrained results (Slava Pestov, 110353)

Source: [[Content/WWDC22-Design-Protocol-Interfaces]].

| Associated-type position | On `any P` | Action |
|---|---|---|
| **Producing** (result) | Erase to upper-bound existential (`CommodityType` → `any Food`) | Safe |
| **Consuming** (parameter) | No safe erase | Unbox into `some` / generic |

Constrained results (Swift 5.7 PATs):

- `some Collection<any Animal>` — hide concrete collection; keep Element  
- `any Collection<any Animal>` — when underlying collection type may vary across calls  

Same-type `where` clauses across related protocols collapse infinite AT towers into real model equivalences (e.g. `CropType.FeedType == Self`) so multi-step generic chains type-check.

## Related pages

[[TypeTheory/Swift-Existential-Evolution]] · [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] · [[Content/Swift-Generics-Manifesto]] · [[Content/SE-0244-Opaque-Result-Types]] · [[Content/WWDC22-Embrace-Swift-Generics]] · [[Content/WWDC22-Design-Protocol-Interfaces]] · [[People/Doug-Gregor]] · [[People/Holly-Borla]] · [[People/Slava-Pestov]] · [[Content/Groff-Improving-UI-of-Generics-2019]] · [[TypeTheory/Existential-Types]] · [[Content/Wikipedia-Existential-Types]] · [[Content/SE-0157-Recursive-Protocol-Constraints]] · [[Content/SE-0309-Unlock-Existentials]] · [[Content/SE-0335-Existential-Any]] · [[Content/SE-0346-Primary-Associated-Types]] · [[Content/SE-0352-Implicit-Open-Existentials]] · [[Content/SE-0353-Constrained-Existentials]] · [[GADT]] · [[KeyPathElement]] · [[InductiveKeyPath]] · [[DependentTypes]] · [[Optics/Composition]] · [[TypeTheory/Monad]]
