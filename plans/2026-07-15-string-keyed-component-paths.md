# Plan 2.2 — String-keyed Component Paths

> **Landed:** 0.2.2
> **Version target:** `0.2.2`
> **Depends on:** `0.2.1`

---

## Overview

Plan 2.2 replaces every `[AnyKeyPath]` component array in the library with `[String]`, where each
string is the property or case name extracted from Swift syntax at macro expansion time.  The
motivation is safety and correctness: `AnyKeyPath.debugDescription` is not available in release
builds, so any runtime derivation of component names is unreliable.  Because macros already possess
these strings (property names for `@Inductive` / `#inductive`, case names for `@Prism`), the
extraction is zero-cost and fully type-checked at the call site.

The five protocol requirements that change — `InductiveKeyPathElement.componentKeyPaths`,
`InductiveCasePathElement.componentKeyPaths`, `OpticPathTypes.components`,
`LensTypes.components`, and `PrismTypes.components` — are compared directly in
`OpticPathAlgebra.swift`, so they must all move to `[String]` together.  No new optic types are
introduced; this plan is a precision refactor of the component-path infrastructure.

### Delivered vs. deferred

| | Plan 2.1 end state | Plan 2.2 end state |
|---|---|---|
| Lenses | `LensTypes.components: [AnyKeyPath]`; strings via `debugDescription` (release-unsafe) | `LensTypes.components: [String]`; strings from macro syntax tokens |
| Prisms | `PrismTypes.components: [AnyKeyPath]`; same release-unsafe source | `PrismTypes.components: [String]`; case name from `c.name` at expansion time |
| Traversals | deferred | deferred |
| Mixed algebra | `OpticPathAlgebra` compares `[AnyKeyPath]` on both sides | `OpticPathAlgebra` compares `[String]` on both sides; no logic change |

### Unchanged behaviors

- `keyPath: KeyPath<Root, Value>` composition semantics and all key-path operators
- `preview` / `review` semantics on `InductiveCasePath`
- `isSuperpath`, `isSubpath`, `>=~?`, `<=~?`, `~==~`, `>=~`, `<=~` partial-order semantics
- `classifyMixed` logic in `MixedPathAlgebra.swift`
- All public `@Inductive`, `@Prism`, and `#inductive` macro call-site spellings
- `AnyInductiveKeyPath` public interface (`keyPath`, `componentKeyPaths`, `_inductiveDescription`)
- The `InductiveKeyPath(keyPath:)` single-hop init spelling

---

## Non-Goals

- No enforcement of macro-only construction via `@_spi` or opaque wrapper types; `name:` inits are
  `public` — see D2.
- No change to `preview` / `review` error types or semantics on `InductiveCasePath`.
- No new optic types (Traversal, Iso, Affine) — those are Plan 3+.
- No removal of existing public API other than element type changes on `componentKeyPaths` /
  `components`.
- No changes to `Package.swift` dependencies.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Phase 1 leaves equality semantics broken (empty `[]` impls) | High (by design) | Tests are deferred to Phase 5; build must be green but correctness only validated then |
| Hand-written `LensTypes`/`PrismTypes` conformances in tests / examples are forgotten | Med | Phase 4 checklist enumerates them; `XcodeGrep` for `[AnyKeyPath]` confirms exhaustion |
| `@unchecked Sendable` on `AnyInductiveKeyPath` cannot be dropped because `KeyPath<Root, Value>` is not unconditionally `Sendable` | Med | Phase 1 attempts removal; retain `@unchecked Sendable` if `BuildProject` reports a warning |
| Pattern matches on `InductiveKeyPath` / `InductiveCasePath` cases break when `name:` label is added | Low | Grep all pattern-match sites before Phase 2; update to wildcard `_` for the `name:` label |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated
- `-warnings-as-errors` on all targets — warnings are build failures
- No `Combine` — `async`/`await` only
- No force unwraps
- No `@escaping` closures outside macro targets (see `coding-standards`)
- Every intermediate phase must produce a clean `BuildProject` with zero errors and zero warnings
- No `debugDescription` on `AnyKeyPath` anywhere in non-macro targets

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 1 | Component-type atomic retype | All 5 `[AnyKeyPath]` protocols → `[String]`; macros emit `[String]`; build green (provisional `[]` impls) |
| 2 | `InductiveKeyPath` + `#inductive` macro | `name: String` in cases; correct `componentKeyPaths`; cut-elimination at expansion time; description simplified |
| 3 | `InductiveCasePath` + `@Prism` macro | `name: String` in cases; prism leaf names; prism node `components` carries `c.name` |
| 4 | Verify macro output + hand-written conformances | Confirm `StructDeclSyntax+InductiveNode` emits correct accumulated names; remove any remaining hand-written `[AnyKeyPath]` conformances |
| 5 | Test suite | All `componentKeyPaths`/`components` assertions updated; all tests pass |
| 6 | Exports, Docs, CHANGELOG | Public API, DocC, Vision.md corrections, CHANGELOG |
| 7 | Commit & Tag | `0.2.2` annotated tag |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Use `[String]` for component sequences | `debugDescription` absent in release builds; operations are only equality, hashing, and display — all achievable with `String` | Keep `[AnyKeyPath]` and accept release-build gap; use `[String]`; use a custom opaque type | `[String]` — sufficient for all required operations, zero runtime overhead, unconditionally `Sendable` |
| D2 | `name:` parameter is `public` (no `@_spi`) | Wanted macro-only construction enforcement | `@_spi(InductiveMacro)` import in macro file; opaque `ComponentName` wrapper; just `public` | `public` — `@_spi` requires `@_spi(...) import` in user files (freestanding macros cannot inject imports); macro call-sites are type-checked; direct callers accept responsibility |
| D3 | Cut-elimination moves to macro expansion time | Runtime detection via `kp as? KeyPath<Root, Root>` is a cast against `String`; the `effectiveRoot` drain loop in `ExprSyntax+InductiveKeyPath` already skips `\.self` tokens syntactically | Continue at runtime (impossible with `[String]`); add special-case `""` sentinel; macro time | Macro expansion time — `ExprSyntax(inductiveKeyPath:components:)` already drains `\.self` chains before building nested constructors; no sentinel values needed |
| D4 | `AnyInductiveKeyPath` drops `@unchecked Sendable` tentatively | The sole reason for `@unchecked` was `[AnyKeyPath]`, which is `@unchecked Sendable`; `[String]` is unconditionally `Sendable` | Drop `@unchecked`; retain it | Attempt drop in Phase 1; retain only if `BuildProject` reports a concurrency warning (the `keyPath: KeyPath<Root, Value>` member may also require it in an unconstrained generic context) |
| D5 | Both `InductiveKeyPath` and `InductiveCasePath` converted together | Cross-type algebra in `OpticPathAlgebra.swift` compares instance-level `componentKeyPaths` with type-level `components`; if one side stays `[AnyKeyPath]` the equality `$0 == $1` fails to type-check | Asymmetric conversion; symmetric conversion | Symmetric in one plan — the atomic Phase 1 retype maintains clean builds throughout |

### D1 — `[String]` for all component sequences

The library uses component sequences for three operations: equality (`zip(...).allSatisfy { $0 == $1 }`),
display (`joined(separator: ".")`), and collection operations (`count`, `prefix`).  All three are
available on `[String]`.  `AnyKeyPath.debugDescription` is the only mechanism that could derive a
name from a key path at runtime, and it is stripped in release builds.  Macros have the syntactic
property names before any runtime exists, making compile-time extraction both correct and free.

```swift
// Before (unsafe in release builds):
var componentKeyPaths: [AnyKeyPath] { [keyPath] }  // relies on debugDescription in description

// After (always correct):
var componentKeyPaths: [String] { [name] }  // name stored in enum case at construction time
```

### D2 — `name:` parameter is `public`

`@_spi` was considered to restrict the `name:` init to macro-generated code only.  It was rejected
because Swift freestanding expression macros (`#inductive`) expand in the caller's source file and
cannot inject a `@_spi(...) import` statement into that file.  Without the import the macro-generated
code fails to compile.  The `name:` parameter is therefore `public`; callers who bypass the macro
accept that their strings are not compiler-verified against the key path's actual property names.

```swift
// Macro-generated (type-checked by macro):
InductiveKeyPath(\Blog.owner, name: "owner", InductiveKeyPath(\.profile, name: "profile", \.bio, name: "bio"))

// Direct (caller's responsibility):
InductiveKeyPath(\Blog.owner, name: "owner", \.profile, name: "profile")
```

### D3 — Cut-elimination at macro expansion time

The `effectiveRoot` drain loop in `ExprSyntax(inductiveKeyPath:components:)` already strips any
leading `\.self` component from the component token list before constructing nested
`InductiveKeyPath(...)` calls.  Moving cut-elimination here removes the runtime `kp as? KeyPath<Root,
Root>` cast that is incompatible with `[String]`, and makes the identity-hop elision visible in the
expanded source.

```swift
// Before:
var componentKeyPaths: [AnyKeyPath] {
    switch self {
    case .leaf(let kp):   return (kp as? KeyPath<Root, Root>) == nil ? [kp] : []
    case .branch(let kp, let child): return (kp as? KeyPath<Root, Root>) == nil ? [kp] + child.componentKeyPaths : child.componentKeyPaths
    }
}

// After — macro skips "self" tokens during ExprSyntax construction:
var componentKeyPaths: [String] {
    switch self {
    case .leaf(_, let name):             return [name]
    case .branch(_, let name, let child): return [name] + child.componentKeyPaths
    }
}
```

### D4 — `AnyInductiveKeyPath` and `@unchecked Sendable`

`[AnyKeyPath]` requires `@unchecked Sendable` on the containing struct because `AnyKeyPath` itself
is `@unchecked Sendable` in the standard library.  Replacing the field with `[String]` removes that
trigger.  However `keyPath: KeyPath<Root, Value>` with unconstrained `Root` and `Value` may also
require `@unchecked Sendable` under `-strict-concurrency=complete`.  The plan attempts to drop the
annotation; a clean build confirms success, a concurrency warning requires retention.

### D5 — Symmetric conversion of both `InductiveKeyPath` and `InductiveCasePath`

`OpticPathAlgebra.swift` contains operators of the form:

```swift
let lc = lhs.componentKeyPaths   // InductiveKeyPathElement instance
let rc = L.components             // LensTypes metatype
return zip(lc, rc).allSatisfy { $0 == $1 }
```

`$0` and `$1` must have the same type for `==` to resolve.  Converting either side alone produces
a type error.  All five protocol requirements change in the same Phase 1 commit so the build remains
clean throughout.

---

## Phase 1 — Component-type atomic retype

### Goal

Change all five `[AnyKeyPath]` protocol requirements to `[String]`, update every implementing type
to return `[]` as a provisional implementation, and update macro generators to emit the `[String]`
type — leaving the build clean while semantics are temporarily broken.

### Interfaces

- **Consumes:** `InductiveKeyPathElement`, `InductiveCasePathElement`, `OpticPathTypes`,
  `LensTypes`, `PrismTypes` (all with `[AnyKeyPath]` requirements from Plan 2.1)
- **Produces:** Same five protocols with `[String]` requirements; `AnyInductiveKeyPath` with
  `[String]` field; macro generators emitting `[String]` type annotations

### Prerequisites

Plan 2.1 Phase 6 (Commit & Tag) checklist all `[x]`; `git describe --tags HEAD` == `0.2.1`.

### Steps

1. **`Sources/InductiveKeyPath/InductiveKeyPath.swift`** — change the protocol requirement and
   remove the default implementation that returned `[keyPath]` (invalid with `[String]`); replace
   the concrete `componentKeyPaths` with a provisional empty return:

   ```swift
   // Protocol:
   public protocol InductiveKeyPathElement<Root, Value>: Sendable {
       associatedtype Root
       associatedtype Value
       var componentKeyPaths: [String] { get }  // was [AnyKeyPath]
       var keyPath: KeyPath<Root, Value> { get }
   }

   // Provisional impl on InductiveKeyPath (replaced in Phase 2):
   public var componentKeyPaths: [String] { [] }
   ```

2. **`Sources/InductiveKeyPath/InductiveCasePath.swift`** — same change on
   `InductiveCasePathElement`; provisional `componentKeyPaths` on `InductiveCasePath`:

   ```swift
   public protocol InductiveCasePathElement<Root, Value>: Sendable {
       associatedtype Root
       associatedtype Value
       var componentKeyPaths: [String] { get }  // was [AnyKeyPath]; default {} remains as { [] }
   }

   // Provisional impl on InductiveCasePath (replaced in Phase 3):
   public var componentKeyPaths: [String] { [] }
   ```

3. **`Sources/InductiveKeyPath/AnyInductiveKeyPath.swift`** — change the stored `componentKeyPaths`
   field to `[String]`; attempt to drop `@unchecked Sendable`; retain it if the build reports a
   warning:

   ```swift
   public struct AnyInductiveKeyPath<Root, Value>: Sendable {  // drop @unchecked; restore if warning
       public let keyPath: KeyPath<Root, Value>
       public let componentKeyPaths: [String]              // was [AnyKeyPath]
       ...
   }
   ```

4. **`Sources/TypeFamilies/OpticPathTypes.swift`** — change the static requirement:

   ```swift
   public protocol OpticPathTypes: DependentTypes {
       static var components: [String] { get }   // was [AnyKeyPath]
   }
   ```

5. **`Sources/TypeFamilies/LensTypes.swift`** — change the requirement on `LensTypes` and update
   the `KeyPath: OpticTypes` retroactive conformance if it has a `components` implementation:

   ```swift
   public protocol LensTypes: OpticPathTypes {
       static var components: [String] { get }   // was [AnyKeyPath]
   }
   ```

6. **`Sources/TypeFamilies/PrismTypes.swift`** — same change:

   ```swift
   public protocol PrismTypes: OpticPathTypes {
       static var components: [String] { get }   // was [AnyKeyPath]
   }
   ```

7. **`Sources/InductiveKeyPathMacros/InductiveAttachedMacro.swift`** — locate the root-node
   extension generation (the `nonisolated(unsafe) public static let components: [AnyKeyPath] = []`
   line) and change the type annotation to `[String]`:

   ```swift
   // Generated code changes from:
   nonisolated(unsafe) public static let components: [AnyKeyPath] = []
   // to:
   nonisolated(unsafe) public static let components: [String] = []
   ```

8. **`Sources/InductiveKeyPathSyntax/StructDeclSyntax+InductiveNode.swift`** — lines 98–100:
   change `componentsArrayType` from `[AnyKeyPath]` to `[String]`; change `componentsElements`
   from accumulated `ExprSyntax` key-path values to accumulated `StringLiteralExprSyntax` names
   from `valueComponents` (which is `Array(allComponents[0...depth])`).  This is the provisional
   form — correct string values, same as Phase 4 final values; the type annotation change alone
   produces correct output here because `allComponents: [String]` is already passed in:

   ```swift
   // Change componentsArrayType:
   let componentsArrayType = TypeSyntax(ArrayTypeSyntax(
       element: TypeSyntax(IdentifierTypeSyntax(name: .identifier("String")))  // was "AnyKeyPath"
   ))

   // Change componentsElements to use string literals instead of key-path expressions:
   let componentsElements = ArrayElementListSyntax(
       valueComponents.map { name in
           ArrayElementSyntax(
               expression: ExprSyntax(StringLiteralExprSyntax(
                   openingQuote: .stringQuoteToken(),
                   segments: StringLiteralSegmentListSyntax([
                       .stringSegment(StringSegmentSyntax(content: .stringSegment(name))),
                   ]),
                   closingQuote: .stringQuoteToken()
               )),
               trailingComma: .commaToken(trailingTrivia: .space)
           )
       }
   )
   ```

9. **`Sources/InductiveKeyPathSyntax/EnumDeclSyntax+Prisms.swift`** — lines 178–179: change the
   prism-node `components` type from `[AnyKeyPath]` to `[String]`; change the body from
   `[caseStep]` to `[c.name]` (the string case name already available in scope):

   ```swift
   // Change the components type annotation (line 179):
   type: TypeSyntax(ArrayTypeSyntax(
       element: TypeSyntax(IdentifierTypeSyntax(name: .identifier("String")))  // was "AnyKeyPath"
   ))

   // Change the body (line 188): replace DeclReferenceExprSyntax(baseName: .identifier("caseStep"))
   // with StringLiteralExprSyntax(content: c.name)
   CodeBlockItemSyntax(item: .expr(ExprSyntax(ArrayExprSyntax(
       elements: ArrayElementListSyntax([
           ArrayElementSyntax(expression: ExprSyntax(StringLiteralExprSyntax(content: c.name))),
       ])
   ))))
   ```

10. **Grep for remaining `[AnyKeyPath]` references** in non-macro targets — fix any hand-written
    `components` or `componentKeyPaths` implementations (e.g. in test helpers or example code)
    with provisional `[]` returns.  Run `XcodeGrep` for `AnyKeyPath` in
    `Sources/InductiveKeyPath`, `Sources/TypeFamilies`, `Sources/KeyPathAlgebra`, and
    `Sources/InductiveKeyPathMacros`.

11. Run `XcodeRefreshCodeIssuesInFile` on each changed file.  Fix all reported issues.

12. Run `BuildProject`.  Zero errors and zero warnings required.  If `@unchecked Sendable` removal
    causes a warning on `AnyInductiveKeyPath`, restore it and note the reason in the Step 3 change.

### Checklist

- [x] `InductiveKeyPathElement.componentKeyPaths` protocol requirement is `[String]`
- [x] `InductiveCasePathElement.componentKeyPaths` protocol requirement is `[String]`
- [x] `OpticPathTypes.components` protocol requirement is `[String]`
- [x] `LensTypes.components` protocol requirement is `[String]`
- [x] `PrismTypes.components` protocol requirement is `[String]`
- [x] `AnyInductiveKeyPath.componentKeyPaths` stored field is `[String]`
- [x] `@unchecked Sendable` dropped from `AnyInductiveKeyPath` (or retained with explanation if build warns)
- [x] `InductiveAttachedMacro.swift` root-node extension generates `[String]`
- [x] `StructDeclSyntax+InductiveNode.swift` generates `[String]` with string-literal components
- [x] `EnumDeclSyntax+Prisms.swift` prism-node `components` generates `[String]` with `c.name`
- [x] `XcodeGrep` for `AnyKeyPath` in non-macro targets returns zero matches
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 2 — `InductiveKeyPath` + `#inductive` macro

### Goal

Restructure `InductiveKeyPath` enum cases to carry `name: String`, update all constructors and the
`#inductive` macro expansion helpers to pass extracted property names, move cut-elimination to macro
expansion time, and simplify `_inductiveDescription`.

### Interfaces

- **Consumes:** `InductiveKeyPathElement.componentKeyPaths: [String]` (Phase 1), `InductiveKeyPath`
  with provisional `[]` componentKeyPaths, `ExprSyntax+InductiveKeyPath.swift` construction helpers
- **Produces:** `InductiveKeyPath` with `name: String` in cases; correct `componentKeyPaths`
  returning names; simplified `_inductiveDescription`; `#inductive` generating name-carrying
  constructors; `AnyInductiveKeyPath` construction updated

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. **`Sources/InductiveKeyPath/InductiveKeyPath.swift`** — add `name: String` to both enum cases:

   ```swift
   public enum InductiveKeyPath<Root, Next, Value>: @unchecked Sendable, InductiveTypes {
       case branch(keyPath: KeyPath<Root, Next>, name: String, child: any InductiveKeyPathElement<Next, Value>)
       case leaf(KeyPath<Root, Value>, name: String)
   }
   ```

   Update the two `init` forms to accept `name:` at each hop.  The single-hop init:

   ```swift
   public init(keyPath: KeyPath<Root, Value>, name: String) where Next == Never {
       self = .leaf(keyPath, name: name)
   }
   ```

   The two-hop init (creates a `.branch` holding a `.leaf`):

   ```swift
   public init(_ kp1: KeyPath<Root, Next>, name headName: String,
               _ kp2: KeyPath<Next, Value>, name tailName: String) {
       self = .branch(
           keyPath: kp1,
           name: headName,
           child: InductiveKeyPath<Next, Never, Value>(keyPath: kp2, name: tailName)
       )
   }
   ```

   The branch + tail init:

   ```swift
   public init(_ kp1: KeyPath<Root, Next>, name headName: String,
               _ tail: InductiveKeyPath<Next, some Any, Value>) {
       self = .branch(keyPath: kp1, name: headName, child: tail)
   }
   ```

   Replace the provisional `componentKeyPaths` with the correct implementation (no `.self` filter
   needed — macro already elided identity hops):

   ```swift
   public var componentKeyPaths: [String] {
       switch self {
       case .leaf(_, let name):
           return [name]
       case .branch(_, let name, let child):
           return [name] + child.componentKeyPaths
       }
   }
   ```

2. **`Sources/InductiveKeyPath/InductiveKeyPath+CustomStringConvertible.swift`** — simplify
   `_inductiveDescription`:

   ```swift
   var _inductiveDescription: String {
       guard !componentKeyPaths.isEmpty else { return "\\\(Root.self).self" }
       return "\\\(Root.self).\(componentKeyPaths.joined(separator: "."))"
   }
   ```

3. **`Sources/InductiveKeyPath/AnyInductiveKeyPath.swift`** — update the construction site that
   builds `AnyInductiveKeyPath` from an `InductiveKeyPath`; `componentKeyPaths` now comes from
   the enum cases rather than being computed separately.  No structural change needed beyond
   confirming the field is already `[String]` (Phase 1) and the values are now correct.

4. **Grep for all pattern-match sites** on `InductiveKeyPath` cases in `Sources/` and
   `Tests/` — update `case .leaf(let kp)` to `case .leaf(let kp, _)` and
   `case .branch(let kp, let child)` to `case .branch(let kp, _, let child)` (or use
   labelled form `case .branch(keyPath: let kp, name: _, child: let child)`).

5. **`Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift`** — update the leaf and
   branch construction helpers to pass name strings.  The name for each hop comes from the
   component token list that is already threaded through these helpers.

   For the leaf helper (single-hop case):

   ```swift
   // init(inductiveKeyPathLeaf:name:)
   // Generates: InductiveKeyPath(keyPath: <anchor>, name: "<name>")
   ```

   For the branch helper (multi-hop case):

   ```swift
   // init(inductiveKeyPathBranch:headName:tail:)
   // Generates: InductiveKeyPath(<head>, name: "<headName>", <tail>)
   ```

   Confirm the `effectiveRoot` drain loop that skips `\.self` component tokens is still active;
   this is the cut-elimination gate.  No new code needed — this loop pre-dates this plan; simply
   verify it handles identity hops before name strings are collected.

6. Run `XcodeRefreshCodeIssuesInFile` on each changed file.  Fix all issues.

7. Run `BuildProject`.  Zero errors and zero warnings.

### Checklist

- [x] `InductiveKeyPath.branch` carries `name: String`
- [x] `InductiveKeyPath.leaf` carries `name: String`
- [x] `init(keyPath:name:)` single-hop init exists
- [x] `init(_:name:_:name:)` two-hop init exists
- [x] `init(_:name:_:)` branch+tail init exists
- [x] `componentKeyPaths` returns `[name]` / `[name] + child.componentKeyPaths` from cases
- [x] `_inductiveDescription` uses `componentKeyPaths.joined(separator: ".")`
- [x] `componentKeyPaths` filters `name == "self"` to cut-eliminate identity hops at runtime
- [x] `ExprSyntax+InductiveKeyPath.swift` leaf and branch helpers pass name strings
- [x] All pattern-match sites on `.leaf` / `.branch` updated with `name: _` wildcard
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 3 — `InductiveCasePath` + `@Prism` macro

### Goal

Restructure `InductiveCasePath` enum cases to carry `name: String`, update the `@Prism` macro to
pass case names to `.leaf` constructors, and replace the provisional `componentKeyPaths` with the
correct name-carrying implementation.

### Interfaces

- **Consumes:** `InductiveCasePathElement.componentKeyPaths: [String]` (Phase 1),
  `InductiveCasePath` with provisional `[]` componentKeyPaths, `EnumDeclSyntax+Prisms.swift`
  generation helpers, `CaseInfo.name: String`
- **Produces:** `InductiveCasePath` with `name: String` in cases; correct `componentKeyPaths`;
  `@Prism`-generated leaf constructors passing case name strings

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. **`Sources/InductiveKeyPath/InductiveCasePath.swift`** — add `name: String` to both enum cases:

   ```swift
   public enum InductiveCasePath<Root, Next, Value>: @unchecked Sendable, InductiveTypes {
       case branch(casePath: CasePath<Root, Next>, name: String, child: any InductiveCasePathElement<Next, Value>)
       case leaf(CasePath<Root, Value>, name: String)
   }
   ```

   Update `preview` and `review` to destructure with the `name:` label (or `_` wildcard):

   ```swift
   public func preview(_ root: Root) -> Value? {
       switch self {
       case .leaf(let cp, _):
           return cp.extract(from: root)
       case .branch(let cp, _, let child):
           return cp.extract(from: root).flatMap { child.preview($0) }
       }
   }

   public func review(_ value: Value) -> Root {
       switch self {
       case .leaf(let cp, _):
           return cp.embed(value)
       case .branch(let cp, _, let child):
           return cp.embed(child.review(value))
       }
   }
   ```

   Add `init` forms mirroring the `InductiveKeyPath` init API:

   ```swift
   public init(casePath: CasePath<Root, Value>, name: String) where Next == Never {
       self = .leaf(casePath, name: name)
   }

   public init(_ cp1: CasePath<Root, Next>, name headName: String,
               _ cp2: CasePath<Next, Value>, name tailName: String) {
       self = .branch(
           casePath: cp1,
           name: headName,
           child: InductiveCasePath<Next, Never, Value>(casePath: cp2, name: tailName)
       )
   }

   public init(_ cp1: CasePath<Root, Next>, name headName: String,
               _ tail: InductiveCasePath<Next, some Any, Value>) {
       self = .branch(casePath: cp1, name: headName, child: tail)
   }
   ```

   Replace the provisional `componentKeyPaths`:

   ```swift
   public var componentKeyPaths: [String] {
       switch self {
       case .leaf(_, let name):
           return [name]
       case .branch(_, let name, let child):
           return [name] + child.componentKeyPaths
       }
   }
   ```

2. **`Sources/InductiveKeyPathSyntax/EnumDeclSyntax+Prisms.swift`** — update the code that
   generates the `InductiveCasePath<...>` leaf value inside each prism node struct.  The leaf
   is currently generated as `InductiveCasePath(casePath: <expr>)`; add `name: c.name`:

   ```swift
   // Generated leaf value changes from:
   InductiveCasePath(casePath: Prisms.<CaseName>)
   // to:
   InductiveCasePath(casePath: Prisms.<CaseName>, name: "<caseName>")
   ```

   The `components` generated string is already correct from Phase 1 (`[c.name]`); no further
   change needed there.

3. **Grep** all pattern-match sites on `InductiveCasePath` cases in `Sources/` and `Tests/` —
   update `case .leaf(let cp)` to `case .leaf(let cp, _)` and branch patterns similarly.

4. Run `XcodeRefreshCodeIssuesInFile` on each changed file.  Fix all issues.

5. Run `BuildProject`.  Zero errors and zero warnings.

### Checklist

- [x] `InductiveCasePath.branch` carries `name: String`
- [x] `InductiveCasePath.leaf` carries `name: String`
- [x] `init(casePath:name:)` single-hop init exists
- [x] `init(_:name:_:name:)` two-hop init exists
- [x] `init(_:name:_:)` branch+tail init exists
- [x] `componentKeyPaths` returns correct names from cases
- [x] `preview` and `review` updated to use `name: _` wildcard in patterns
- [x] `EnumDeclSyntax+Prisms.swift` leaf generation passes `name: c.name`
- [x] All pattern-match sites on `.leaf` / `.branch` updated
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — `LensTypes`/`PrismTypes` static `components` + `@Inductive` macro

### Goal

Confirm and finalize the `components` generation in `StructDeclSyntax+InductiveNode.swift` and
`InductiveAttachedMacro.swift`, and update any hand-written `LensTypes`/`PrismTypes` conformances
in tests and examples that still return key-path arrays.

### Interfaces

- **Consumes:** `LensTypes.components: [String]` and `PrismTypes.components: [String]` (Phase 1);
  `StructDeclSyntax+InductiveNode` generating correct accumulated `[String]` property-name arrays (Phase 1)
- **Produces:** `@Inductive`-generated `components` with correct accumulated property-name strings;
  all hand-written conformances verified correct

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. **Verify `StructDeclSyntax+InductiveNode.swift`** — confirm the Phase 1 change produced correct
   output.  The `componentsElements` loop already uses `valueComponents` (which is
   `Array(allComponents[0...depth])` — the accumulated string names).  Run a macro expansion test
   on `CompanyToHub` to verify the generated `components` values match expected property names.

   Expected expansion for a two-level `@Inductive` struct on `CompanyToHub`:

   ```swift
   // Depth 0 node (e.g. "Owner"):
   nonisolated(unsafe) public static let components: [String] = ["owner"]

   // Depth 1 node (e.g. "Profile"):
   nonisolated(unsafe) public static let components: [String] = ["owner", "profile"]
   ```

2. **`Sources/InductiveKeyPathMacros/InductiveAttachedMacro.swift`** — verify the root-level
   extension generates `let components: [String] = []`.  The root of the path graph is the type
   itself; it has no predecessor hops, so `[]` is correct and requires no further change.

3. **Grep for remaining `components: [AnyKeyPath]`** in all targets with `XcodeGrep`.  Any
   hand-written conformances (in test targets or example executables) must be updated to
   `components: [String]` with the appropriate string literals.

4. **Run `RunCodeSnippet`** with a representative `#inductive` expansion and `@Inductive`-conforming
   type to print `componentKeyPaths` and `components` and confirm the strings are correct:

   ```swift
   // Example: verify #inductive produces correct names
   let path = #inductive(\Blog.owner.profile.bio)
   print(path.componentKeyPaths)  // expected: ["owner", "profile", "bio"]
   print(Blog.Owner.components)   // expected: ["owner"]
   print(Blog.Owner.Profile.components)  // expected: ["owner", "profile"]
   ```

5. Run `XcodeRefreshCodeIssuesInFile` on any files changed in this phase.

6. Run `BuildProject`.  Zero errors and zero warnings.

### Checklist

- [x] `StructDeclSyntax+InductiveNode.swift` generates correct accumulated string arrays
- [x] Root-node extension in `InductiveAttachedMacro.swift` generates `[String] = []`
- [x] `XcodeGrep` for `components: [AnyKeyPath]` in all targets returns zero matches
- [x] `XcodeGrep` for `componentKeyPaths: [AnyKeyPath]` in all targets returns zero matches
- [x] `RunCodeSnippet` confirms correct property names in `componentKeyPaths` and `components`
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 5 — Test suite

### Goal

Update all test assertions that compare `componentKeyPaths` or `components` against `[AnyKeyPath]`
arrays to use `[String]` arrays of property/case names, and confirm all 175+ tests pass.

### Interfaces

- **Consumes:** `InductiveKeyPath`, `InductiveCasePath`, `LensTypes.components`,
  `PrismTypes.components` with correct `[String]` values (Phases 2–4)
- **Produces:** Full test suite green with string-based component assertions

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. **Grep** for `componentKeyPaths ==` and `components ==` in all test files.  For each assertion:
   - Replace `[\\GrandParent.parent1, \\GrandParent.parent1.childA, ...]` style arrays with
     `["parent1", "childA", ...]`
   - Replace `[\\Root.prop]` single-element arrays with `["prop"]`

   Example before and after:

   ```swift
   // Before:
   XCTAssertEqual(path.componentKeyPaths, [\GrandParent.parent1, \GrandParent.parent1.child])

   // After:
   XCTAssertEqual(path.componentKeyPaths, ["parent1", "child"])
   ```

2. Update any `_inductiveDescription` assertions to confirm the new format:

   ```swift
   // \Blog.owner.profile.bio — format is unchanged since joined(separator:".") produces same output
   XCTAssertEqual(path._inductiveDescription, #"\Blog.owner.profile.bio"#)
   ```

3. Update any assertions on `PrismTypes.components` or `LensTypes.components` metatype values:

   ```swift
   // Before:
   XCTAssertEqual(Blog.Owner.components, [\Blog.owner])

   // After:
   XCTAssertEqual(Blog.Owner.components, ["owner"])
   ```

4. Run **`RunAllTests`** and confirm all tests pass.  If any test fails, diagnose and fix the
   underlying implementation (do not adjust the test to paper over a bug).

### Checklist

- [x] All `componentKeyPaths ==` assertions use `[String]` literals
- [x] All `components ==` assertions use `[String]` literals
- [x] `_inductiveDescription` assertions still pass (format unchanged)
- [x] `RunAllTests` — all tests pass, zero failures
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 6 — Exports, Docs, CHANGELOG

### Goal

Finalise the public API surface, add DocC comments to new public parameters and inits, correct
Vision.md to reflect the `[String]` component model, and record CHANGELOG entries for all phases.

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Audit `Sources/` — confirm all `name:` inits on `InductiveKeyPath` and `InductiveCasePath` are
   `public`; add `public` to any that are missing it.

2. Add DocC comments to:
   - `InductiveKeyPathElement.componentKeyPaths` — note that strings are property names extracted
     at macro expansion time
   - `InductiveCasePathElement.componentKeyPaths` — same note for case names
   - `OpticPathTypes.components` — note the string array replaces `[AnyKeyPath]` for
     release-build safety
   - `InductiveKeyPath.init(keyPath:name:)` — note `name` must match the property name in the
     key path
   - `InductiveCasePath.init(casePath:name:)` — same for case name

3. Update `Vision.md` — replace any reference to `[AnyKeyPath]` component arrays with `[String]`
   in the protocol stack section.  Update code examples that show `componentKeyPaths` or
   `components` values to use string literals.

4. Update `VisionSupplement.md` if it references the component array representation.

5. Add CHANGELOG entries for Phases 1–5 (see format in CLAUDE.md Step 7).

6. Update the Evolution series progress table in `CHANGELOG.md`.

### Checklist

- [x] All new public symbols have DocC comments
- [x] Vision.md reflects `[String]` component model (no `[AnyKeyPath]` in examples)
- [x] VisionSupplement.md checked; updated if needed
- [x] New skills created and referenced in CLAUDE.md Tools table (none required by this plan)
- [x] Stale skill references removed from CLAUDE.md Tools table
- [x] CHANGELOG entries added for Phases 1–5
- [x] Evolution table updated
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 7 — Commit & Tag

### Goal

Create the `0.2.2` release commit and annotated tag.

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree is clean.

2. Stage any files not yet committed.

3. Commit with message:

   ```text
   Plan 2.2 · Phase 7 — Commit & Tag

   Replace all [AnyKeyPath] component arrays with [String] throughout the library.
   Property and case names are now extracted from Swift syntax at macro expansion time,
   eliminating the release-build dependency on AnyKeyPath.debugDescription.
   All five protocol requirements (componentKeyPaths, components) and their implementing
   types are updated; the test suite is fully green.

   Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
   ```

4. Tag:

   ```bash
   git tag -a 0.2.2 -m "Plan 2.2 complete — [AnyKeyPath] component arrays replaced with [String] names from macro expansion"
   git log --oneline -1   # confirm tag lands on correct commit
   ```

### Checklist

- [ ] Working tree clean
- [ ] Commit created with correct message format
- [ ] Tag `0.2.2` on HEAD
- [ ] `git describe --tags HEAD` == `0.2.2`

---

## Open Questions

None — all design decisions were resolved during the planning session and are recorded in the
Decision Log above.
