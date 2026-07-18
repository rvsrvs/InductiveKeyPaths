---
type: knowledge
domain: content
created: 2026-07-18
updated: 2026-07-18
confidence: high
source: ingest
article-date: 2022
url: https://github.com/swiftlang/swift-evolution/blob/main/proposals/0352-implicit-open-existentials.md
---

# SE-0352: Implicitly opened existentials

**Proposal:** [SE-0352](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0352-implicit-open-existentials.md)  
**Author:** Doug Gregor  
**Review manager:** Joe Groff  
**Status:** **Implemented (Swift 5.7)**  
**Upcoming feature flag:** `ImplicitOpenExistentials` (Swift 6.0; enabled in Swift 6 language mode)  
**Impl:** [apple/swift#41996](https://github.com/apple/swift/pull/41996)  
**Decision:** [Accepted](https://forums.swift.org/t/accepted-se-0352-implicitly-opened-existentials/57553)

Third major step in the modern existential story after [[Content/SE-0335-Existential-Any]] (syntax) and [[Content/SE-0309-Unlock-Existentials]] (PAT as types). **Opens** an existential when passed to a generic parameter so the generic sees the **underlying** concrete type, not the box. Manifesto-era “opening existentials” wishlist: [[Content/Swift-Generics-Manifesto]] (strawman `openas`; this SE is the implicit call-site form). Author: [[People/Doug-Gregor]]. Knowledge landing: [[TypeTheory/Opaque-Types]].

## The trap this fixes

```swift
func takeP<T: P>(_ value: T) { }
func test(p: any P) {
  takeP(p)  // pre-SE-0352: "protocol 'P' as a type cannot conform to itself"
}
```

Easy path: generics → `any P`. Hard path back: refactor whole call chains to generics, or write type erasers / `_openExistential` / protocol-extension shims. SE-0352 makes `takeP(p)` succeed by binding `T` to the **runtime underlying type** of that particular `p`.

## Mental model

Opening already happened for **member access** (`p.getA()`, protocol-extension methods). SE-0352 generalizes that to **call arguments** of generic parameters:

| Step | What happens |
|---|---|
| Call `f(existential)` where parameter is `T: P` | Open box → bind `T` to underlying type |
| During the call | Full generic access (`Self`, associated types, same-type ops) |
| After the call | Results mentioning `T` are **type-erased** back to an existential upper bound |

So opening is **local to the call** — not a persistent “opened type” in the user’s type system (contrast rejected explicit-`as some P` alternative).

### `any` ↔ `some` (with SE-0341)

```swift
func hasBells(_ costume: some Costume) -> Bool { … }
// same as hasBells<C: Costume>(_ costume: C)
hasBells(anyCostume)  // opens; works like member opening
```

## When opening is allowed

Rough conditions (see proposal for full matrix):

- Argument is (or can open to) an existential whose constraints cover the generic parameter’s requirements.
- Generic parameter is not otherwise constrained in a way that forces binding to the **box** type.
- **Order of evaluation:** cannot open if the bound generic parameter is used in an **earlier** parameter that must be formed first (would reverse left-to-right evaluation).
- **Swift 5 only:** do **not** open when the existential type **already satisfies** the requirements (unconstrained `T`, `any Error: Error`, some `@objc` protocols) — preserves old box-binding semantics.
- **Swift 6 / `ImplicitOpenExistentials`:** more eager opening (suppression rule dropped); use `as any P` to force box semantics.

### Suppress opening

```swift
f1(p)            // may open
f1(p as any P)   // suppress opening (coercion directly on the argument)
f1((p as any P)) // parentheses disable suppression → opens again
```

## Type erasure of results

If the generic returns something involving the opened type (e.g. `T`, `T.A`), the call result is an existential **upper bound**. Constraints that cannot be expressed as today’s existentials are **lost** (e.g. `B: P where B.A == Int` → may erase only to `any P`).

When information is lost, the proposal requires an explicit coercion for source-stability as existentials get richer (e.g. [[Content/SE-0353-Constrained-Existentials]] can retain primary AT bindings on the re-erased result):

```swift
getBFromQ(q) as any P   // pins the erased result type
```

**Contravariant** side: closures like `body: (T) -> Void` get parameters typed as the existential upper bound (`any P`), not a user-visible opened type — unless the argument is itself a generic function reference (opening chains through).

## What this does *not* do

| Still hard | Why |
|---|---|
| `costume.hasSameAdornments(costume.withBells())` open-coded on `any Costume` | Each use type-erases; two `any Costume` not known same |
| Persistent same-type across statements | Need a generic function (or future explicit open) |
| Value-dependent types | Rejected as dependent typing / mutation hazard |
| Storage of paths as values | Opening is for **calls**, not enum payload encoding |
| Embedded Swift heap ban | Box may still exist before open; Plan 6 still relevant |

## Alternatives rejected (summary)

1. **Explicit `as some P` open** — more expressive in one function body; adds user-visible opened types + scope rules. Possible future; not this proposal. Implicit form ≈ `f(p as some P) as any Q`.
2. **Value-dependent opening** — tie opened identity to the *variable* value; breaks under mutation.

## Relationship to InductiveKeyPath

| SE-0352 capability | IKP relevance |
|---|---|
| Pass `any InductiveKeyPathElement` into `T: InductiveKeyPathElement` generics | Generic path algorithms / algebra helpers can accept boxed tails without `_openExistential` shims |
| Local open + re-erase | Does **not** replace storing a concrete `Tail` type parameter ([[GADT]] Plan 6) |
| Same-type ops still need generics | Prefix algebra / `==` across two opened values still factor into generic functions |
| Swift 6 eagerness | Prefer explicit `as any …` when you truly want the **box** as `T` |

Stack with siblings:

1. [[Content/SE-0335-Existential-Any]] — write `any`
2. [[Content/SE-0309-Unlock-Existentials]] — PAT can be existential; member access rules
3. [[Content/SE-0353-Constrained-Existentials]] — `any P<Args…>` known associated types
4. **SE-0352** — call into generics again without refactoring

---

## WWDC22 teaching model

[[Content/WWDC22-Embrace-Swift-Generics]] presents SE-0352 as **unboxing**: pass `any Animal` into `feed(_ animal: some Animal)` so associated types (`Feed`) and static crop/food relationships return for the call. Prefer that over calling PAT methods on the existential directly.

[[Content/WWDC22-Design-Protocol-Interfaces]] adds the **why**: associated types in **consuming** position cannot be type-erased on `any P` — unbox is mandatory; producing-position ATs erase safely to upper bounds instead.

## Related pages

[[TypeTheory/Opaque-Types]] · [[TypeTheory/Existential-Types]] · [[Content/Wikipedia-Existential-Types]] · [[Content/Swift-Generics-Manifesto]] · [[Content/SE-0309-Unlock-Existentials]] · [[Content/SE-0335-Existential-Any]] · [[Content/SE-0353-Constrained-Existentials]] · [[Content/TSPL-Opaque-and-Boxed-Protocol-Types]] · [[Content/WWDC22-Embrace-Swift-Generics]] · [[Content/WWDC22-Design-Protocol-Interfaces]] · [[People/Doug-Gregor]] · [[People/Holly-Borla]] · [[People/Slava-Pestov]] · [[GADT]] · [[KeyPathElement]] · [[InductiveKeyPath]]
