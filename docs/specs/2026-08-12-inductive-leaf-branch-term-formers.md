# Design: Concrete `#inductiveLeaf` / `#inductiveLet` Term-Formers

**Date:** 2026-08-12  
**Amended:** 2026-08-13 — expression `#inductiveBranch` withdrawn (D6); multi-hop is
`#inductiveLet` (`@freestanding(declaration)`).  
**Status:** Draft (plan `2026-08-12-inductive-leaf-branch-term-formers` is the
implementation contract)  
**Author:** Grok Build  
**Prior art:**
[`2026-08-11-keyed-hop-identity-metatype-factories.md`](2026-08-11-keyed-hop-identity-metatype-factories.md),
bug `176e874`, learning 2026-07-26 (freestanding-macro overloading),
`#inductiveTraversal` in [`Sources/InductiveTraversal/Macros.swift`](../../Sources/InductiveTraversal/Macros.swift)

> **Next step:** `/plan-review` then `/plan-implement` on the amended plan.  
> **Release kind (user, 2026-08-12):** **patch**. Old `#inductive` / `#inductiveWritable` names are **removed in the same land** (no deprecation shim).

---

## Overview

`#inductive` is documented and intended as the idiomatic value-level constructor for
`InductiveKeyPath` (and the CasePath overload). Its *expansion* already emits a concrete
IIFE of `InductiveKeyPath.leaf(_:)` / `.branch(_:tail:)`. Its *declaration* does not: both
the KeyPath and CasePath macros are named `inductive` and return `any …Element` (a
typealias for the `@GADT`-generated `Induction` protocol). Overloading a
`@freestanding(expression)` name defeats type-directed re-expansion, so an unannotated
`let x = #inductive(\…)` is an existential. Protocol-extension `~=` does not apply when
the left-hand side is `any`, and parameters of type
`InductiveKeyPath.Branch<Blog, Post, some …>` reject `any Induction`.

This spec originally proposed uniquely named **expression** formers with concrete GADT
result types. The Phase 1 spike showed unannotated `#inductiveBranch` cannot infer
`Next` / `Tail` from `KeyPath<Root, Value>` (`generic parameter 'Tail' could not be
inferred`). The IIFE is fine under an explicit annotation.

**Amended design:** 1-hop stays an expression (`#inductiveLeaf` and writable / CasePath
twins — `Leaf<Root, Value>` infers from the argument). Multi-hop is
`#inductiveLet("name", \path)` — a `@freestanding(declaration)` that emits
`let name = InductiveKeyPath.leaf/branch(…)`. Hop-count after identity cut-elimination
still applies. Expression-position `Branch` stays factories.

CasePath in **this** plan is **Leaf-only** (`#inductiveCaseLeaf`). Multi-hop CasePath
stays on `@Prism` `*Path.value` / manual `Branch` until a future plan retracts the
token-free / IIFE non-goal. Hop-token resolution failure is not the same risk as
`Next`/`Tail` inference (D10).

---

## Background & Motivation

### Current state

There are two macros named `#inductive`:

| Module | Declaration | Declared result |
|---|---|---|
| [`Sources/InductiveKeyPath/Macros.swift`](../../Sources/InductiveKeyPath/Macros.swift) | `#inductive(_ keyPath: KeyPath<Root,Value>)` | `any InductiveKeyPathElement<Root,Value>` = `any InductiveKeyPath.Induction` |
| [`Sources/InductiveCasePath/Macros.swift`](../../Sources/InductiveCasePath/Macros.swift) | `#inductive(_ casePath: CasePath<Root,Value>)` | `any InductiveCasePathElement<Root,Value>` = `any InductiveCasePath.Induction` |

Related distinct names (the working pattern):

| Macro | Declared result |
|---|---|
| `#inductiveWritable` | `any InductiveWritableKeyPathElement` = `any InductiveWritableKeyPath.Induction` |
| `#inductiveTraversal` | **concrete** `InductiveTraversal.Leaf<Root, Value>` |

`InductiveKeyPathElement` is a typealias for `InductiveKeyPath.Induction`
([`Sources/InductiveKeyPath/InductiveKeyPathElement.swift`](../../Sources/InductiveKeyPath/InductiveKeyPathElement.swift)).
The same pattern holds for writable
([`InductiveWritableKeyPathElement.swift`](../../Sources/InductiveKeyPath/InductiveWritableKeyPathElement.swift))
and case-path
([`InductiveCasePathElement.swift`](../../Sources/InductiveCasePath/InductiveCasePathElement.swift)).

The KeyPath expander (`InductiveMacro` → `KeyPathLiteralParsingPass` →
`InductiveKeyPathExprBuildPass` with `isFreestanding: true`) already emits the concrete
IIFE documented in
[`ExprSyntax+InductiveKeyPath.swift`](../../Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift):

```swift
{
    struct _H0: DependentHop, @unchecked Sendable {
        nonisolated(unsafe) static let value: KeyPath<Root, _> = \Root.prop0
    }
    struct _H1: DependentHop, @unchecked Sendable {
        nonisolated(unsafe) static let value: KeyPath<_H0.Value, _> = \_H0.Value.prop1
    }
    return InductiveKeyPath.branch(_H0.self, tail: InductiveKeyPath.leaf(_H1.self))
}()
```

Boxing is only the **declaration**. Snapshot tests in
[`Tests/InductiveMacroTests/MacroExpansionTests.swift`](../../Tests/InductiveMacroTests/MacroExpansionTests.swift)
already assert that concrete spine.

### Why Phase 4 did not finish the job

Plan `2026-08-11-keyed-hop-identity-metatype-factories` Phase 4 was supposed to make
`#inductive` / `#inductiveWritable` the idiomatic example API. CHANGELOG Phase 4
describes a factory rewrite with `#inductive` left as print labels plus one contrast
pair in `BasicExamples.swift`. **The live tree does not match that CHANGELOG prose.**

Today the macros *are* the everyday example API:

- [`BasicExamples.swift`](../../Sources/InductiveKeyPathExamples/BasicExamples.swift)
  header: “Remaining demonstrations use `#inductive` / `#inductiveWritable`.” Many live
  calls, not one contrast pair.
- [`Models+HopTokens.swift`](../../Sources/InductiveKeyPathExamples/Models+HopTokens.swift):
  “`#inductive` is the idiomatic construction API.” `DependentHop` metatypes exist only
  for the few sites that need a concrete `Branch<Root, Next, …>`.
- Algebra / observer / partial-order / deep-chain / extensional-match examples all
  call `#inductive` / `#inductiveWritable`.

Factories
([`InductiveKeyPath.leaf` / `.branch`](../../Sources/InductiveKeyPath/InductiveKeyPath.swift),
[`InductiveWritableKeyPath.leaf` / `.branch`](../../Sources/InductiveKeyPath/InductiveWritableKeyPath.swift))
remain only where the **declared type** cannot be `any Induction`: the
`readPostField` / `readAuthorField` helpers in
[`TypeConstrainedFunctionExamples.swift`](../../Sources/InductiveKeyPathExamples/TypeConstrainedFunctionExamples.swift)
(`InductiveKeyPath.Branch<Blog, Post, some InductiveKeyPathElement<Post, V>>` and the
Author twin) and hop tokens in `BorrowedWitnessExamples`. Those helpers are the
acceptance site — not a wholesale factory rewrite.

The Phase 4 assumption still recorded in CHANGELOG (“`#inductive` stays `any Induction`
at its declared return type, so algebra examples use factories”) is the bug at those
declared-type sites. Unannotated `let` / `some Induction` parameters already accept the
macro; they just box. Migration volume is “rename every `#inductive(` /
`#inductiveWritable(` call and unbox the `Branch<…>` sites,” not “convert the example
suite off factories.”

### Root cause (compiler, not expander)

1. **Declared `any Induction`.** Unannotated `let x = #inductive(\…)` is an existential.
   Protocol-extension `~=` in
   [`Sources/KeyPathAlgebra/PathAlgebra+OperationsDefaults.swift`](../../Sources/KeyPathAlgebra/PathAlgebra+OperationsDefaults.swift)
   is `static func ~=(lhs: Self, rhs: some KeyPathOperations<…>)` — it does not apply
   when `lhs` is `any`. Concrete `Branch<…>` parameters reject `any Induction`.
2. **Overloaded freestanding name.** Two `#inductive` overloads (KeyPath vs CasePath)
   defeat type-directed re-expansion. The compiler type-checks at the declared
   `any Induction` instead of inlining the concrete `Leaf`/`Branch` IIFE. This is why
   `#inductiveWritable` and `#inductiveTraversal` already have distinct names (bug
   `176e874`, learning 2026-07-26). The KeyPath/CasePath pair is the same foot-gun.

`#inductiveTraversal` is the working precedent: unique name + concrete `Leaf<Root, Value>`
declared result, so unannotated `let t = #inductiveTraversal(\Organization.members)` infers
the concrete struct.

### Experiments already run (do not re-propose)

| Attempt | Result |
|---|---|
| Omit the result type on the macro declaration | Swift types the call as `()`. Every example: "inferred to have type `()`" / "Cannot convert Leaf/Branch to closure result type `()`". |
| Assign `#inductive(...)` to an explicit `InductiveKeyPath.Branch<Blog, Post, Leaf<…>>` | "Cannot convert `any Induction<Blog, String>` to specified type `Branch<…>`". Re-expansion is dead while the name is overloaded. |
| `some Induction` / `some Protocol` on the freestanding declaration | Illegal (`swift-macro-expert`: "Swift prohibits `some Protocol` in freestanding macro declarations"). |

### Identity cut-elimination — verified, not assumed

The conversation default was: hop-count matching happens after "the same identity
cut-elimination the expander already applies." **The expander does not apply it today.**

| Site | What it does with `\.self` / identity |
|---|---|
| [`KeyPathLiteralParsingPass`](../../Sources/GADTMacroPasses/KeyPathLiteralParsingPass.swift) | Treats `self` as an ordinary property component. `\Blog.self` → `["self"]`. `\Blog.self.owner` → `["self", "owner"]`. No stripping. |
| Freestanding IIFE (`init(inductiveIIFEClosure:…)` in [`ExprSyntax+InductiveKeyPath.swift`](../../Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift)) | One `_H{n}` per parsed component, including `self`. `\Blog.self.owner` expands to a **2-hop Branch**, not a Leaf. |
| Attached `@Lens` path (`init(inductiveKeyPath:components:namespace:)`) | Drains **uppercase-leading** components as a type prefix and may insert a `SelfHop` identity-branch so `Next` is the member type. That is a SwiftSyntax root-prefix artefact, **not** `\.self` cut-elim. |
| Comparison (`HopSequence.isPrefixOf`, `~=`) | Identity hops remain in `components`. [`ExtensionalMatchTests.swift`](../../Tests/InductiveKeyPathTests/ExtensionalMatchTests.swift): "Cut-elimination of identity hops is a Phase 5+ concern." |

`Vision.md` and some example comments claim `#inductive(\Company.self.division)` is
cut-eliminated. That is documentation drift. This design **adds** expansion-time
cut-elim as part of the hop-count gate; it does not pretend the IIFE already does it.
Raw `KeyPathExprSyntax` component count before cut-elim would lie.

---

## Goals & Non-Goals

### Goals

1. Unique term-former names with **concrete GADT declared result types** so type-directed
   re-expansion can inline `Leaf` / `Branch`.
2. Unannotated `let path = #inductiveBranch(\Company.division.region)` infers
   `InductiveKeyPath.Branch<Company, Division, InductiveKeyPath.Leaf<Division, Region>>`.
3. Hop-count mismatch is a **macro diagnostic** after identity cut-elim, pointing at the
   sibling term-former.
4. Remove the existential `#inductive(_:)` (KeyPath **and** CasePath) and
   `#inductiveWritable(_:)`. No `any Induction` term-former remains.
5. KeyPath / Writable examples, Vision, DocC, and snapshot tests use the new names.
   Type-constrained `Branch<Blog, Post, …>` helpers accept `#inductiveBranch(\…)`.
   CasePath examples convert **1-hop** sites to `#inductiveCaseLeaf` only; multi-hop
   `DeepPathExamples` / `PartialOrderExamples` stay on `@Prism` / manual `Branch` (D10).
6. Zero warnings (`-warnings-as-errors`). No `Package.swift` dependency changes.

### Non-goals

- Changing `@Lens` / `@Prism` attached spines (`isFreestanding: false` stays).
- Changing `leaf(_:)` / `branch(_:tail:)` factories or `@GADT` memberwise constructors.
- Implementing comparison-time (`HopSequence`) identity cut-elim (still Phase 5+ on
  `components`). This spec only cut-eliminates **at expansion** so the emitted spine
  matches the morphism users write.
- `#inductiveTraversal` (already concrete `Leaf`; single-hop only).
- `#inductiveCaseBranch` and any CasePath multi-hop freestanding former (D10).
- `InductiveCasePath` token-free identity / IIFE rewrite — a **separate future plan**
  if we ever want `#inductiveCaseBranch`. Retracting this non-goal is not in scope
  here; do not treat a hop-token failure as KeyPath-style inference failure (A6).
- A deprecation window that keeps `any Induction` `#inductive` shipping (closed:
  **remove in the same land**).

---

## Proposed Design

### §1 — Unique names, concrete results

```swift
// Sources/InductiveKeyPath/Macros.swift

@freestanding(expression)
public macro inductiveLeaf<Root, Value>(
    _ keyPath: KeyPath<Root, Value>
) -> InductiveKeyPath.Leaf<Root, Value>

@freestanding(expression)
public macro inductiveBranch<Root, Next, Value, Tail: InductiveKeyPath.Induction>(
    _ keyPath: KeyPath<Root, Value>
) -> InductiveKeyPath.Branch<Root, Next, Tail>
where Tail.Root == Next, Tail.Value == Value
```

Writable (same shape, `WritableKeyPath`, `InductiveWritableKeyPath.*`,
`InductiveWritableKeyPath.Induction`):

```swift
@freestanding(expression)
public macro inductiveWritableLeaf<Root, Value>(
    _ keyPath: WritableKeyPath<Root, Value>
) -> InductiveWritableKeyPath.Leaf<Root, Value>

@freestanding(expression)
public macro inductiveWritableBranch<Root, Next, Value, Tail: InductiveWritableKeyPath.Induction>(
    _ keyPath: WritableKeyPath<Root, Value>
) -> InductiveWritableKeyPath.Branch<Root, Next, Tail>
where Tail.Root == Next, Tail.Value == Value
```

CasePath **this plan is Leaf-only** (D10). Argument is `CasePath`. Expansion stays the
existing flat `Leaf` constructor in
[`ExprSyntax+InductiveCasePath.swift`](../../Sources/InductiveCasePathSyntax/ExprSyntax+InductiveCasePath.swift)
(first hop already qualified as `Root.XxxHop`). There is **no** `#inductiveCaseBranch`.

```swift
@freestanding(expression)
public macro inductiveCaseLeaf<Root, Value>(
    _ casePath: CasePath<Root, Value>
) -> InductiveCasePath.Leaf<Root, Value>
```

A 2+-hop CasePath literal on `#inductiveCaseLeaf` is a diagnostic, not a Branch
expansion: “`#inductiveCaseLeaf` supports a single hop; multi-hop CasePath uses
`@Prism` `*Path.value` or a manual `InductiveCasePath.Branch`.” Multi-hop examples
already document why (`DeepPathExamples.swift`: “`#inductive` cannot be used for
multi-hop case paths because the macro cannot infer intermediate enum types needed
to resolve `XxxHop` names”). Snapshot
`#inductive(\Root1.Cases.branch.left)` emits `PathHopID(LeftHop.self)` — `LeftHop`
is not in scope at a normal call site. Declaring `Branch<Root, Next, Tail>` does
not invent those tokens. That is **unresolved hop token**, not `Next`/`Tail`
inference (see §2 classification).

`#inductiveLeaf` matches the `#inductiveTraversal` pattern: `Leaf<Root, Value>` is
inferred from the key-path argument. `#inductiveBranch` needs `Next` / `Tail` that are
**not** parameters of `KeyPath<Root, Value>`. Those must come from the IIFE via
type-directed re-expansion, which is possible **only because the name is unique**.

Delete:

```swift
public macro inductive<Root, Value>(…) -> any InductiveKeyPathElement<…>
public macro inductiveWritable<Root, Value>(…) -> any InductiveWritableKeyPathElement<…>
public macro inductive<Root, Value>(…) -> any InductiveCasePathElement<…>  // CasePath overload
```

Leaving any of these would keep an `any Induction` former or keep the name `#inductive`
alive as a CasePath-only trap.

### §2 — Load-bearing inference spike (PR 0)

Unannotated everyday use:

```swift
let path = #inductiveBranch(\Company.division.region)
// must infer:
// InductiveKeyPath.Branch<
//     Company,
//     Division,
//     InductiveKeyPath.Leaf<Division, Region>
// >
```

If the front-end still types the call at a generic skeleton and refuses to re-expand into
the IIFE's `return InductiveKeyPath.branch(_H0.self, tail: InductiveKeyPath.leaf(_H1.self))`,
then `#inductiveBranch` requires an explicit type annotation at every site — worse than
today's factories. **That fails the design. Stop. Do not land hop-count gates or example
migrations on a dead inference path.**

Spike matrix (minimum). Classify a red result; do not collapse hop-token failure into
“inference failed.”

| Call site | Expected | Red means |
|---|---|---|
| Unannotated `let p = #inductiveBranch(\Blog.owner.displayName)` | Infers `Branch<Blog, Author, Leaf<Author, String>>` | **generic skeleton** — design kill |
| `readAuthorField(#inductiveBranch(\Blog.owner.displayName), …)` copied from `TypeConstrainedFunctionExamples.swift` | Compiles | **generic skeleton** or **annotation required** — design kill |
| Nested 3+ hops `let p = #inductiveBranch(\Blog.owner.profile.bio)` | Infers nested `Branch` | **generic skeleton** — design kill |
| Protocol-extension `p ~= q` with both sides unannotated lets | Compiles | **lhs still existential** — design kill |
| Writable sibling (optional in spike) `let w = #inductiveWritableBranch(\Blog.owner.displayName)` | Same as KeyPath Branch | **generic skeleton** — Writable follow-on, KeyPath may still ship |
| `#inductiveCaseLeaf(\Root1.Cases.direct)` (optional in spike) | Infers `Leaf<Root1, …>` | **generic skeleton** on a `Leaf<Root, Value>` declaration (unlikely; same pattern as `#inductiveTraversal`) |
| `#inductiveCaseBranch(\Root1.Cases.branch.left)` | **Out of plan.** If a spike still tries it: expect **unresolved hop token** (`LeftHop` not in scope), which is **not** `Next`/`Tail` inference | Do not treat as KeyPath kill; do not ship CasePath Branch |

`#inductiveLeaf` is low risk (same declared-type pattern as `#inductiveTraversal`). It can
ride with the spike but is not the kill criterion.

**Name deletion is one merge.** When KeyPath `#inductive` dies, CasePath `#inductive`
dies in the **same** merge (D4). The replacement that lands with that deletion is
`#inductiveCaseLeaf` only — not `#inductiveCaseBranch`. No intermediate `master` may
export a CasePath-only `#inductive`.

### §3 — Expansion-time identity cut-elimination, then hop-count

**Two pipelines.** Do not hop-count CasePath on the raw argument walk.

- **KeyPath / Writable:** `KeyPathLiteralParsingPass` → `cutEliminateIdentityHops`
  (drop `self`; empty → restore one `self`) → hop-count → IIFE emit from the
  cut-eliminated list.
- **CasePath:** argument walk → **`drainUppercasePrefix` first** (`Cases` and other
  uppercase-leading segments; the existing helper in
  `ExprSyntax+InductiveCasePath.swift` — **not** the `@Lens` `SelfHop`
  identity-branch) → `cutEliminateIdentityHops` → hop-count on **that remainder**
  → emit. `\Root1.Cases.direct` parses as `["Cases", "direct"]`; after drain it is
  `[direct]` — hop-count **1**, a legal `#inductiveCaseLeaf`. Hop-counting before
  drain would treat every legal 1-hop CasePath as a 2-hop error.

**Rule (KeyPath / WritableKeyPath property components):**

1. Drop every component whose name is `self` (identity hop).
2. If the list is then empty, restore a single `self` — the identity leaf `\Root.self`
   is a valid morphism, not an error.
3. Hop-count is `cutEliminated.count`:
   - `1` → `#inductiveLeaf` / `#inductiveWritableLeaf` / `#inductiveCaseLeaf`
   - `≥ 2` → `#inductiveBranch` / `#inductiveWritableBranch`. For CasePath, `≥ 2`
     is **not** a Branch former: `#inductiveCaseLeaf` diagnoses (D10).

| Written literal | Parsed | After cut-elim | Former |
|---|---|---|---|
| `\Blog.name` | `[name]` | `[name]` | Leaf |
| `\Blog.self` | `[self]` | `[self]` | Leaf |
| `\Blog.self.self` | `[self, self]` | `[self]` | Leaf |
| `\Blog.self.owner` | `[self, owner]` | `[owner]` | Leaf |
| `\Blog.owner.self` | `[owner, self]` | `[owner]` | Leaf |
| `\Blog.owner.displayName` | `[owner, displayName]` | same | Branch |
| `\Blog.self.owner.displayName` | `[self, owner, displayName]` | `[owner, displayName]` | Branch |

Mismatch diagnostics (error, on the expansion node), parallel to
`InductiveTraversalMacroDiagnostic.requiresSingleHop` in
[`Sources/OpticsMacros/TraversalMacro.swift`](../../Sources/OpticsMacros/TraversalMacro.swift):

- `#inductiveLeaf(\Blog.owner.displayName)` →
  "`#inductiveLeaf` requires a 1-hop path after identity cut-elimination; use `#inductiveBranch`".
- `#inductiveBranch(\Blog.name)` →
  "`#inductiveBranch` requires a 2+-hop path after identity cut-elimination; use `#inductiveLeaf`".
- Same copy for the Writable pair.
- `#inductiveCaseLeaf(\Root1.Cases.branch.left)` →
  "`#inductiveCaseLeaf` supports a single hop after `Cases`/identity drain; multi-hop CasePath uses `@Prism` or a manual `Branch`".

The IIFE spine **must be built from the cut-eliminated list**, so
`#inductiveLeaf(\Blog.self.owner)` expands like `#inductiveLeaf(\Blog.owner)` — one `_H0`,
`return InductiveKeyPath.leaf(_H0.self)`. Otherwise hop-count and emitted type diverge.

Do **not** use attached-path uppercase-prefix drain (`SelfHop` identity-branch) as a
substitute. That path stays `@Lens`-only. Freestanding KeyPath does not reuse
`init(inductiveKeyPath:components:)` drain.

**CasePath drain + empty remainder.** `InductiveCasePathMacro` walks components, then
`ExprSyntax.init(inductiveCasePath:components:)` calls `drainUppercasePrefix` (`Cases`
and other uppercase-leading segments). Today, if `props` is empty after that drain, the
expander emits an identity `Leaf` with `SelfHop` (`ExprSyntax+InductiveCasePath.swift`
lines 32–34). This plan keeps that behavior:

| Written (CasePath) | After `Cases`/uppercase drain + `self`-drop | Former |
|---|---|---|
| `\Root1.Cases.direct` | `[direct]` | `#inductiveCaseLeaf` |
| `\Root1.Cases.branch.left` | `[branch, left]` | **error** on `#inductiveCaseLeaf` (no Branch former) |
| drain yields `[]` (identity / only-`Cases` remainder) | restore a single identity hop | `#inductiveCaseLeaf` emitting today's `SelfHop` identity `Leaf` — same as restore-`self` on KeyPath; **not** a diagnostic |

Hop-count for CasePath is after drain + drop. Empty-after-drain is an identity Leaf,
not an error.

### §4 — Implementation sketch (reuse, don't fork)

Keep expansion bodies. Add a hop-count gate. Register new plugin types.

**KeyPath / Writable** (parse → cut-elim → hop-count → IIFE):

```text
FreestandingMacroExpansionSyntax
        │
        ▼
KeyPathLiteralParsingPass (I1)
        │  rootType, components          // e.g. \Blog.self.owner → ["self", "owner"]
        ▼
cutEliminateIdentityHops(components)   // NEW — drop self; empty → restore self
        │  ["owner"]
        ▼
hopCountGate(expected: .leaf | .branch)
        │
        ▼
InductiveKeyPathExprBuildPass (I2)     // isFreestanding: true; cut-elim'd components
        ▼
ExprSyntax (IIFE)
```

**CasePath** (walk → **drain `Cases`/uppercase first** → cut-elim → hop-count → emit).
`cutEliminateIdentityHops` drops only the name `self`; it will not remove `Cases`.
Drain must run **before** hop-count. Drain today lives *inside*
`ExprSyntax.init(inductiveCasePath:components:)`; the gate must call
`drainUppercasePrefix` first (or emit from an already-drained list / a flag so
emit does not drain twice).

```text
FreestandingMacroExpansionSyntax
        │
        ▼
CasePath argument walk                 // \Root1.Cases.direct → ["Cases", "direct"]
        │
        ▼
drainUppercasePrefix                   // existing helper; NOT @Lens SelfHop branch
        │  ["direct"]                   // worked row: hop-count 1, not 2
        ▼
cutEliminateIdentityHops               // drop self; empty → restore identity / SelfHop
        │
        ▼
hopCountGate(expected: .leaf)          // 1 → Leaf; ≥ 2 → diagnose (no Branch former)
        │
        ▼
ExprSyntax(inductiveCasePath:…)        // already-drained remainder
        ▼
ExprSyntax (flat Leaf constructor)
```

Worked CasePath row: `#inductiveCaseLeaf(\Root1.Cases.direct)` → walk
`["Cases", "direct"]` → drain `[direct]` → hop-count **1** → `Leaf`.
`#inductiveCaseLeaf(\Root1.Cases.branch.left)` → `[branch, left]` → hop-count 2
→ diagnostic.

Suggested types (names illustrative):

| Plugin type | Backs |
|---|---|
| `InductiveLeafMacro` | `#inductiveLeaf` |
| `InductiveBranchMacro` | `#inductiveBranch` |
| `InductiveWritableLeafMacro` | `#inductiveWritableLeaf` |
| `InductiveWritableBranchMacro` | `#inductiveWritableBranch` |
| `InductiveCaseLeafMacro` | `#inductiveCaseLeaf` |

No `InductiveCaseBranchMacro` (D10). `InductiveMacro` / `InductiveWritableMacro` /
`InductiveCasePathMacro` can become a shared helper taking an expected hop-count, or
thin wrappers. Register the five new types in
[`Sources/OpticsMacros/Plugin.swift`](../../Sources/OpticsMacros/Plugin.swift). Remove the
old three from `providingMacros` when the declarations die (same merge).

`@Lens` continues to call `InductiveKeyPathExprBuildPass` with `isFreestanding: false`
and the **raw** attached component list (uppercase drain inside
`init(inductiveKeyPath:…)`). Do not run the freestanding hop-count gate on `@Lens`.

Diagnostics: extend `InductiveDiagnostic` (or a sibling enum) with
`leafRequiresOneHop` / `branchRequiresTwoOrMoreHops`. Keep existing
`requiresKeyPathLiteral` / `requiresExplicitRootType` / `unsupportedComponent`. Update
messages that still say `#inductive` to name the actual term-former.

### §5 — Call-site shape after the change

```swift
// Leaf — concrete, inferred
let name = #inductiveLeaf(\Blog.name)
let id   = #inductiveLeaf(\Blog.self)          // identity leaf

// Branch — concrete, inferred (spike must prove this)
let display = #inductiveBranch(\Blog.owner.displayName)

// Type-constrained helper (today requires factories)
func readPostField<V>(
    _ path: InductiveKeyPath.Branch<Blog, Post, some InductiveKeyPathElement<Post, V>>,
    from blog: Blog
) -> V { blog[keyPath: path.keyPath] }

readPostField(#inductiveBranch(\Blog.featured.title), from: blog)

// Algebra — protocol-extension ~= applies (lhs is a concrete struct)
let a = #inductiveBranch(\Company.division.region)
let b = #inductiveBranch(\Company.division.region)
_ = a ~= b

// Factories remain the IIFE primitive / explicit-metatype escape
let rare = InductiveKeyPath.branch(Blog.OwnerHop.self, tail: InductiveKeyPath.leaf(Author.DisplayNameHop.self))
```

### Architecture

```mermaid
flowchart TD
    subgraph today [Today]
        KP["#inductive KeyPath → any Induction"]
        CP["#inductive CasePath → any Induction"]
        W["#inductiveWritable → any Induction"]
        KP --> Exist["Compiler type-checks at any Induction<br/>re-expansion dead"]
        CP --> Exist
        Exist --> Fail["Branch params reject any<br/>~= does not apply to lhs any"]
    end

    subgraph proposed [Proposed]
        L["#inductiveLeaf → Leaf&lt;Root, Value&gt;"]
        B["#inductiveBranch → Branch&lt;Root, Next, Tail&gt;"]
        WL["#inductiveWritableLeaf → Leaf"]
        WB["#inductiveWritableBranch → Branch"]
        CL["#inductiveCaseLeaf → Leaf (this plan)"]
        B --> Infer["Unique name → type-directed re-expansion<br/>Next/Tail from IIFE"]
        Infer --> Concrete["Unannotated let is the concrete GADT"]
        Concrete --> OK["Branch params and ~= work"]
        CL --> Prism["2+ hops stay on @Prism / manual Branch"]
    end
```

```mermaid
sequenceDiagram
    participant User
    participant FrontEnd as Swift front-end
    participant Macro as InductiveBranchMacro
    participant IIFE as leaf/branch factories

    User->>FrontEnd: let p = #inductiveBranch(\Blog.owner.displayName)
    FrontEnd->>Macro: expand (unique name, declared Branch)
    Macro->>Macro: parse KeyPath literal
    Macro->>Macro: drop identity hops
    Macro->>Macro: hop-count ≥ 2 or diagnose Leaf
    Macro->>FrontEnd: IIFE returning branch(_H0.self, tail: leaf(_H1.self))
    FrontEnd->>IIFE: type-directed re-expansion
    IIFE-->>User: Branch<Blog, Author, Leaf<Author, String>>
```

---

## API / Interface Changes

### Public macros

| Before | After |
|---|---|
| `#inductive(\Root.a)` → `any InductiveKeyPath.Induction` | `#inductiveLeaf(\Root.a)` → `Leaf<Root, A>` |
| `#inductive(\Root.a.b)` → `any Induction` | `#inductiveBranch(\Root.a.b)` → `Branch<Root, A, Tail>` |
| `#inductiveWritable(\Root.a)` / `(\Root.a.b)` | `#inductiveWritableLeaf` / `#inductiveWritableBranch` |
| `#inductive(\Root.Cases.x)` 1-hop | `#inductiveCaseLeaf` → `InductiveCasePath.Leaf<Root, X>` |
| `#inductive(\Root.Cases.x.y)` multi-hop | **removed.** Use `@Prism` `*Path.value` or manual `Branch` (D10) |

Source-breaking. No compatibility overload. No `@available(*, deprecated)` shim that
returns `any Induction`. In-repo `#inductive` / `#inductiveWritable` **call sites**
rename in the **same PR** that deletes the declarations (PR 1), or `swift build` of
`InductiveKeyPathExamples` / `KeyPathAlgebraExamples` is red.

### Behavioral (expansion-time cut-elim)

Removing the names is not the only break. Expansion-time identity cut-elim **changes
hop-ID sequences** for existing identity-prefixed literals:

| Literal today | Today (IIFE hops) | After this spec |
|---|---|---|
| `#inductive(\Blog.owner.profile.contact.email)` | 4 property hops | `#inductiveBranch` — same 4 hops |
| `#inductive(\Blog.self.owner.profile.contact.email)` | **5** hops (`PathHopID(\Blog.self)` + 4 properties) | `#inductiveBranch` — **4** hops (leading `self` dropped) |
| `#inductive(\Blog.self)` | 1 identity hop | `#inductiveLeaf` — identity Leaf (restore-`self`) |

Comparison-time `HopSequence` cut-elim remains Phase 5+. Hand-built `SelfHop` spines
stay unequal to the cut-elim'd macro spines (Risks). `ExtensionalMatchExamples`
(`emailPath ~= emailPath3`) and `Vision.md` (lines ~563–564, ~887) already print /
claim cut-elim; after this change those **macro-built** samples become true rather
than aspirational.

### Unchanged

- `InductiveKeyPath.leaf(_:)` / `.branch(_:tail:)` and writable twins.
- `@GADT` `Leaf(step:hopID:)` / `Branch(step:hopID:tail:)` (CasePath: `casePath:` /
  `prismWitness:`).
- `@Lens` / `@Prism` / `@Traversal` attached generation.
- `#inductiveTraversal`.
- Algebra operators, `HopSequence`, `PathHopID` interning.

### Doc / example surface

**PR 1 (same merge as deletion):** rewrite every compiling `#inductive(` /
`#inductiveWritable(` call site so the package stays green:

- `Sources/InductiveKeyPathExamples/*` (all live macros; `TypeConstrainedFunctionExamples`
  `Branch<…>` helpers switch from factories to `#inductiveBranch`)
- `Sources/KeyPathAlgebraExamples/{KeyPathAlgebraExamples,OpticAlgebraExamples}.swift`
- `Tests/InductiveMacroTests/MacroExpansionTests.swift`
- `Tests/InductiveMacroTests/CasePathExpansionTests.swift` (name map
  `"inductive": InductiveCasePathMacro.self` → `"inductiveCaseLeaf": InductiveCaseLeafMacro.self`;
  multi-hop snapshots become hop-count diagnostics, not Branch expansions)
- Any 1-hop `#inductive(` in `Sources/InductiveCasePathExamples/*` → `#inductiveCaseLeaf`.
  Multi-hop files stay on `@Prism` / manual `Branch`.

**PR 2 (prose only):** `Vision.md`, `GeneralizedAlgebraicDataTypes.md`,
`EmbeddedGADTSmoke.swift` comments, DocC (`InductiveKeyPath.docc`),
`.claude/skills/swift-macro-expert/SKILL.md`.

The skill today teaches a **wrong** pair (`#inductive` → `AnyInductiveKeyPath`,
`#inductiveWritable` → `AnyInductiveCasePath`) and a “CORRECT” snippet that is
alternative A5 (rejected wrapper type). PR 2 must replace that example with
`#inductiveLeaf` / `#inductiveBranch` → `Leaf` / `Branch`. Do not treat the skill
as a precedent for `Any*` wrappers.

---

## Data Model Changes

No GADT schema change: `Leaf` / `Branch` / `Signature` / `Induction` / `hopID`
storage stay the same. Macro-built **values** of identity-prefixed literals change
their `components` length (behavioral table): a leading `\.self` hop is no longer
emitted. No migration of stored values (paths are compile-time values).

---

## Alternatives Considered

### A1 — Keep `#inductive`, drop the CasePath overload only

**Idea:** One `#inductive` remains; re-expansion might revive; CasePath gets
`#inductiveCase*`.

**Trade-off:** Writable is already uniquely named and *still* returns `any Induction`,
so uniqueness alone is insufficient — the declared result must be concrete. A single
`#inductive` cannot declare both `Leaf<Root, Value>` and `Branch<Root, Next, Tail>`.
Hop-count split is required regardless. Rejected.

### A2 — One `#inductive` with a concrete opaque / generic result

**Idea:** `-> some Induction` or omit the result type and let the IIFE speak.

**Trade-off:** Already tested. `some Protocol` is illegal on freestanding macros.
Omitting the result types the call as `()`. Rejected.

### A3 — Deprecate `#inductive` for one minor, then remove

**Idea:** `@available(*, deprecated)` overlay returning `any Induction` while new names
ship.

**Trade-off:** Keeps the overloaded name and the existential former — the two bugs —
through a release. Conversation default is remove. A deprecation window is only
justified if downstream SPM clients are known; this package is still pre-1.0 in
practice but tags semver honestly. **Closed (user, 2026-08-12): remove in the same land.**

### A4 — Keep factories as the documented user API

**Idea:** Phase 4 land is the product; stop using freestanding macros for values.

**Trade-off:** Users must declare `DependentHop` metatypes (`Blog.OwnerHop`) for every
property. That is the `@Lens` token world the 2026-08-11 spec removed for freestanding
KeyPath. Macros exist so a key-path literal is the API. Rejected as the primary
surface; factories stay as the IIFE primitive.

### A5 — Type-erased wrapper type instead of `any Induction`

**Idea:** `struct AnyInductiveKeyPath<Root, Value>` as the declared result.

**Trade-off:** Restores a named concrete type (re-expansion possible) but reintroduces
a heap/box or a non-GADT wrapper and still cannot feed `Branch<Blog, Post, …>`.
Opposite of the zero-heap / concrete-spine goal. Rejected. The
`swift-macro-expert` “CORRECT” snippet still shows `AnyInductiveKeyPath` — that is
this alternative, not a house pattern. Fix the skill in PR 2.

### A6 — CasePath `#inductiveCaseBranch` on the current token expander vs Leaf-only

**Idea (rejected for this plan):** Ship `#inductiveCaseBranch` with a concrete
`Branch<Root, Next, Tail>` result while keeping
`ExprSyntax(inductiveCasePath:components:)` (flat constructors, first hop
`Root.XxxHop`, later hops bare `LeftHop`).

**Trade-off:** Unique name + concrete result fixes `any Induction` and *might*
infer `Next`/`Tail`, but the expansion still does not type-check at a normal call
site: later `PathHopID(LeftHop.self)` tokens are not in scope
(`CasePathExpansionTests` two-hop snapshot; `DeepPathExamples.swift` already
documents this). CasePath hop IDs are `PathHopID(XxxHop.self)`, not
`DependentHop` key-path interning (2026-08-11 spec: CasePath has no intern
table). An IIFE / token-free rewrite would be a **second** fail-the-design
spike, distinct from KeyPath `Next`/`Tail` inference, and would retract the
IIFE non-goal.

**Chosen:** **Leaf-only this plan** (D10). Ship `#inductiveCaseLeaf` (first hop
is already `Root.XxxHop`). Delete CasePath `#inductive` in the same merge as
KeyPath `#inductive`. Multi-hop stays on `@Prism` / manual `Branch`. A future
plan may retract the IIFE non-goal and spike token-free CasePath Branch.

---

## Security & Privacy Considerations

This is a compile-time Swift library. There is no auth, no network, no user data.

| Concern | Treatment |
|---|---|
| New unsafety | None. IIFE hop structs keep the existing `nonisolated(unsafe) static let value` + `@unchecked Sendable` pattern in `DeclSyntax.init(dependentHopStruct:…)` — same as today's `#inductive` expansion. Do not add new `nonisolated(unsafe)` or `@unchecked Sendable` beyond that hop IIFE. |
| Existential / heap | Removing `any Induction` *reduces* boxing. Embedded comments in `EmbeddedGADTSmoke.swift` that blame `#inductive`'s `any` return become stale in the right direction. |
| Zero-heap / Embedded | Emitted spine is unchanged (stack `Leaf`/`Branch`). No new `Array` / `String` / class existential. |
| Macro expansion injection | Still requires a key-path / case-path *literal*; same parse diagnostics. |

---

## Observability

No product metrics or logs.

| Signal | Mechanism |
|---|---|
| Expansion correctness | MacroTesting `assertMacro` in `MacroExpansionTests.swift` / `CasePathExpansionTests.swift`. New snapshots for cut-elim (`\Root.self`, `\Root.self.prop`) and hop-count diagnostics. |
| Inference | Permanent **compile** test — not `assertMacro`. See PR 0 / §2. Snapshot tests do not prove re-expansion. |
| Acceptance | After PR 1: `swift build --target InductiveKeyPathExamples` and `KeyPathAlgebraExamples` plus `swift test --filter InductiveBranchInferenceTests` (name below). `TypeConstrainedFunctionExamples` must call `#inductiveBranch`, not factories. |
| Diagnostics | Stable `MessageID` domain (`InductiveMacro` / sibling) so snapshot diagnostics stay reviewable. |

---

## Rollout Plan

1. **Spike PR** — prove `#inductiveBranch` inference. Can fail the design. Old
   `#inductive` stays so the package still builds. No wholesale example rename.
2. **Declare + cut-elim + delete + rename in-repo call sites** — one merge: new
   KeyPath/Writable formers, `#inductiveCaseLeaf`, hop-count + cut-elim, delete
   **all** old `#inductive` / `#inductiveWritable` (both modules), snapshot tests,
   every compiling example/test call site. No intermediate `master` with a
   CasePath-only `#inductive`.
3. **Prose** — Vision / GADT notes / DocC / `swift-macro-expert` (not required for
   `swift build`).
4. **Land** — this repo's path: PR → review → merge-ready → **maintainer merges**;
   bot tags only via `plan-tag-on-merge.sh`. Never push `master`; never merge from
   the agent.

**Remove vs deprecate:** **remove in the same land** (user, 2026-08-12). No
`@available(*, deprecated)` existential `#inductive` overlay.

**Feature flags:** none (compile-time API).

**Rollback:** revert the PR train. No data migration.

---

## Risks

| Risk | Severity | Mitigation |
|---|---|---|
| `#inductiveBranch` `Next`/`Tail` do not infer from the IIFE | **Critical** — design failure | PR 0 spike; stop if red. Do not ship annotated-only Branch macros. |
| Writable `Next`/`Tail` fail after KeyPath succeeds | High | Ship KeyPath + `#inductiveCaseLeaf`; treat Writable Branch as follow-on — do not silently require annotations. |
| CasePath multi-hop hop tokens out of scope | High (accepted, classified) | **Not** inference. D10: no `#inductiveCaseBranch`. Future IIFE plan is a separate spike. |
| Cut-elim at expand vs still-present identity hops at `~=` | Med | Macro-built `\.self` prefixes drop at emit (behavioral table). Hand-built `SelfHop` spines remain unequal until comparison-time cut-elim (out of scope). |
| Attached `@Lens` accidentally gated | Med | Gate only freestanding entry points; `isFreestanding: false` untouched. |
| Diagnostic / snapshot churn | Low | Re-record via MacroTesting §10.5; do not hand-edit snapshots. |
| Downstream source break | High (accepted) | User chose **patch** (D8). Rewrite in-repo examples in the same plan. |

---

## Key Decisions

| ID | Decision | Rationale |
|---|---|---|
| D1 | Split term-formers by hop-count (`*Leaf` / `*Branch`), not by family alone | One freestanding name cannot declare both `Leaf<Root,Value>` and `Branch<Root,Next,Tail>`. `some Induction` is illegal. |
| D2 | Unique names; never overload `#inductive` | Learning 2026-07-26 / bug `176e874`. Overload kills re-expansion. |
| D3 | Declare **concrete** GADT results, not `any Induction` | Boxing is the declaration. `#inductiveTraversal` is the precedent. |
| D4 | Delete old `#inductive` / `#inductiveWritable`; no existential shim | Conversation default. A leftover `#inductive` (even CasePath-only) keeps the foot-gun name. |
| D5 | Hop-count after **new** expansion-time identity cut-elim | Expander does not cut-elim today (`KeyPathLiteralParsingPass` + IIFE keep `self`). Raw component count lies. `\Root.self` stays a Leaf; `\Root.self.prop` becomes a Leaf. |
| D6 | Factories stay; they are not the example API | IIFE primitive + explicit-metatype escape. `@Lens` unchanged. |
| D7 | PR 0 is an inference spike that may kill the design | `Next`/`Tail` are not on `KeyPath<Root,Value>`. Everyday unannotated `let` is the product. |
| D8 | Release kind is **patch** (user, 2026-08-12) | Source-breaking public removal, but land as patch. Semver-honest alternative was major; user chose patch. |
| D9 | Same future plan owns KeyPath + Writable pairs **and** CasePath Leaf; delete every `#inductive` in one merge | Writable is the same IIFE. CasePath must lose the `#inductive` name when KeyPath does (no CasePath-only trap on `master`). |
| D10 | CasePath this plan is **`#inductiveCaseLeaf` only**. No `#inductiveCaseBranch`. Multi-hop stays on `@Prism` / manual `Branch`. Token-free / IIFE CasePath is a **separate future plan**. | Current expander emits bare later hop tokens (`LeftHop`). That is **unresolved hop token**, not `Next`/`Tail` inference. Retracting the IIFE non-goal is not this plan. |

---

## Open Questions

1. **Writable + CasePath in the first plan, or KeyPath-only?**
   **Closed for this spec:** one plan. PR 0 = KeyPath `#inductiveBranch` inference
   (Writable optional in the spike). PR 1 = KeyPath + Writable formers **and**
   `#inductiveCaseLeaf`, delete **all** old `#inductive` / `#inductiveWritable` in
   that merge, rename every in-repo compiling call site. No CasePath Branch.
   Do not ship KeyPath removal while CasePath still exports `#inductive`.

2. **Release kind: minor vs major?**
   **Closed (user, 2026-08-12): patch.** Plan header `> **Release:** patch`.
   Semver-honest alternative remains major; not selected.

3. **Does `#inductive(\Root.self)` / identity cut-elim happen at expansion or only
   at comparison?**
   **Answered by this spec (tree-verified): neither, today.** Expansion keeps
   `self` components. Comparison keeps `SelfHop` in `components` (Phase 5+).
   This design adds expansion-time cut-elim for hop-count and emit only.

4. **Deprecation window?**
   **Closed (user, 2026-08-12): remove in the same land.** No existential shim.

5. **Should comparison-time cut-elim land in the same plan?** No — out of scope.
   Hand-constructed identity spines stay a later algebra change.

---

## References

- [`Sources/InductiveKeyPath/Macros.swift`](../../Sources/InductiveKeyPath/Macros.swift) — current `#inductive` / `#inductiveWritable`
- [`Sources/InductiveCasePath/Macros.swift`](../../Sources/InductiveCasePath/Macros.swift) — CasePath `#inductive` overload
- [`Sources/InductiveTraversal/Macros.swift`](../../Sources/InductiveTraversal/Macros.swift) — concrete `#inductiveTraversal` precedent
- [`Sources/OpticsMacros/InductiveMacro.swift`](../../Sources/OpticsMacros/InductiveMacro.swift)
- [`Sources/OpticsMacros/InductiveWritableMacro.swift`](../../Sources/OpticsMacros/InductiveWritableMacro.swift)
- [`Sources/OpticsMacros/InductiveCasePathMacro.swift`](../../Sources/OpticsMacros/InductiveCasePathMacro.swift)
- [`Sources/OpticsMacros/Plugin.swift`](../../Sources/OpticsMacros/Plugin.swift)
- [`Sources/GADTMacroPasses/KeyPathLiteralParsingPass.swift`](../../Sources/GADTMacroPasses/KeyPathLiteralParsingPass.swift)
- [`Sources/GADTMacroPasses/InductiveKeyPathExprBuildPass.swift`](../../Sources/GADTMacroPasses/InductiveKeyPathExprBuildPass.swift)
- [`Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift`](../../Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift) — IIFE, `SelfHop` attached drain, `identityKeyPath`
- [`Sources/InductiveCasePathSyntax/ExprSyntax+InductiveCasePath.swift`](../../Sources/InductiveCasePathSyntax/ExprSyntax+InductiveCasePath.swift)
- [`Sources/InductiveKeyPath/InductiveKeyPath.swift`](../../Sources/InductiveKeyPath/InductiveKeyPath.swift) — `leaf` / `branch` factories
- [`Tests/InductiveMacroTests/MacroExpansionTests.swift`](../../Tests/InductiveMacroTests/MacroExpansionTests.swift)
- [`Tests/InductiveMacroTests/CasePathExpansionTests.swift`](../../Tests/InductiveMacroTests/CasePathExpansionTests.swift)
- [`Tests/InductiveKeyPathTests/ExtensionalMatchTests.swift`](../../Tests/InductiveKeyPathTests/ExtensionalMatchTests.swift) — identity hops still in `components`
- [`Sources/InductiveKeyPathExamples/TypeConstrainedFunctionExamples.swift`](../../Sources/InductiveKeyPathExamples/TypeConstrainedFunctionExamples.swift)
- [`Sources/InductiveKeyPathExamples/Models+HopTokens.swift`](../../Sources/InductiveKeyPathExamples/Models+HopTokens.swift)
- [`Sources/InductiveCasePathExamples/DeepPathExamples.swift`](../../Sources/InductiveCasePathExamples/DeepPathExamples.swift) — why multi-hop `#inductive` cannot resolve hop tokens
- [`docs/specs/2026-08-11-keyed-hop-identity-metatype-factories.md`](2026-08-11-keyed-hop-identity-metatype-factories.md)
- `.claude/learnings.md` — 2026-07-26 freestanding overload / re-expansion
- `.claude/skills/swift-macro-expert/SKILL.md` — stale `AnyInductiveKeyPath` “CORRECT” snippet (A5); fix in PR 2
- `Vision.md` — `#inductive` still documented as `any InductiveKeyPathElement`

---

## PR Plan

Incremental, independently reviewable **merges**. First PR may fail the design.
**Hard law:** no merge may delete `#inductive` / `#inductiveWritable` while any
in-repo product still calls those names, and no merge may leave CasePath as the
only `#inductive` exporter.

### PR 0 — Inference spike for `#inductiveBranch`

- **Title:** Spike: prove `#inductiveBranch` infers `Next`/`Tail` from the IIFE
- **Files / components:**
  - Temporary `#inductiveBranch` (and optionally `#inductiveLeaf` /
    `#inductiveWritableBranch`) declarations in
    `Sources/InductiveKeyPath/Macros.swift`
  - Thin plugin wrappers in `Sources/OpticsMacros/` + `Plugin.swift`
  - **Permanent compile test** `Tests/InductiveKeyPathTests/InductiveBranchInferenceTests.swift`
    in the existing `InductiveKeyPathTests` target (depends on `InductiveKeyPath`,
    `KeyPathAlgebra`, `TestFixtures` — **no `Package.swift` change**). `Blog` lives
    only in the examples executable, so the test file declares a **file-local**
    `Blog` / `Author` with `owner: Author` and `displayName: String` — same shape
    as `TypeConstrainedFunctionExamples`, not an import of the example target.
    Not `#if` gated. Not an `assertMacro` snapshot.
- **Dependencies:** none
- **Green definition:** `swift test --filter InductiveBranchInferenceTests` exits 0
  **and runs at least one test**. Swift Testing IDs come from `@Suite` / `@Test`
  names, not file stems. The file **must** wrap tests in
  `@Suite struct InductiveBranchInferenceTests` (or
  `@Suite("InductiveBranchInferenceTests")`). A free `@Test` in
  `InductiveBranchInferenceTests.swift` will not match that filter — the command
  can exit 0 with zero tests run.

  The file must contain, at minimum:

```swift
@Suite
struct InductiveBranchInferenceTests {
    @Test
    func unannotatedBranchInfersAndSatisfiesAuthorConstraint() {
        let p = #inductiveBranch(\Blog.owner.displayName)
        func readAuthorField<V>(
            _ path: InductiveKeyPath.Branch<Blog, Author, some InductiveKeyPathElement<Author, V>>,
            from blog: Blog
        ) -> V { blog[keyPath: path.keyPath] }
        _ = readAuthorField(p, from: Blog(owner: Author(displayName: "x")))
    }
}
```

  Constraint signature copied from
  `Sources/InductiveKeyPathExamples/TypeConstrainedFunctionExamples.swift`
  (`readAuthorField`). Unannotated `let p` is the kill criterion. Optional:
  3-hop `let`, `p ~= q`, Writable sibling. Do **not** put
  `#inductiveCaseBranch(\Root1.Cases.branch.left)` in this file as a pass/fail
  for KeyPath.

- **Changes:** Add uniquely named macros *alongside* old `#inductive` only for
  the spike (exception to D4, spike-only). Do not rename example products. If
  unannotated inference fails, close the plan as blocked and delete the spike
  macros. Do not proceed to PR 1.

### PR 1 — New formers, cut-elim, delete every old name, rename compiling call sites

- **Title:** Replace `#inductive` / `#inductiveWritable` with concrete Leaf/Branch term-formers
- **Files / components:**
  - `Sources/InductiveKeyPath/Macros.swift`
  - `Sources/InductiveCasePath/Macros.swift` (`#inductiveCaseLeaf` only; delete CasePath `#inductive`)
  - `Sources/OpticsMacros/{InductiveMacro,InductiveWritableMacro,InductiveCasePathMacro,Plugin}.swift`
  - `Sources/GADTMacroPasses/` (cut-elim helper + hop-count, or a small new pass)
  - `Tests/InductiveMacroTests/MacroExpansionTests.swift` (re-record + cut-elim / hop-count diagnostics)
  - `Tests/InductiveMacroTests/CasePathExpansionTests.swift` (Leaf snapshots + 2-hop diagnostic)
  - `Tests/InductiveKeyPathTests/InductiveBranchInferenceTests.swift` (keep from PR 0)
  - **Every compiling call site:** `Sources/InductiveKeyPathExamples/*`,
    `Sources/KeyPathAlgebraExamples/{KeyPathAlgebraExamples,OpticAlgebraExamples}.swift`,
    1-hop CasePath example sites if any
- **Dependencies:** PR 0 green
- **Independently mergeable because:** this PR both deletes the old macros **and**
  updates every first-party product that `swift build` compiles
  (`InductiveKeyPathExamples`, `KeyPathAlgebraExamples`, test targets). A green
  `InductiveMacroTests` suite alone is **not** enough.
- **Changes:** Declare `#inductiveLeaf` / `#inductiveBranch` /
  `#inductiveWritableLeaf` / `#inductiveWritableBranch` / `#inductiveCaseLeaf`.
  Gate hop-count after cut-elim. Emit IIFE from the cut-eliminated list.
  Delete KeyPath `#inductive`, `#inductiveWritable`, **and** CasePath
  `#inductive` in this commit/merge. `@Lens` untouched. Multi-hop CasePath
  examples stay on `@Prism` / manual `Branch`.
  `TypeConstrainedFunctionExamples` uses `#inductiveBranch`. One labeled
  factory contrast in `BasicExamples.swift` may remain.

### PR 2 — Prose: Vision, DocC, skill (not required for `swift build`)

- **Title:** Document concrete `#inductiveLeaf` / `#inductiveBranch` (and CasePath Leaf-only)
- **Files / components:**
  `Vision.md`; `GeneralizedAlgebraicDataTypes.md`;
  `Sources/EmbeddedGADTSmoke/EmbeddedGADTSmoke.swift` comments;
  DocC (`Sources/InductiveKeyPath/InductiveKeyPath.docc`);
  `.claude/skills/swift-macro-expert/SKILL.md` (replace `AnyInductiveKeyPath` /
  `AnyInductiveCasePath` with `#inductiveLeaf` → `Leaf`, `#inductiveBranch` →
  `Branch`); `CHANGELOG.md` (via the implementing plan's phase, not this spec).
- **Dependencies:** PR 1
- **Changes:** Prose that still says `#inductive` returns `any …Element`. Do not
  re-open D10. This PR is independently mergeable after PR 1 because it does not
  affect compilation.

### PR 3 — Plan-final land prep

- **Title:** Land-prep for concrete inductive term-formers
- **Files / components:** plan projection / CHANGELOG phase entry (when a plan
  exists); no further API shape changes.
- **Dependencies:** PR 1–2
- **Changes:** Standard land path — merge-ready PR, maintainer merge, bot tag.
  Release kind stamped at land: **patch** (D8).
