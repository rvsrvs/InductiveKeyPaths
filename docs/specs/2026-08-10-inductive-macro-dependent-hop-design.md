# Design: `#inductive` Macro — Type-Checker-Driven Hop Resolution

**Date:** 2026-08-10  
**Status:** Verified — ready for plan-create

> **Status:** Implemented — plan `2026-08-11-inductive-macro-dependent-hop-rewrite` (Phases 0–5, 2026-08-11)

---

## Problem

`#inductive(\Blog.owner.profile.bio)` fails in practice because the expression builder
(`ExprSyntax(inductiveKeyPath:components:namespace:)`) generates **unqualified** hop names:

```swift
// Current (broken) expansion of #inductive(\Blog.owner.profile.bio):
InductiveKeyPath.Branch(
    step: \Blog.owner, hopID: PathHopID(OwnerHop.self),       // ← not in scope
    tail: InductiveKeyPath.Branch(
        step: \.profile, hopID: PathHopID(ProfileHop.self),   // ← not in scope
        tail: InductiveKeyPath.Leaf(
            step: \.bio, hopID: PathHopID(BioHop.self)        // ← not in scope
        )
    )
)
```

The hop tokens are nested enums on the owning type (`Blog.OwnerHop`, `Author.ProfileHop`).
A freestanding macro has no extension scope to qualify them, and the macro has no type
information to know that the second hop's owner is `Author`.

Manual workaround requires knowing all intermediate types and writing:

```swift
InductiveKeyPath.Branch(step: \Blog.owner, hopID: PathHopID(Blog.OwnerHop.self),
    tail: InductiveKeyPath.Branch(step: \.profile, hopID: PathHopID(Author.ProfileHop.self),
        tail: InductiveKeyPath.Leaf(step: \.bio, hopID: PathHopID(AuthorProfile.BioHop.self))))
```

---

## Core Technique (All Three Properties Experimentally Verified)

### 1. `DependentHop` protocol

A conforming struct exposes the `KeyPath`'s `Value` type as an associated type:

```swift
protocol DependentHop<Root, Value> {
    associatedtype Root
    associatedtype Value
    static var value: KeyPath<Root, Value> { get }
}
```

### 2. `_` wildcard anchors `Root`, lets compiler infer `Value`

```swift
struct _H0: DependentHop { static let value: KeyPath<Blog, _> = \Blog.owner }
// _H0.Value == Author  (inferred by compiler)
```

Without the explicit `KeyPath<Blog, _>` annotation, Swift cannot perform two-step
inference (infer property type from literal AND match against protocol requirement).
With `_`, `Root` is explicit and `Value` is inferred.

### 3. Associated-type chaining threads intermediate types without naming them

```swift
struct _H1: DependentHop { static let value: KeyPath<_H0.Value, _> = \_H0.Value.profile }
// _H0.Value resolves to Author, so this is KeyPath<Author, AuthorProfile>
// _H1.Value == AuthorProfile
```

And **critically**, `_H0.Value.ProfileHop.self` resolves to `Author.ProfileHop.self`:

- Same `ObjectIdentifier` as any path built by hand with `Author.ProfileHop`
- Cross-path comparison in `HopSequence.isPrefixOf` works correctly
- The macro only needs the property name `profile` → applies naming convention `ProfileHop`

---

## Full Expansion Pattern

`#inductive(\Blog.owner.profile.bio)` expands to:

```swift
{
    struct _H0: DependentHop, @unchecked Sendable {
        nonisolated(unsafe) static let value: KeyPath<Blog, _> = \Blog.owner
    }
    struct _H1: DependentHop, @unchecked Sendable {
        nonisolated(unsafe) static let value: KeyPath<_H0.Value, _> = \_H0.Value.profile
    }
    struct _H2: DependentHop, @unchecked Sendable {
        nonisolated(unsafe) static let value: KeyPath<_H1.Value, _> = \_H1.Value.bio
    }
    return InductiveKeyPath.Branch(
        step: _H0.value,
        hopID: PathHopID(Blog.OwnerHop.self),
        tail: InductiveKeyPath.Branch(
            step: _H1.value,
            hopID: PathHopID(_H0.Value.ProfileHop.self),
            tail: InductiveKeyPath.Leaf(
                step: _H2.value,
                hopID: PathHopID(_H1.Value.BioHop.self)
            )
        )
    )
}()
```

**Local structs live in the IIFE closure** → no module-scope name conflicts when two
`#inductive` calls share a path prefix (e.g. `\Blog.owner.profile.bio` and
`\Blog.owner.profile.contact` both emit `_H0`, `_H1` — no collision).

**Hop ID derivation rules (macro-only syntax knowledge required):**

| Position | Step expression | Hop ID expression |
|---|---|---|
| i = 0 | `\{Root}.{prop[0]}` | `PathHopID({Root}.{Cap(prop[0])}Hop.self)` |
| i > 0 | `\_H{i-1}.Value.{prop[i]}` | `PathHopID(_H{i-1}.Value.{Cap(prop[i])}Hop.self)` |

Single-hop (`#inductive(\Blog.name)`):

```swift
{ struct _H0: DependentHop, @unchecked Sendable {
      nonisolated(unsafe) static let value: KeyPath<Blog, _> = \Blog.name
  }
  return InductiveKeyPath.Leaf(step: _H0.value, hopID: PathHopID(Blog.NameHop.self))
}()
```

---

## Changes Required — Full Inventory

### Phase A — `TypeFamilies`: Add `DependentHop` protocol

**New file:** `Sources/TypeFamilies/DependentHop.swift`

```swift
/// Protocol enabling type-checker-driven hop chaining in macro expansions.
/// 
/// Conforming local structs expose the KeyPath's `Value` as an associated type,
/// letting subsequent hops reference `_Hn.Value.XxxHop` without naming the intermediate type.
public protocol DependentHop<Root, Value> {
    associatedtype Root
    associatedtype Value
    static var value: KeyPath<Root, Value> { get }
}

/// WritableKeyPath variant — used by `#inductiveWritable` / `InductiveWritableKeyPath` expansions.
public protocol DependentWritableHop<Root, Value> {
    associatedtype Root
    associatedtype Value
    static var value: WritableKeyPath<Root, Value> { get }
}
```

No other TypeFamilies changes. `DependentHop` is not for user code — it's a macro-expansion
implementation detail. Its `public` visibility is required because the macro expansion site
is a different module.

**Testing:** Unit test that `_H0.Value` resolves correctly via associated type inference
(this is what `DependentTypeExperiment.swift` already demonstrates).

---

### Phase B — `InductiveKeyPathSyntax`: Rewrite expression builder

**File:** `Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift`

The public entry point `ExprSyntax(inductiveKeyPath:components:namespace:)` currently
returns a pure expression (nested `Branch`/`Leaf` calls). It must be replaced by an
entry point that returns a `ClosureExprSyntax` IIFE containing:

1. `N` `StructDeclSyntax` items (one per hop, `_H0`…`_H{N-1}`)
2. A `ReturnStmtSyntax` wrapping the nested `Branch`/`Leaf` expression

**New SwiftSyntax helpers to add:**

```swift
// Internal: builds one DependentHop struct declaration
// struct _H{index}: DependentHop, @unchecked Sendable {
//     nonisolated(unsafe) static let value: KeyPath<{rootTypeExpr}, _> = \{rootTypeExpr}.{prop}
// }
// For index > 0, rootTypeExpr is "_H{index-1}.Value"
private func dependentHopStructDecl(index: Int, rootTypeExpr: String, prop: String) -> DeclSyntax

// Internal: hop ID expr for first hop: PathHopID({Root}.{XxxHop}.self)
private func firstHopIDExpr(root: String, prop: String) -> ExprSyntax

// Internal: hop ID expr for subsequent hops: PathHopID(_H{i-1}.Value.{XxxHop}.self)  
private func chainedHopIDExpr(prevIndex: Int, prop: String) -> ExprSyntax

// Internal: step expr for first hop: _H0.value (was: \Root.prop)
// Internal: step expr for subsequent hops: _H{i}.value (was: \.prop)
private func hopStepExpr(index: Int) -> ExprSyntax

// Public: new entry point — returns an IIFE ExprSyntax
public init(inductiveKeyPathIIFE root: String, components: [String], namespace: String)
```

**Removal:** The old `inductiveKeyPathLeaf(anchor:hopTypeName:)` and
`inductiveKeyPathBranch(head:headHopTypeName:tail:)` internal helpers change
to accept pre-built `_H{i}.value` step expressions and pre-built hop ID expressions,
rather than deriving them from a hop type name string.

**The `hopIDExpr(hopTypeName:)` public helper** remains (still used by `@Lens`/`@Prism`
attached macro expansions that emit their own hop IDs). The freestanding macro path stops
using it.

**The `hopTypeNames(root:components:)` static function** is no longer needed for
freestanding `#inductive` — deprecate or remove (check all callers).

---

### Phase C — `InductiveWritableKeyPath`: Same pattern, writable variant

**File:** `Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift` (same file
or a parallel `ExprSyntax+InductiveWritableKeyPath.swift`)

`#inductiveWritable` uses `InductiveWritableKeyPathExprBuildPass` (or equivalent).
The IIFE pattern applies identically, substituting:

- `DependentWritableHop` for `DependentHop`
- `WritableKeyPath<{Root}, _>` for `KeyPath<{Root}, _>`
- `InductiveWritableKeyPath` namespace

Hop IDs are shared with `InductiveKeyPath` — same token types, same `ObjectIdentifier`s.
Cross-family `isSuperpath` between a writable and a read-only path works because the
hop tokens are the same.

---

### Phase D — Macro expansion tests: update expected strings

**File:** `Tests/InductiveMacroTests/KeyPathExpansionTests.swift`

The snapshot tests using `swift-macro-testing` `assertMacroExpansion` will see the new
IIFE form. Each test case needs its `expandedSource:` updated to the closure form.

**Before (example):**

```swift
assertMacroExpansion(
    "#inductive(\\Blog.owner)",
    expandedSource: """
    InductiveKeyPath.Branch(step: \\Blog.owner, hopID: PathHopID(OwnerHop.self), ...)
    """,
    macros: testMacros
)
```

**After:**

```swift
assertMacroExpansion(
    "#inductive(\\Blog.owner)",
    expandedSource: """
    {
        struct _H0: DependentHop, @unchecked Sendable {
            nonisolated(unsafe) static let value: KeyPath<Blog, _> = \\Blog.owner
        }
        return InductiveKeyPath.Leaf(step: _H0.value, hopID: PathHopID(Blog.OwnerHop.self))
    }()
    """,
    macros: testMacros
)
```

All existing `KeyPathExpansionTests` cases must be re-recorded. Use
`record: true` / `MacroTesting` re-record mode (§10.5 of the CLAUDE.md macro section).

---

### Phase E — `InductiveCasePath`: Composition of `@Prism`-generated leaves

`InductiveCasePath` is structurally different from `InductiveKeyPath`:

- `CasePath<Root, Value>` is not a `KeyPath` subtype — cannot use `DependentHop`
- Each `Leaf`/`Branch` carries a `prismWitness: AnyPrismWitness<Root, Next>` that
  `@Prism` synthesises and stores in the `{CaseName}Path.value` static property

**Design for `#inductive` on case paths** (separate from key path approach):

`@Prism` already generates complete `InductiveCasePath.Leaf` values as:

```swift
// Generated by @Prism on HttpOutcome:
extension HttpOutcome {
    enum SuccessHop {}
    enum SuccessPath: DependentTypes {
        static let value = InductiveCasePath.Leaf(
            casePath: ..., hopID: PathHopID(SuccessHop.self), prismWitness: ...
        )
    }
}
```

Multi-hop case path `#inductive(\HttpOutcome.success.data)` can be built by composing
the pre-built leaves:

```swift
// Generated by #inductive(\HttpOutcome.success.data):
HttpOutcome.SuccessPath.value.appending(SuccessResult.DataPath.value)
```

This requires:

- An `appending(_:)` method on `InductiveCasePath.Leaf` / the `Induction` protocol
  that creates a `Branch` from a leaf and a tail
- OR a `Branch` factory that accepts two pre-built GADT values

**Precondition:** `@Prism` must exist on both intermediate types — the macro can check
syntactically that both `{Root}.{Cap(prop)}Path` and the chained value's `{Cap(next_prop)}Path`
are referenced but cannot verify they exist at expansion time.

**This phase is a stretch goal.** The primary value (KeyPath + WritableKeyPath) does not
depend on it. CasePath expansion via GADT composition (`appending`) is a separate design
that warrants its own plan.

---

### Phase F — `InductiveTraversal`: Prerequisite — add `hopID` to `Signature`

Currently `InductiveTraversal.Signature` has no `hopID`:

```swift
case leaf(step: WritableKeyPath<Root, [Value]>)
case branch(step: WritableKeyPath<Root, Next>, tail: Inductive<Next, Value>)
```

Without `hopID`, traversal paths can't participate in `HopSequence.isPrefixOf` comparisons
with key paths or case paths.

**To enable the `DependentWritableHop` expansion pattern for traversals:**

Step F.1 — Add `hopID: PathHopID` to both `InductiveTraversal.Signature` cases (regenerates
`@GADT` output — existing construction sites break and must be updated).

Step F.2 — Update all `InductiveTraversal.Branch`/`Leaf` call sites in examples and tests.

Step F.3 — Apply the `DependentWritableHop` IIFE pattern to `#inductiveTraversal` (if it exists)
or whichever macro builds traversal paths.

**This phase is a stretch goal** and should be a separate plan item or a follow-on plan.

---

## Invariants That Do Not Change

- `PathHopID` remains `ObjectIdentifier` — no semantic change to the algebra
- Hop tokens (`Blog.OwnerHop`, `Author.ProfileHop`, etc.) remain module-scope empty enums
  generated by `@Lens`/`@Prism` (or hand-declared during the transition)
- Cross-family comparison (`isSuperpath` between `InductiveKeyPath` and `InductiveCasePath`)
  continues to work because tokens are shared
- `SelfHop` identity paths are unaffected — `#inductive(\Blog.self)` still maps to
  `PathHopID(SelfHop.self)` directly

---

## Risks and Mitigations

| Risk | Mitigation |
|---|---|
| `ClosureExprSyntax` with `StructDeclSyntax` inside — untested in this macro plugin | Experimentally verified in Xcode (`DependentTypeExperiment.swift:runLocalTypeExperiment`): local structs in closures compile clean with Swift 5.9+ |
| `nonisolated(unsafe)` requires Swift 5.10+ | Package min target is Swift 6 (`Package.swift` treats warnings as errors); no compatibility shim needed |
| MacroTesting re-record noise | Use `record: true` run; diff carefully to confirm new expansions are correct |
| `hopTypeNames()` has callers outside `ExprSyntax+InductiveKeyPath.swift` | Audit before removal — if called by `@Lens`/`@Prism` attached macro for peer generation, keep but rename to `attachedMacroHopTypeNames()` to distinguish |
| CasePath composition via `appending()` — no such API today | Phase E deferred; note gap in design without blocking Phases A–D |

---

## Files Touched — Summary

| File | Change |
|---|---|
| `Sources/TypeFamilies/DependentHop.swift` | **New** — `DependentHop`, `DependentWritableHop` |
| `Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift` | **Rewrite** — IIFE builder, new struct-decl helpers |
| `Sources/OpticsMacros/InductiveMacro.swift` | **Minimal** — switch to new IIFE entry point |
| `Sources/OpticsMacros/InductiveWritableMacro.swift` (if exists) | **Minimal** — same |
| `Tests/InductiveMacroTests/KeyPathExpansionTests.swift` | **Re-record** all snapshot expectations |
| `Sources/InductiveKeyPathExamples/DependentTypeExperiment.swift` | **Cleanup** — remove scaffolding, keep verified examples as documentation |
| `Sources/InductiveKeyPathExamples/BasicExamples.swift` | **Add** — `#inductive`-based constructions alongside manual ones to illustrate the improvement |

---

## Out of Scope

- `@Lens`/`@Prism` generating hop tokens from attached macro (tracked separately)
- CasePath `appending()` API and `#inductive` for case paths (Phase E — separate plan)
- `InductiveTraversal` `hopID` addition (Phase F — separate plan)
- Runtime reflection as an alternative identity mechanism
