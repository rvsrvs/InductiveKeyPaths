# Plan 2.6 — GADT KeyPath and CasePath Constructors

> **Landed:** 0.2.6
> **Version target:** `0.2.6`
> **Depends on:** `0.2.5`

---

## Overview

Plan 2.6 replaces the existential-bearing 3-parameter enums `InductiveKeyPath<Root, Next, Value>` and `InductiveCasePath<Root, Next, Value>` with pairs of GADT-style structs — one for single-hop paths (leaf) and one for multi-hop paths (branch). This eliminates the hidden heap allocation that existed because Swift enum cases cannot introduce per-case generic type parameters. The existing 2-parameter type-erased wrappers `AnyInductiveKeyPath<Root, Value>` and `AnyInductiveCasePath<Root, Value>` are retained unchanged as the heterogeneous-storage form; heap allocation becomes explicit at the call site rather than hidden inside the recursive type. The `InductiveTypes` protocol is retired. The `#inductive` macro is updated to emit the GADT struct form; `@Lens(keyPath:)` is updated to replace `Next` with `First` throughout its generated conformances. The `[String]`-based algebra is unchanged; a future plan will replace it with Embedded-Swift-compatible structural recursion.

### Delivered vs. deferred

| | Plan 2.5 end state | Plan 2.6 end state |
|---|---|---|
| `InductiveKeyPath` representation | `InductiveKeyPath<R,N,V>` enum; `child: any InductiveKeyPathElement` in branch | `InductiveKeyPath.Leaf<R,V>` + `InductiveKeyPath.Branch<R,N,Tail>` structs; no existential in storage |
| `InductiveCasePath` representation | `InductiveCasePath<R,N,V>` enum; `child: any InductiveCasePathElement` in branch | `InductiveCasePath.Leaf<R,V>` + `InductiveCasePath.Branch<R,N,Tail>` structs; no existential in storage |
| Type-erased storage form | `AnyInductiveKeyPath<R,V>`, `AnyInductiveCasePath<R,V>` | Unchanged; heap explicit at erasure site |
| `InductiveTypes` protocol | Present | Retired |
| `#inductive` return type | `InductiveKeyPath<R,N,V>` | `some InductiveKeyPathElement<R,V>` |
| `@Lens(keyPath:)` | References `InductiveTypes.Next` | References `InductiveKeyPathElement.First` |
| Path algebra (`[String]`-based) | Unchanged | Unchanged; note added for future Embedded Swift migration |
| Structural path comparison | Not present | Deferred (Plan 6) |
| Generic `InductiveStep` / `InductiveLeaf` / `InductiveBranch` spine | Not present | Deferred (Plan 6) |

### Unchanged behaviors

- All algebra operators (`>=~`, `<=~`, `>~`, `<~`, `~=`, `classify`) retain their names and semantics; parameter types are updated from `InductiveKeyPath<Root, some Any, some Any>` to `some InductiveKeyPathElement<Root, some Any>` (call sites passing GADT struct values are unaffected)
- `componentKeyPaths: [String]` remains the protocol requirement on both element protocols
- `AnyInductiveKeyPath<Root,Value>` keeps its name and `init(_ ikp: some InductiveKeyPathElement<Root, Value>)` signature
- `AnyInductiveCasePath<Root,Value>` keeps its name and current signature
- `KeyPathRelationship` and all `isSuperpath`/`isSubpath` semantics unchanged
- All existing test assertions retained; new tests added alongside

---

## Non-Goals

- `InductiveStep<Root,Value>` protocol generalization — Plan 6
- Generic `InductiveLeaf<S>` / `InductiveBranch<S, Tail>` spine — Plan 6
- Structural path comparison (`_firstComponent`, `_dropFirstThen`, `_checkPrefix`) — future plan
- `StructuralProduct<StaticString, Tail.Components>` — Plan 6 + macros integration
- Package rename — Plan 6
- Full composition lattice across optic types — Plan 6
- `WritableKeyPath` or affine traversal variants — later plans
- Removal of `@Lens(keyPath:)` macro — future plan
- `typealias` shims or deprecation annotations for removed types (no external consumers)
- `Evolution.md` migration entries (no external consumers require guard rails)

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `#inductive` macro rewrite: emitting nested GADT struct init syntax and `some InductiveKeyPathElement` return annotation is more involved than the current enum construction | Med | Phases 1–3 produce a clean build as an intermediate milestone; if Phase 4 stalls, those phases can be tagged separately |
| `@Lens(keyPath:)` generates `InductiveTypes.Next` references: renaming to `First` may surface unexpected type errors in macro expansion tests | Med | Isolate macro test failures; use `XcodeRefreshCodeIssuesInFile` on expansion output before building; fix before marking Phase 4 complete |
| `@unchecked Sendable` on GADT structs: `KeyPath<Root,Value>` is not unconditionally `Sendable` with unconstrained type params | Low | Expected; follow existing `// swiftlint:disable:next no_unchecked_sendable` pattern; document in CHANGELOG |

---

## Global Constraints

- ZERO WARNINGS: `Package.swift` passes `-warnings-as-errors`; a warning is a build failure
- No changes to `Package.swift` dependencies without explicit user approval
- `@unchecked Sendable` permitted only where `KeyPath` storage forces it; follow the existing `// swiftlint:disable:next no_unchecked_sendable` suppression pattern
- No typealias shims, deprecation wrappers, or re-export stubs for deleted types
- No changes to `KeyPathAlgebra`, `CasePathAlgebra`, or `OpticsAlgebra` operator signatures
- `code-review` skill (low effort) run on every changed file before marking any phase complete

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 1 | Protocol spine | `associatedtype First` on `InductiveKeyPathElement` and `InductiveCasePathElement`; transitional `typealias First` on existing enums and erased wrappers |
| 2 | KeyPath GADT constructors | `InductiveKeyPath.Leaf<R,V>` + `InductiveKeyPath.Branch<R,N,Tail>`; old enum deleted; `AnyInductiveKeyPath` cross-type `==` updated; tests pass |
| 3 | CasePath GADT constructors + `InductiveTypes` retirement | `InductiveCasePath.Leaf<R,V>` + `InductiveCasePath.Branch<R,N,Tail>`; old enum deleted; `InductiveTypes` deleted; tests pass |
| 4 | Macro updates | `#inductive` returns `some InductiveKeyPathElement<R,V>` and emits GADT structs; `@Lens(keyPath:)` uses `First` |
| 5 | Docs & Vision | `Vision.md`, `VisionSupplement.md`, `GeneralizedAlgebraicDataTypes.md` updated; Phase A checklist `[x]` |
| 6 | Exports, Docs, CHANGELOG | Module exports confirmed; DocC comments; CHANGELOG `0.2.6` section written |
| 7 | Commit & Tag | Tag `0.2.6` |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | `associatedtype First` on element protocols replaces `InductiveTypes.Next` | The 3-param enums used `InductiveTypes.Next` for chain linkage; GADT structs need a protocol-level way to express the first intermediate type | (a) Keep `InductiveTypes.Next`, (b) Add `First` to element protocol | (b): `First` lives where it belongs; `InductiveTypes` retires once both enums are replaced |
| D2 | `InductiveTypes` retired after Phase 3 | Once both 3-param enums are gone, `InductiveTypes` has no remaining conformers | (a) Keep as empty marker protocol, (b) Delete entirely | (b): expected to return in a different form in Plan 6 for the generic spine |
| D3 | `[String]`-based algebra deferred | Replacing with Embedded Swift-compatible structural recursion is a separate concern | Change in this plan vs. defer | Defer; add a source comment to `OpticPathAlgebra.swift` noting the future migration |
| D4 | No typealias bridges; 3-param enums deleted outright | No external consumers | Add shims vs. delete outright | Delete outright |
| D5 | `@unchecked Sendable` on GADT structs and erased wrappers | `KeyPath<Root,Value>` is not unconditionally `Sendable`; `InductiveKeyPathElement` requires `Sendable` | Conditional `Sendable` vs. `@unchecked` | `@unchecked` with `// swiftlint:disable:next no_unchecked_sendable` per codebase convention |
| D6 | `AnyInductiveKeyPath.First = Value` and `AnyInductiveCasePath.First = Value` | Erased form has no statically-known intermediate type | `First = Any`, `First = Value`, `First = Never` | `First = Value`: signals "treat as leaf from outside"; consistent with leaf base-case semantics |
| D7 | GADT struct `Equatable`/`Hashable` via auto-synthesis | `InductiveKeyPath.Leaf` stores `KeyPath` (Hashable) + `String` (Hashable); `InductiveKeyPath.Branch` stores `KeyPath` + `String` + `Tail: InductiveKeyPathElement` (Hashable) | Auto-synthesis vs. `componentKeyPaths`-based equality | Auto-synthesis: structurally more precise; the two are equivalent in practice since property names are unique per type |

### D1 — `associatedtype First`

`InductiveKeyPathElement` gains `associatedtype First` as of Phase 1. Semantics: `First` is the type immediately after `Root` in the path — `Next` for a branch, `Value` for a leaf (or the erased form). This replaces the role `InductiveTypes.Next` played for the old enums.

Transitional conformances in Phase 1:

- `InductiveKeyPath<Root, Next, Value>`: `typealias First = Next` — deleted when the enum is deleted in Phase 2
- `InductiveCasePath<Root, Next, Value>`: `typealias First = Next` — deleted when the enum is deleted in Phase 3
- `AnyInductiveKeyPath<Root, Value>`: `typealias First = Value` — permanent (see D6)
- `AnyInductiveCasePath<Root, Value>`: `typealias First = Value` — permanent (see D6)

### D2 — `InductiveTypes` retirement

`InductiveTypes` defined `associatedtype Next` and provided `extension Never: InductiveTypes { typealias Next = Self }`. After Phase 3, no type in the codebase conforms to it. It is deleted in Phase 3. Expected to return in a different form in Plan 6 when the generic `InductiveStep`/`InductiveLeaf`/`InductiveBranch` spine is introduced.

### D3 — `[String]`-based algebra

The algebra in `KeyPathAlgebra` uses `componentKeyPaths: [String]` for `isSuperpath`/`isSubpath`/`~=`/`classify`. `Array` and `String` heap-allocate, making this incompatible with Embedded Swift targets. Replacing it with structural recursion (`_firstComponent: String`, `_dropFirstThen`, `_checkPrefix`) — as designed in `GeneralizedAlgebraicDataTypes.md` Part III — is tracked for a future plan. A one-line comment is added to `OpticPathAlgebra.swift` noting this constraint.

### D5 — `@unchecked Sendable`

`InductiveKeyPath.Leaf` and `InductiveKeyPath.Branch` store `KeyPath` values that are not unconditionally `Sendable`. Both structs are marked `@unchecked Sendable`. `AnyInductiveKeyPath` already carries `@unchecked Sendable` for the same reason and is unchanged. All `@unchecked Sendable` declarations are preceded by `// swiftlint:disable:next no_unchecked_sendable`.

### D6 — `AnyInductiveKeyPath.First = Value`

`AnyInductiveKeyPath<Root, Value>` conforms to `InductiveKeyPathElement` and must provide `First`. Since the erasure discards all intermediate type information, `typealias First = Value` is the honest sentinel: it communicates "no statically-known intermediate type", consistent with leaf base-case semantics.

### D7 — `Equatable`/`Hashable` strategy

**KeyPath side:** `InductiveKeyPathElement: Hashable, Equatable`. Both GADT structs inherit these conformances through the protocol. `InductiveKeyPath.Leaf` stores `(step: KeyPath<Root, Value>, name: String)` — both `Hashable` — so `Equatable` and `Hashable` are auto-synthesised by the compiler without explicit declarations. `InductiveKeyPath.Branch` stores `(step, name, tail: Tail)` with `Tail: InductiveKeyPathElement` (thus `Hashable`) — same auto-synthesis applies.

**CasePath side:** `InductiveCasePathElement: Sendable` only — no `Equatable` or `Hashable` inherited. Both CasePath GADT structs declare `Equatable, Hashable` explicitly. `InductiveCasePath.Leaf.==` is auto-synthesised (`CasePath<Root,Value>: Equatable`, `String: Equatable`). `InductiveCasePath.Branch.==` is manual — `tail: Tail` is `InductiveCasePathElement` (not `Equatable`), so comparison delegates to `tail.isEqual(to: rhs.tail)`. Both structs use `componentKeyPaths`-based `hash(into:)` (mirroring the existing enum pattern; avoids dependency on `CasePath: Hashable`).

---

## Phase 1 — Protocol spine

### Goal

Add `associatedtype First` to `InductiveKeyPathElement` and `InductiveCasePathElement`. Provide transitional `typealias First` on all existing conformers so the build stays clean. No other changes.

### Interfaces

**Consumes:**

- `Sources/InductiveKeyPath/InductiveKeyPath.swift` — `InductiveKeyPathElement` protocol; `InductiveKeyPath` enum conformance
- `Sources/InductiveKeyPath/AnyInductiveKeyPath.swift` — `AnyInductiveKeyPath` conformance
- `Sources/InductiveCasePath/InductiveCasePath.swift` — `InductiveCasePathElement` protocol; `InductiveCasePath` enum conformance
- `Sources/InductiveCasePath/AnyInductiveCasePath.swift` — `AnyInductiveCasePath` conformance

**Produces:**

- `InductiveKeyPathElement` protocol gains `associatedtype First`
- `InductiveCasePathElement` protocol gains `associatedtype First`
- `InductiveKeyPath<Root, Next, Value>` extension provides `typealias First = Next` (transitional)
- `InductiveCasePath<Root, Next, Value>` extension provides `typealias First = Next` (transitional)
- `AnyInductiveKeyPath<Root, Value>` provides `typealias First = Value`
- `AnyInductiveCasePath<Root, Value>` provides `typealias First = Value`
- Clean build, zero warnings

### Prerequisites

- Plans 1–2.5 complete (`phase-ledger` all `[x]`)

### Steps

1. In `Sources/InductiveKeyPath/InductiveKeyPath.swift`, add `associatedtype First` to the `InductiveKeyPathElement` protocol body.

2. In the `extension InductiveKeyPath: InductiveKeyPathElement` block, add `public typealias First = Next`.

3. In `Sources/InductiveKeyPath/AnyInductiveKeyPath.swift`, in the `extension AnyInductiveKeyPath: InductiveKeyPathElement` block, add `public typealias First = Value`.

4. In `Sources/InductiveCasePath/InductiveCasePath.swift`, add `associatedtype First` to the `InductiveCasePathElement` protocol body.

5. In the `extension InductiveCasePath: InductiveCasePathElement` block, add `public typealias First = Next`.

6. In `Sources/InductiveCasePath/AnyInductiveCasePath.swift`, in the conformance extension, add `public typealias First = Value`.

7. Grep the entire codebase for `: InductiveKeyPathElement` and `: InductiveCasePathElement` to confirm no other conformers are missing `First`.

8. Run `XcodeRefreshCodeIssuesInFile` on each modified file.

9. Run `BuildProject` — clean build, zero warnings required.

### Checklist

- [x] `associatedtype First` added to `InductiveKeyPathElement`
- [x] `associatedtype First` added to `InductiveCasePathElement`
- [x] `InductiveKeyPath` enum provides `typealias First = Next`
- [x] `InductiveCasePath` enum provides `typealias First = Next`
- [x] `AnyInductiveKeyPath` provides `typealias First = Value`
- [x] `AnyInductiveCasePath` provides `typealias First = Value`
- [x] Grep confirms no other conformers missing `First`
- [x] `XcodeRefreshCodeIssuesInFile` clean on all modified files
- [x] `BuildProject` clean, zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` (low effort) passed on all modified files

---

## Phase 2 — KeyPath GADT constructors

### Goal

Replace `InductiveKeyPath<Root, Next, Value>` (enum) with two concrete GADT structs: `InductiveKeyPath.Leaf<Root, Value>` and `InductiveKeyPath.Branch<Root, Next, Tail>`. Delete the old enum file. Update `AnyInductiveKeyPath` cross-type `==` operators. Migrate all internal call sites. Add new tests for direct GADT construction.

### Interfaces

**Consumes:**

- `Sources/InductiveKeyPath/InductiveKeyPath.swift` — deleted
- `Sources/InductiveKeyPath/InductiveKeyPath+Equatable.swift` — deleted (enum-specific; GADT structs inherit `Equatable` from `InductiveKeyPathElement`)
- `Sources/InductiveKeyPath/InductiveKeyPath+Hashable.swift` — deleted (enum-specific; GADT structs inherit `Hashable` from `InductiveKeyPathElement`)
- `Sources/InductiveKeyPath/InductiveKeyPath+CustomStringConvertible.swift` — enum extension deleted; protocol-extension half (`extension InductiveKeyPathElement`) retained or moved
- `Sources/KeyPathAlgebra/InductiveKeyPath+Comparable.swift` — migrated from `extension InductiveKeyPath: Comparable` to `extension InductiveKeyPathElement`
- `Sources/KeyPathAlgebra/InductiveKeyPath+ExtensionalEquality.swift` — parameter types updated from `InductiveKeyPath<Root, some Any, some Any>` to `some InductiveKeyPathElement<Root, some Any>`
- `Sources/InductiveKeyPath/Macros.swift` — 3-param `#inductive<Root, Next, Value>` overload deleted; 2-param overload retained for Phase 4
- `Sources/InductiveKeyPath/AnyInductiveKeyPath.swift` — cross-type `==` referencing old enum updated
- Test files for `InductiveKeyPath`
- `Sources/InductiveKeyPathExamples/` — all `InductiveKeyPath<R, N, V>` type annotations migrated
- `Sources/KeyPathAlgebraExamples/` — all `InductiveKeyPath<R, N, V>` type annotations migrated

**Produces:**

`Sources/InductiveKeyPath/InductiveKeyPath.Leaf.swift` (new):

```swift
import TypeFamilies

// swiftlint:disable:next no_unchecked_sendable
public struct InductiveKeyPath.Leaf<Root, Value>: @unchecked Sendable, InductiveKeyPathElement {
    public typealias First = Value
    public let step: KeyPath<Root, Value>
    public let name: String

    public init(step: KeyPath<Root, Value>, name: String) {
        self.step = step
        self.name = name
    }

    public var keyPath: KeyPath<Root, Value> { step }
    public var componentKeyPaths: [String] { name == "self" ? [] : [name] }
}
```

`Sources/InductiveKeyPath/InductiveKeyPath.Branch.swift` (new):

```swift
import TypeFamilies

// swiftlint:disable:next no_unchecked_sendable
public struct InductiveKeyPath.Branch<Root, Next, Tail: InductiveKeyPathElement>: @unchecked Sendable, InductiveKeyPathElement
    where Tail.Root == Next {
    public typealias Value = Tail.Value
    public typealias First = Next
    public let step: KeyPath<Root, Next>
    public let name: String
    public let tail: Tail

    public init(step: KeyPath<Root, Next>, name: String, tail: Tail) {
        self.step = step
        self.name = name
        self.tail = tail
    }

    public var keyPath: KeyPath<Root, Tail.Value> { step.appending(path: tail.keyPath) }
    public var componentKeyPaths: [String] { (name == "self" ? [] : [name]) + tail.componentKeyPaths }
}
```

Updated `Sources/KeyPathAlgebra/InductiveKeyPath+Comparable.swift` — `extension InductiveKeyPath: Comparable` replaced by `extension InductiveKeyPathElement`; parameter types `InductiveKeyPath<Root, some Any, some Any>` replaced with `some InductiveKeyPathElement<Root, some Any>`:

```swift
extension InductiveKeyPathElement {
    public func isSuperpath(of other: some InductiveKeyPathElement<Root, some Any>) -> Bool {
        let mine = componentKeyPaths, theirs = other.componentKeyPaths
        guard mine.count <= theirs.count else { return false }
        return zip(mine, theirs).allSatisfy { $0 == $1 }
    }

    public func isSubpath(of other: some InductiveKeyPathElement<Root, some Any>) -> Bool {
        other.isSuperpath(of: self)
    }

    public static func >=(lhs: Self, rhs: some InductiveKeyPathElement<Root, some Any>) -> Bool {
        lhs.isSuperpath(of: rhs)
    }

    public static func <=(lhs: Self, rhs: some InductiveKeyPathElement<Root, some Any>) -> Bool {
        lhs.isSubpath(of: rhs)
    }

    public static func >(lhs: Self, rhs: some InductiveKeyPathElement<Root, some Any>) -> Bool {
        lhs.isSuperpath(of: rhs) && !rhs.isSuperpath(of: lhs)
    }

    public static func <(lhs: Self, rhs: some InductiveKeyPathElement<Root, some Any>) -> Bool {
        lhs.isSubpath(of: rhs) && !rhs.isSubpath(of: lhs)
    }
}
```

Updated `Sources/KeyPathAlgebra/InductiveKeyPath+ExtensionalEquality.swift` — free-function and static-member parameter types updated:

```swift
public func ~= <Root, Value>(
    lhs: some InductiveKeyPathElement<Root, Value>,
    rhs: some InductiveKeyPathElement<Root, Value>
) -> Bool {
    lhs.componentKeyPaths == rhs.componentKeyPaths
}

public func >=~ <Root>(
    lhs: some InductiveKeyPathElement<Root, some Any>,
    rhs: some InductiveKeyPathElement<Root, some Any>
) -> Bool { lhs.isSuperpath(of: rhs) }

public func <=~ <Root>(
    lhs: some InductiveKeyPathElement<Root, some Any>,
    rhs: some InductiveKeyPathElement<Root, some Any>
) -> Bool { rhs.isSuperpath(of: lhs) }

public func >~ <Root>(
    lhs: some InductiveKeyPathElement<Root, some Any>,
    rhs: some InductiveKeyPathElement<Root, some Any>
) -> Bool { lhs.isSuperpath(of: rhs) && !rhs.isSuperpath(of: lhs) }

public func <~ <Root>(
    lhs: some InductiveKeyPathElement<Root, some Any>,
    rhs: some InductiveKeyPathElement<Root, some Any>
) -> Bool { rhs.isSuperpath(of: lhs) && !lhs.isSuperpath(of: rhs) }
```

Updated `AnyInductiveKeyPath.swift` — remove the two `==` functions that reference `InductiveKeyPath<Root, some Any, Value>`; replace with:

```swift
public func == <Root, Value>(
    lhs: AnyInductiveKeyPath<Root, Value>,
    rhs: some InductiveKeyPathElement<Root, Value>
) -> Bool {
    lhs.componentKeyPaths == rhs.componentKeyPaths
}

public func == <Root, Value>(
    lhs: some InductiveKeyPathElement<Root, Value>,
    rhs: AnyInductiveKeyPath<Root, Value>
) -> Bool {
    lhs.componentKeyPaths == rhs.componentKeyPaths
}
```

### Prerequisites

- Phase 1 checklist all `[x]`

### Steps

1. Create `Sources/InductiveKeyPath/InductiveKeyPath.Leaf.swift` with the struct shown above.

2. Create `Sources/InductiveKeyPath/InductiveKeyPath.Branch.swift` with the struct shown above. Verify with `XcodeRefreshCodeIssuesInFile` that the `Tail.Root == Next` where clause compiles cleanly.

3. Grep for all usages of `InductiveKeyPath<` (the 3-param enum) in tests, algebra, and any other source files. Migrate each:
   - `InductiveKeyPath<R, N, V>.leaf(kp, name: n)` → `InductiveKeyPath.Leaf(step: kp, name: n)`
   - `InductiveKeyPath<R, N, V>.branch(keyPath: kp, name: n, child: tail)` → `InductiveKeyPath.Branch(step: kp, name: n, tail: tail)` where `tail` is a concrete `InductiveKeyPathElement` (not `any`)
   - Any `InductiveKeyPath(keyPath:name:_:name:)` convenience initialisers → direct struct construction

4. Update `Sources/InductiveKeyPath/AnyInductiveKeyPath.swift`: remove the two `==` functions referencing `InductiveKeyPath<Root, some Any, Value>`; add the two generic `==` functions shown above.

5. Delete `Sources/InductiveKeyPath/InductiveKeyPath.swift` via `XcodeRM`.

6. Migrate `Sources/KeyPathAlgebra/InductiveKeyPath+Comparable.swift`: replace `extension InductiveKeyPath: Comparable` with `extension InductiveKeyPathElement` (as shown in Produces above). All six methods change parameter type from `InductiveKeyPath<Root, some Any, some Any>` to `some InductiveKeyPathElement<Root, some Any>`. Run `XcodeRefreshCodeIssuesInFile` on the modified file.

7. Migrate `Sources/KeyPathAlgebra/InductiveKeyPath+ExtensionalEquality.swift`: replace the `extension InductiveKeyPath { static func ~= ... }` block and the four `>=~`/`<=~`/`>~`/`<~` free functions with the forms shown in Produces above. The same-type `~=` free function becomes a cross-type free function constrained to `some InductiveKeyPathElement`. Run `XcodeRefreshCodeIssuesInFile` on the modified file.

8. Delete `Sources/InductiveKeyPath/InductiveKeyPath+Equatable.swift`, `Sources/InductiveKeyPath/InductiveKeyPath+Hashable.swift` via `XcodeRM` (enum-specific; the GADT structs satisfy `Equatable` and `Hashable` through `InductiveKeyPathElement` protocol inheritance and auto-synthesis). Update `Sources/InductiveKeyPath/InductiveKeyPath+CustomStringConvertible.swift`: remove the `extension InductiveKeyPath: CustomStringConvertible` block; retain the `extension InductiveKeyPathElement` block that provides `_inductiveDescription`; add `CustomStringConvertible` conformance to `InductiveKeyPath.Leaf` and `InductiveKeyPath.Branch` using `_inductiveDescription`.

9. In `Sources/InductiveKeyPath/Macros.swift`: delete the 3-param overload `public macro inductive<Root, Next, Value>(_ keyPath: KeyPath<Root, Value>) -> InductiveKeyPath<Root, Next, Value>` (the type it returns no longer exists). The 2-param overload returning `AnyInductiveKeyPath<Root, Value>` is retained unchanged; Phase 4 updates it to return `some InductiveKeyPathElement<Root, Value>`.

10. Grep `Sources/InductiveKeyPathExamples/` and `Sources/KeyPathAlgebraExamples/` for `InductiveKeyPath<`. Migrate all `InductiveKeyPath<R, N, V>` type annotations to the appropriate `InductiveKeyPath.Leaf` / `InductiveKeyPath.Branch` types or to `some InductiveKeyPathElement<R, V>`.

11. Add new test cases — at minimum:

- Single-hop leaf: `InductiveKeyPath.Leaf(step: \Company.name, name: "name").componentKeyPaths == ["name"]`
- Single-hop leaf keyPath: `InductiveKeyPath.Leaf(step: \Company.name, name: "name").keyPath == \Company.name`
- Multi-hop branch componentKeyPaths: `InductiveKeyPath.Branch(step: \Company.division, name: "division", tail: InductiveKeyPath.Leaf(step: \Division.name, name: "name")).componentKeyPaths == ["division", "name"]`
- Multi-hop branch keyPath composition: `.keyPath == \Company.division.name` (or equivalent via `appending`)
- `AnyInductiveKeyPath` erasure round-trip: `AnyInductiveKeyPath(InductiveKeyPath.Leaf(step: \Company.name, name: "name")).componentKeyPaths == ["name"]`
- Cross-type `==`: `AnyInductiveKeyPath(leaf) == leaf` and `leaf == AnyInductiveKeyPath(leaf)`

 1. Run `BuildProject`. Zero warnings required.

 2. Run `RunAllTests`. All existing and new tests pass.

### Checklist

- [x] `InductiveKeyPath.Leaf.swift` created; `XcodeRefreshCodeIssuesInFile` clean
- [x] `InductiveKeyPath.Branch.swift` created; `XcodeRefreshCodeIssuesInFile` clean
- [x] All 3-param `InductiveKeyPath` enum usages migrated (grep: zero remaining)
- [x] `AnyInductiveKeyPath.swift` updated; old enum-referencing `==` operators removed
- [x] `InductiveKeyPath.swift` (old enum) deleted
- [x] `InductiveKeyPath+Equatable.swift` and `InductiveKeyPath+Hashable.swift` deleted
- [x] `InductiveKeyPath+CustomStringConvertible.swift` updated; enum extension removed; `CustomStringConvertible` added to GADT structs
- [x] `InductiveKeyPath+Comparable.swift` migrated to `extension InductiveKeyPathElement`; `XcodeRefreshCodeIssuesInFile` clean
- [x] `InductiveKeyPath+ExtensionalEquality.swift` migrated; parameter types updated; `XcodeRefreshCodeIssuesInFile` clean
- [x] `Macros.swift` (InductiveKeyPath): 3-param `#inductive` overload deleted
- [x] Example source files migrated (grep `InductiveKeyPath<` in Examples targets: zero remaining)
- [x] New tests for direct GADT construction added
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] `BuildProject` clean, zero warnings
- [x] `RunAllTests` pass
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` (low effort) passed on all modified and new files

---

## Phase 3 — CasePath GADT constructors + `InductiveTypes` retirement

### Goal

Replace `InductiveCasePath<Root, Next, Value>` (enum) with `InductiveCasePath.Leaf<Root, Value>` and `InductiveCasePath.Branch<Root, Next, Tail>`. Delete the old enum. Retire `InductiveTypes` by deleting its source file. Update `AnyInductiveCasePath`. Add new tests. Add a one-line comment to `OpticPathAlgebra.swift` noting the future Embedded Swift migration (D3).

### Interfaces

**Consumes:**

- `Sources/InductiveCasePath/InductiveCasePath.swift` — deleted
- `Sources/InductiveCasePath/InductiveCasePath+Equatable.swift` — deleted (replaced by inline conformance on new structs)
- `Sources/InductiveCasePath/InductiveCasePath+Hashable.swift` — deleted (replaced by inline conformance on new structs)
- `Sources/InductiveCasePath/InductiveCasePath+Components.swift` — deleted (componentKeyPaths provided inline on new structs; isSuperpath/isSubpath/~= moved to protocol extension in a new `InductiveCasePathElement+Components.swift`)
- `Sources/InductiveCasePath/AnyInductiveCasePath.swift` — cross-type operators updated
- `Sources/InductiveCasePath/Macros.swift` — 3-param `#inductive<Root, Next, Value>` overload deleted
- `Sources/TypeFamilies/InductiveTypes.swift` — deleted
- Test files for `InductiveCasePath`

**Produces:**

`Sources/InductiveCasePath/InductiveCasePath.Leaf.swift` (new):

```swift
import TypeFamilies

// swiftlint:disable:next no_unchecked_sendable
public struct InductiveCasePath.Leaf<Root, Value>: @unchecked Sendable, Equatable, Hashable, InductiveCasePathElement {
    public typealias First = Value
    public let casePath: CasePath<Root, Value>
    public let name: String

    public init(casePath: CasePath<Root, Value>, name: String) {
        self.casePath = casePath
        self.name = name
    }

    public var componentKeyPaths: [String] { name == "self" ? [] : [name] }

    public func hash(into hasher: inout Hasher) {
        for kp in componentKeyPaths { hasher.combine(kp) }
    }

    public func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool {
        guard let other = other as? Self else { return false }
        return self == other
    }

    public func preview(_ root: Root) -> Value? {
        Case<Value>(casePath)._extract(from: root)
    }

    public func review(_ value: Value) -> Root {
        // swiftlint:disable:next force_cast
        Case<Value>(casePath)._embed(value) as! Root
    }
}
```

`Sources/InductiveCasePath/InductiveCasePath.Branch.swift` (new):

```swift
import TypeFamilies

// swiftlint:disable:next no_unchecked_sendable
public struct InductiveCasePath.Branch<Root, Next, Tail: InductiveCasePathElement>: @unchecked Sendable, Equatable, Hashable, InductiveCasePathElement
    where Tail.Root == Next {
    public typealias Value = Tail.Value
    public typealias First = Next
    public let casePath: CasePath<Root, Next>
    public let name: String
    public let tail: Tail

    public init(casePath: CasePath<Root, Next>, name: String, tail: Tail) {
        self.casePath = casePath
        self.name = name
        self.tail = tail
    }

    public var componentKeyPaths: [String] { (name == "self" ? [] : [name]) + tail.componentKeyPaths }

    public static func ==(lhs: Self, rhs: Self) -> Bool {
        lhs.name == rhs.name && lhs.casePath == rhs.casePath && lhs.tail.isEqual(to: rhs.tail)
    }

    public func hash(into hasher: inout Hasher) {
        for kp in componentKeyPaths { hasher.combine(kp) }
    }

    public func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool {
        guard let other = other as? Self else { return false }
        return self == other
    }

    public func preview(_ root: Root) -> Value? {
        guard let next = Case<Next>(casePath)._extract(from: root) else { return nil }
        return tail.preview(next)
    }

    public func review(_ value: Value) -> Root {
        let next = tail.review(value)
        // swiftlint:disable:next force_cast
        return Case<Next>(casePath)._embed(next) as! Root
    }
}
```

Deleted:

- `Sources/InductiveCasePath/InductiveCasePath.swift`
- `Sources/InductiveCasePath/InductiveCasePath+Equatable.swift`
- `Sources/InductiveCasePath/InductiveCasePath+Hashable.swift`
- `Sources/InductiveCasePath/InductiveCasePath+Components.swift`
- `Sources/TypeFamilies/InductiveTypes.swift`

New `Sources/InductiveCasePath/InductiveCasePathElement+Components.swift`:

```swift
extension InductiveCasePathElement {
    public func isSuperpath(of other: some InductiveCasePathElement<Root, some Any>) -> Bool {
        let lc = componentKeyPaths, rc = other.componentKeyPaths
        guard lc.count <= rc.count else { return false }
        return zip(lc, rc).allSatisfy { $0 == $1 }
    }

    public func isSubpath(of other: some InductiveCasePathElement<Root, some Any>) -> Bool {
        other.isSuperpath(of: self)
    }

    public static func ~=(lhs: Self, rhs: some InductiveCasePathElement<Root, Value>) -> Bool {
        lhs.componentKeyPaths == rhs.componentKeyPaths
    }
}
```

### Prerequisites

- Phase 2 checklist all `[x]`

### Steps

1. Grep the entire codebase for `InductiveTypes` to enumerate all remaining usages. Confirm only `InductiveCasePath` conformance and the `Never` extension remain before deleting.

2. Create `Sources/InductiveCasePath/InductiveCasePath.Leaf.swift` as shown above. Note: the `force_cast` suppression on `_embed` follows the existing pattern from the old `InductiveCasePath.swift`.

3. Create `Sources/InductiveCasePath/InductiveCasePath.Branch.swift` as shown above.

4. Grep for all usages of `InductiveCasePath<` (3-param enum) in tests and other source files. Migrate each:
   - `.leaf(cp, name: n)` → `InductiveCasePath.Leaf(casePath: cp, name: n)`
   - `.branch(casePath: cp, name: n, child: tail)` → `InductiveCasePath.Branch(casePath: cp, name: n, tail: tail)` where `tail` is a concrete `InductiveCasePathElement`

5. Read `Sources/InductiveCasePath/AnyInductiveCasePath.swift`. Remove any cross-type `==` operators referencing `InductiveCasePath<Root, some Any, Value>`. Add generic cross-type `==` over `some InductiveCasePathElement<Root, Value>` mirroring the `AnyInductiveKeyPath` pattern from Phase 2.

6. Delete `Sources/InductiveCasePath/InductiveCasePath.swift` via `XcodeRM`.

7. Verify zero remaining usages of `InductiveTypes` with grep, then delete `Sources/TypeFamilies/InductiveTypes.swift` via `XcodeRM`.

8. Delete `Sources/InductiveCasePath/InductiveCasePath+Equatable.swift`, `InductiveCasePath+Hashable.swift`, `InductiveCasePath+Components.swift` via `XcodeRM` (functionality now inline on the new structs and in `InductiveCasePathElement+Components.swift`). Create `Sources/InductiveCasePath/InductiveCasePathElement+Components.swift` with the protocol extension shown in Produces above.

9. In `Sources/InductiveCasePath/Macros.swift`: delete the 3-param overload `public macro inductive<Root, Next, Value>(_ casePath: CasePath<Root, Value>) -> InductiveCasePath<Root, Next, Value>`. Retain the 2-param overload; Phase 4 updates it.

10. Add a one-line comment to `Sources/KeyPathAlgebra/OpticPathAlgebra.swift` near the `componentKeyPaths`-based comparison noting that a future plan will replace `[String]`-based algebra with Embedded-Swift-compatible structural recursion.

11. Add new test cases — at minimum:

- Single-hop leaf `componentKeyPaths`
- Single-hop leaf `preview`/`review` round-trip
- Multi-hop branch `componentKeyPaths`
- Multi-hop branch `preview`/`review` round-trip
- `AnyInductiveCasePath` erasure round-trip

 1. Run `BuildProject`. Zero warnings required.

 2. Run `RunAllTests`. All existing and new tests pass.

### Checklist

- [x] `InductiveCasePath.Leaf.swift` created; `XcodeRefreshCodeIssuesInFile` clean
- [x] `InductiveCasePath.Branch.swift` created; `XcodeRefreshCodeIssuesInFile` clean
- [x] All 3-param `InductiveCasePath` enum usages migrated (grep: zero remaining)
- [x] `AnyInductiveCasePath.swift` updated; old enum-referencing operators removed
- [x] `InductiveCasePath.swift` (old enum) deleted
- [x] `InductiveCasePath+Equatable.swift`, `+Hashable.swift`, `+Components.swift` deleted
- [x] `InductiveCasePathElement+Components.swift` created with `isSuperpath`/`isSubpath`/`~=` protocol extension
- [x] `Macros.swift` (InductiveCasePath): 3-param `#inductive` overload deleted
- [x] `InductiveTypes.swift` deleted (grep confirms zero remaining usages)
- [x] Embedded-Swift note added to `OpticPathAlgebra.swift`
- [x] New tests for CasePath GADT constructors added
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] `BuildProject` clean, zero warnings
- [x] `RunAllTests` pass
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` (low effort) passed on all modified and new files

---

## Phase 4 — Macro updates

### Goal

Update `#inductive` to emit GADT struct construction syntax (`InductiveKeyPath.Branch`/`InductiveKeyPath.Leaf`); the `AnyInductiveKeyPathMacro` wrapper retains its `AnyInductiveKeyPath<Root, Value>` declared return type (Swift prohibits `some Protocol` in freestanding macro declarations). Update `@Lens(keyPath:)` to replace any `InductiveTypes.Next` references in generated conformances with `First` from `InductiveKeyPathElement`. Update `AttachedMacros.swift` and `StructDeclSyntax+InductiveNode.swift` to remove `InductiveTypes` from the synthesised conformance list.

### Interfaces

**Consumes:**

- `Sources/OpticsMacros/` — `#inductive` implementation files
- `Sources/KeyPathAlgebra/AttachedMacros.swift` — `@Lens(keyPath:)` macro declarations; `InductiveTypes` removed from `@attached(extension, conformances:...)`
- `Sources/InductiveKeyPathSyntax/StructDeclSyntax+InductiveNode.swift` — `"InductiveTypes"` removed from the synthesised conformance strings array
- `Sources/InductiveKeyPath/Macros.swift` — 2-param `#inductive` declared return type stays `AnyInductiveKeyPath<Root, Value>` (Swift prohibits `some Protocol` in freestanding macro declarations; the `AnyInductiveKeyPathMacro` wrapper produces this type)
- `Sources/InductiveCasePath/Macros.swift` — 2-param `#inductive` declared return type stays `AnyInductiveCasePath<Root, Value>` (same reason)
- `InductiveKeyPath.Leaf`, `InductiveKeyPath.Branch` (produced by Phase 2) — referenced in macro expansion output

**Produces:**

After this phase, `#inductive(\Company.division.name)` expands to:

```swift
InductiveKeyPath.Branch(
    step: \Company.division,
    name: "division",
    tail: InductiveKeyPath.Leaf(step: \Division.name, name: "name")
)
```

wrapped as `AnyInductiveKeyPath(InductiveKeyPath.Branch(...))` — the `AnyInductiveKeyPathMacro` layer retains the `AnyInductiveKeyPath<Company, String>` declared return type.

A single-hop `#inductive(\Company.name)` expands to:

```swift
InductiveKeyPath.Leaf(step: \Company.name, name: "name")
```

`@Lens(keyPath:)` no longer emits any reference to `InductiveTypes` or `.Next`.

### Prerequisites

- Phase 3 checklist all `[x]`

### Steps

1. Read all files in `Sources/OpticsMacros/`. Identify the expansion body for `#inductive` and for `@Lens(keyPath:)`.

2. In the `#inductive` expander: replace enum-case construction (`.branch(keyPath:name:child:)`, `.leaf(_:name:)`) with `InductiveKeyPath.Branch(step:name:tail:)` and `InductiveKeyPath.Leaf(step:name:)`. For N hops, emit N−1 nested `InductiveKeyPath.Branch` calls wrapping a single `InductiveKeyPath.Leaf` at the innermost position.

3. Verify the inner `InductiveMacro` expansion emits nested GADT struct syntax (no `some` annotation needed in the emitted code; the declared return type in `Macros.swift` remains `AnyInductiveKeyPath<Root, Value>`).

4. In the `@Lens(keyPath:)` expander: grep the generated conformance code for `InductiveTypes` and `Next`. Replace each usage with the appropriate `InductiveKeyPathElement.First` reference.

5. Read `Sources/KeyPathAlgebra/AttachedMacros.swift`. Remove `InductiveTypes` from every `@attached(extension, conformances: ...)` attribute list. This file is in the `KeyPathAlgebra` module, not `OpticsMacros` — update it directly.

6. Read `Sources/InductiveKeyPathSyntax/StructDeclSyntax+InductiveNode.swift`. Find the `conformances` string array containing `"InductiveTypes"` and remove that entry. Run `XcodeRefreshCodeIssuesInFile` on both files.

7. Verify `Sources/InductiveKeyPath/Macros.swift` declares `-> AnyInductiveKeyPath<Root, Value>` (the actual type produced by `AnyInductiveKeyPathMacro`). Verify `Sources/InductiveCasePath/Macros.swift` declares `-> AnyInductiveCasePath<Root, Value>`. No change needed: `some Protocol` is invalid in freestanding macro declarations; these types accurately reflect what the expansion produces.

8. Run `XcodeRefreshCodeIssuesInFile` on all modified macro implementation files.

9. Run `BuildProject`. Zero warnings.

10. Run `RunAllTests`. All macro expansion tests pass (including snapshot tests if present).

### Checklist

- [x] `#inductive` emits `InductiveKeyPath.Branch`/`InductiveKeyPath.Leaf` struct construction
- [x] `#inductive` declared return type is `AnyInductiveKeyPath<Root, Value>` (actual expansion type; `some Protocol` invalid in macro declarations)
- [x] Single-hop `#inductive` emits `InductiveKeyPath.Leaf` directly (no wrapping branch)
- [x] `@Lens(keyPath:)` no longer references `InductiveTypes` or `.Next`
- [x] `@Lens(keyPath:)` generated conformances use `First` correctly
- [x] `AttachedMacros.swift`: `InductiveTypes` removed from all `@attached` conformance lists
- [x] `StructDeclSyntax+InductiveNode.swift`: `"InductiveTypes"` removed from conformance strings array
- [x] `Macros.swift` (both targets): 2-param `#inductive` declared return type is `AnyInductiveKeyPath<Root, Value>` / `AnyInductiveCasePath<Root, Value>` (correct; `some Protocol` invalid in macro declarations)
- [x] `XcodeRefreshCodeIssuesInFile` clean on all modified macro files
- [x] `BuildProject` clean, zero warnings
- [x] `RunAllTests` pass (macro expansion tests included)
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` (low effort) passed on all modified files

---

## Phase 5 — Docs & Vision

### Goal

Update the three primary reference documents to reflect the Plan 2.6 changes. Mark Phase A checklist items `[x]` in `GeneralizedAlgebraicDataTypes.md`.

### Interfaces

**Consumes:**

- `Vision.md`
- `VisionSupplement.md`
- `GeneralizedAlgebraicDataTypes.md`

**Produces:**

- `Vision.md`: enum descriptions replaced with GADT constructor descriptions; `InductiveTypes` removed from protocol table; `#inductive` return type updated; `AnyInductiveKeyPath`/`AnyInductiveCasePath` documented as the explicit-erasure storage forms
- `VisionSupplement.md`: any references to the 3-param enum form corrected
- `GeneralizedAlgebraicDataTypes.md`: Phase A checklist marked `[x]`; any residual stale names or references corrected

### Prerequisites

- Phase 4 checklist all `[x]`

### Steps

1. Read `Vision.md`. Update all occurrences of `InductiveKeyPath<Root, Next, Value>` (enum) and its cases with the GADT struct descriptions. Remove `InductiveTypes` from the protocol hierarchy table. Update `#inductive` usage examples to show the struct form and `some InductiveKeyPathElement` return type.

2. Read `VisionSupplement.md`. Correct any references to the enum form.

3. Read `GeneralizedAlgebraicDataTypes.md`. Mark the Phase A checklist items `[x]`. Verify no stale references to `IKPLeaf`, `IKPBranch`, or the 3-param enum spelling remain.

### Checklist

- [x] `Vision.md` updated: enum form replaced; `InductiveTypes` removed; `#inductive` example updated
- [x] `VisionSupplement.md` updated
- [x] `GeneralizedAlgebraicDataTypes.md` Phase A checklist marked `[x]`
- [x] No stale type names remain in any of the three documents
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` (low effort) passed on all modified documents

---

## Phase 6 — Exports, Docs, CHANGELOG

### Goal

Confirm module exports are correct for all new types, verify public API documentation, update CLAUDE.md reference docs, and write the `0.2.6` CHANGELOG section.

### Interfaces

**Consumes:**

- `CHANGELOG.md`
- Any explicit export declarations in `Sources/`

**Produces:**

`CHANGELOG.md` gains a `0.2.6` section:

```text
## [0.2.6] — GADT KeyPath and CasePath Constructors

### Added
- `InductiveKeyPath.Leaf<Root, Value>` — single-hop GADT struct; stack-allocated; `@unchecked Sendable`
- `InductiveKeyPath.Branch<Root, Next, Tail: InductiveKeyPathElement>` — multi-hop GADT struct; no existential in storage; `@unchecked Sendable`
- `InductiveCasePath.Leaf<Root, Value>` — single-hop GADT case-path struct
- `InductiveCasePath.Branch<Root, Next, Tail: InductiveCasePathElement>` — multi-hop GADT case-path struct
- `associatedtype First` on `InductiveKeyPathElement` and `InductiveCasePathElement`

### Removed
- `InductiveKeyPath<Root, Next, Value>` enum — replaced by `InductiveKeyPath.Leaf` + `InductiveKeyPath.Branch`; use `AnyInductiveKeyPath<Root, Value>` for type-erased storage
- `InductiveCasePath<Root, Next, Value>` enum — replaced by `InductiveCasePath.Leaf` + `InductiveCasePath.Branch`; use `AnyInductiveCasePath<Root, Value>` for type-erased storage
- `InductiveTypes` protocol — retired; expected to return in a different form in Plan 6

### Changed
- `#inductive` macro return type is now `some InductiveKeyPathElement<Root, Value>`; expansion emits nested `InductiveKeyPath.Branch`/`InductiveKeyPath.Leaf` struct construction
- `@Lens(keyPath:)` generated conformances use `InductiveKeyPathElement.First` instead of `InductiveTypes.Next`
- `AnyInductiveKeyPath` and `AnyInductiveCasePath` cross-type `==` operators now accept `some InductiveKeyPathElement` / `some InductiveCasePathElement` rather than the removed 3-param enum

### Notes
- `@unchecked Sendable` is retained on `InductiveKeyPath.Leaf`, `InductiveKeyPath.Branch`, `AnyInductiveKeyPath`,
  and their CasePath counterparts because `KeyPath<Root,Value>` is not unconditionally `Sendable`
  with unconstrained Root and Value under strict concurrency.
- `[String]`-based path algebra is unchanged. A future plan will migrate to Embedded-Swift-compatible
  structural recursion (`_firstComponent`, `_dropFirstThen`, `_checkPrefix`).
```

### Prerequisites

- Phase 5 checklist all `[x]`

### Steps

1. Audit `Sources/` — verify all new public symbols (`InductiveKeyPath.Leaf`, `InductiveKeyPath.Branch`, `InductiveCasePath.Leaf`, `InductiveCasePath.Branch`, `associatedtype First` additions) have DocC documentation comments.

2. Run `/context-review`; resolve all Must-fix items before proceeding (CLAUDE.md ≤ 100 lines, no duplicated skill procedures; all skill `description:` fields WHEN-only, third person, ≤ 500 chars). Remove any stale skill references from CLAUDE.md.

3. Check whether any new project skills are warranted for this plan. If so, invoke `skill-creator` for each and update CLAUDE.md.

4. Read the key reference documents table in CLAUDE.md's Overview section. Verify all listed document names and type references reflect the Plan 2.6 API (no stale `InductiveKeyPath<R,N,V>`, `InductiveTypes`, or `@Lens(keyPath:)` names).

5. Read `CHANGELOG.md`. Prepend the `0.2.6` section as shown above, adjusting the release date. Verify prior phases (Phases 1–5) have CHANGELOG entries; add any that are missing.

6. Update any overall-progress tables in `CHANGELOG.md` (e.g., Evolution series progress table).

7. Grep `Sources/` for any explicit `public` re-export declarations that reference `InductiveKeyPath<` (3-param) or `InductiveCasePath<` (3-param). Update if present.

8. Run `BuildProject`. Zero warnings.

9. Run `RunAllTests`. All pass.

### Checklist

- [x] All new public symbols have DocC documentation comments
- [x] Key reference documents in CLAUDE.md overview table updated (no stale type or namespace names)
- [x] `/context-review` run; all Must-fix items resolved
- [x] Stale skill references removed from CLAUDE.md
- [x] New skills created via `skill-creator` if warranted; CLAUDE.md updated
- [x] CHANGELOG `0.2.6` section written with Added/Removed/Changed/Notes entries
- [x] CHANGELOG entries verified for Phases 1–5; missing entries added
- [x] Overall-progress tables in CHANGELOG.md updated
- [x] No export declarations reference deleted types (grep verified)
- [x] Final `BuildProject` clean, zero warnings
- [x] Final `RunAllTests` pass
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` (low effort) passed on all modified files

---

## Phase 7 — Commit & Tag

### Goal

Commit all Plan 2.6 work and tag `0.2.6` on the master merge commit.

### Interfaces

None — this phase produces no new Swift types or files.

### Prerequisites

- Phase 6 checklist all `[x]`

### Steps

1. Run `/git-commit` — pre-flight checks, staged diff review, commit message.
2. Run `/git-push` — push branch to remote.
3. Run `/gh-pr-create` — create PR targeting `master`.
4. Run `/gh-pr-review` — confirm CI green and code review passing.
5. Run `/gh-pr-merge` — merge to `master`; tag `0.2.6` on the merge commit.
6. Run `/phase-ledger` — record all phases complete.

### Checklist

- [x] `git-commit` pre-flight passed; commit created
- [x] Branch pushed to remote
- [x] PR created
- [x] CI green; `gh-pr-review` passed
- [x] PR merged to `master`
- [x] Annotated tag `0.2.6` on `master` merge commit
- [x] `phase-ledger` updated

---

## Open Questions

None.
