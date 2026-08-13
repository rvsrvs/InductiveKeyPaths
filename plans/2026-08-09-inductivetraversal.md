# InductiveTraversal

> **Release:** patch
> **Landed:** 0.4.17
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

This plan adds `InductiveTraversal` — the fan-out optic family — on the zero-heap foundation
established by Plans 4a, 4b, and 4c. A traversal focuses on zero-or-more elements of a
`Root` value: a `Leaf` step navigates directly to a `[Value]` array field; a `Branch` step
navigates through a product field and delegates to a recursive tail. The plan adds a new
`InductiveTraversal` library target, the `Traversal` protocol in `OpticHierarchy` (enabling
the lens-as-traversal relationship), `@Traversal` and `#inductiveTraversal` macros, formal
traversal laws T1–T4 restated in terms of `forEach`, and a cross-family `isSuperpath` test
that closes bug 6794a2c.

### Delivered vs. deferred

| | Prior plan end state (0.4.13) | This plan end state |
|---|---|---|
| Lenses | `@Lens` macro with pass-pipeline; `InductiveWritableKeyPath` stack-only | Unchanged; `InductiveWritableKeyPath` gains `Traversal` conformance |
| Prisms | `@Prism` with zero-heap `PrismExtract` witnesses; `InductiveCasePath` stack-only | Unchanged |
| Traversals | `TraversalOperations` protocol stub in `KeyPathAlgebra`; no concrete type | `InductiveTraversal.Leaf`/`Branch` structs; `forEach`, `setAll`, `over`; `@Traversal` macro; `#inductiveTraversal` |
| Mixed algebra | `isSuperpath`/`isSubpath` on `KeyPathOperations`/`CasePathOperations` | Cross-family `isSuperpath` verified for `InductiveWritableKeyPath` ↔ `InductiveTraversal` (closes 6794a2c) |

### Unchanged behaviors

- All existing `InductiveKeyPath`, `InductiveWritableKeyPath`, `InductiveCasePath`,
  `NonCopyable*` struct constructors and elimination forms remain source-identical and stack-only.
- Path algebra operators (`~=`, `>=~`, `<=~`, `>~`, `<~`, `isSuperpath`, `isSubpath`) are unchanged.
- `@Lens`, `@Prism`, `@GADT`, `@BorrowedInduction`, `@BorrowedWitness` macro expansion
  outputs remain byte-for-byte identical to their pre-plan snapshots.
- `GADTMacroPasses` pass pipeline is unchanged; traversal uses it as-is.
- `EmbeddedGADTSmoke` target builds cleanly after every phase.

---

## Non-Goals

- `getAll(_:) -> [Value]` — heap-allocating; stays deferred. `forEach` is the read primitive.
- Nested traversals (traversal ∘ traversal, O(n×m) foci) — deferred; requires multi-focus branch steps.
- `Set<Value>` and custom `RangeReplaceableCollection` leaf steps — leaf is pinned to `[Value]`; generalisation deferred.
- Polymorphic traversal (`PTraversal<S,T,A,B>`) — deferred.
- Cross-family `then` composition table (lens ∘ traversal → traversal) — Plan 6.
- `AffineTraversal` — Plan 5.
- No new external `Package.swift` dependencies — only a new internal `InductiveTraversal` target.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `@GADT` pass pipeline needs a traversal-specific pass for the `Signature` enum | Med | Benchmark macro expansion time on `GADTExamples` before and after Phase 1; fall back to direct expansion if overhead exceeds 10% |
| `setAll` cardinality mismatch (T3) is unenforced statically | Low | Document as a precondition in DocC; `#if DEBUG` `fatalError` on mismatch (D5); release undefined behavior matches `Array` subscript contract |
| `InductiveWritableKeyPath: Traversal` conditional conformance triggers 046f4a5 limitation | Low | Use unconditional concrete extension on `InductiveWritableKeyPath.Leaf`/`Branch` (same strategy as `PrismExtract`); no conditional conformance needed |
| Snapshot re-records accumulate in Phases 4–5 and stall progress | Med | Re-record MacroTesting snapshots in the same phase commit as the triggering change; never defer |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated
- `-warnings-as-errors` on all targets — warnings are build failures
- No `Combine` — `async`/`await` only
- No force unwraps
- No `@escaping` closures outside macro targets (see `coding-standards`)
- Stack-only invariant — `InductiveTraversal.Leaf`/`Branch` are struct types; no heap allocation introduced
- `#inductiveTraversal` must declare `InductiveTraversal.Leaf<Root, Value>` as its return type (concrete expansion type; `some Protocol` prohibited in freestanding macro declarations)
- `setAll` cardinality mismatch: `#if DEBUG` `fatalError`, release undefined behavior

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | `forEach` over `getAll` as the read primitive | `getAll(_:) -> [Value]` heap-allocates; violates the stack-only invariant and Embedded compatibility | `getAll` (spec original), `forEach` CPS (forward stub), both | `forEach` only; `getAll` deferred |
| D2 | New `InductiveTraversal` library target | Same module structure as `InductiveKeyPath`/`InductiveCasePath`; `TypeFamilies` is its only dependency | Internal-to-existing-target (no Package.swift change) vs. own target | New target — explicit user approval obtained |
| D3 | `Traversal` protocol in scope | Establishes the lens-as-traversal relationship required by the optic hierarchy | Defer to Plan 5 vs. deliver here alongside the concrete types | In scope — `Traversal` protocol + `InductiveWritableKeyPath: Traversal` in Phase 3 |
| D4 | Traversal laws as formal T1–T4 with `forEach` | Original spec used `getAll`; plan uses `forEach` | Restate with `forEach`-based capture vs. empirical-only | Formal T1–T4 restated; `forEach` acts as the observable read side |
| D5 | `setAll` cardinality mismatch contract | Count mismatch is a caller precondition violation; statically unenforced | `fatalError` always, `fatalError` debug only, silent truncate, `throws` | `#if DEBUG` `fatalError`; release undefined behavior (Array subscript contract) |
| D6 | `#inductiveTraversal` return type | Swift prohibits `some Protocol` in freestanding macro declarations | `InductiveTraversal.Leaf<Root, Value>` (concrete) vs. `AnyInductiveTraversalElement` (existential) | Concrete `InductiveTraversal.Leaf<Root, Value>` — no existential overhead, matches `#inductiveWritable` pattern |

### D1 — `forEach` over `getAll`

The forward stub in `Sources/KeyPathAlgebra/TraversalOperations.swift` already committed to
`forEach(_:_:)` with an explicit note that `getAll(_:) -> [Value]` is intentionally omitted
as heap-allocating. The CPS visitor pattern is Embedded-compatible and preserves the stack-only
invariant. `getAll` can be built on top of `forEach` at any call site using a local capture,
but the library should not mandate the allocation.

```swift
// forEach — zero-heap CPS read
path.forEach(root) { value in
    process(value)   // value delivered on the stack; no intermediate [Value] created
}

// getAll — caller opts into heap when needed
var values: [Value] = []
path.forEach(root) { values.append($0) }  // explicit, visible allocation
```

### D2 — New `InductiveTraversal` library target

`InductiveTraversal` depends only on `TypeFamilies` (for `HopSequence`, `StructuralProduct`,
`PathHopID`) and `InductiveKeyPath` (for `TraversalOperations`, the forward stub). It is
added as a library product in `Package.swift` — the same structure as `InductiveKeyPath` and
`InductiveCasePath`. The macro targets (`OpticsMacros`) gain a conditional import of
`InductiveTraversal` only for the `@Traversal` macro expansion.

### D3 — `Traversal` protocol in scope

The `Traversal` protocol expresses the abstract optic interface that both
`InductiveTraversal.Leaf`/`Branch` and `InductiveWritableKeyPath.Leaf`/`Branch` conform to.
Without it, the lens-as-traversal relationship is unverifiable and cross-family composition
in Plan 6 has no protocol anchor.

```swift
public protocol Traversal<Root, Value> {
    associatedtype Root
    associatedtype Value
    func forEach(_ root: Root, _ body: (Value) -> Void)
    func setAll(_ root: inout Root, _ values: [Value])
    func over(_ root: inout Root, _ f: (inout Value) -> Void)
}

// InductiveWritableKeyPath.Leaf: Traversal
// forEach returns the single focus; setAll calls set; over calls modify.
```

### D4 — Traversal laws T1–T4 restated with `forEach`

The original spec defined laws using `getAll`. With `forEach` as the read primitive, the laws
are restated using a `capture` helper (`var vs = [Value](); path.forEach(root) { vs.append($0) }`)
that makes the observable behavior explicit:

```text
T1  capture(setAll(root, capture(root))) == capture(root)   [setAll ∘ capture is identity on foci]
T2  setAll(setAll(root, vs), vs) == setAll(root, vs)         [setAll is idempotent on same values]
T3  capture(setAll(root, values)).count == capture(root).count  [cardinality preserved]
T4  capture(setAll(root, values)) == values                  [when values.count == capture(root).count]
```

### D5 — `setAll` cardinality mismatch

Law T3 states that `setAll` preserves cardinality. When the caller violates this (passes an
array of wrong length), the result is undefined behavior — the same contract `Array`'s
subscript uses. In debug builds a `#if DEBUG` `fatalError` catches violations early:

```swift
func setAll(_ root: inout Root, _ values: [Value]) {
    #if DEBUG
    let expected = { var n = 0; self.forEach(root) { _ in n += 1 }; return n }()
    precondition(values.count == expected, "setAll: values.count \(values.count) ≠ focus count \(expected)")
    #endif
    root[keyPath: step] = values
}
```

### D6 — `#inductiveTraversal` return type

Following the `#inductiveWritable` precedent (which returns
`InductiveWritableKeyPath.Leaf<Root, Value>`), `#inductiveTraversal` returns
`InductiveTraversal.Leaf<Root, Value>` — the concrete expansion type. No existential boxing,
no `any`-wrapping, and the return type unambiguously documents what the macro expands to.
`AnyInductiveTraversalElement` is not introduced in this plan.

---

## Architectural Notes

`InductiveTraversal` follows the GADT-family invariant: all stored data is stack-allocated
(`WritableKeyPath` values are pointer-sized; the recursive `Induction` witness is a value
type carrying a vtable reference). The `Traversal` protocol is placed in `OpticHierarchy`
(not `InductiveTraversal`) so it can be adopted by both the new traversal family and the
existing lens family without a circular import. `TraversalOperations` (the `@BorrowedWitness`
operations protocol) remains in `KeyPathAlgebra`; the `Traversal` protocol (the plain optic
protocol) lives in `OpticHierarchy`. Cross-family `isSuperpath` correctness relies on the
`HopSequence` / `PathHopID` infrastructure from Plan 4a and requires no new mechanism.

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| `InductiveTraversal` target in `Package.swift` | 1 | Add target; update `OpticsMacros` import | `BuildProject` |
| `Leaf`/`Branch` structs + `Match` discriminator | 1 | `@GADT` on `Signature`; `components: Components` | `XcodeRefreshCodeIssuesInFile` |
| `forEach`, `setAll`, `over`, `Equatable`, `Hashable` | 2 | `+Conformances.swift`; D5 precondition | `BuildProject` |
| `Traversal` protocol + `InductiveWritableKeyPath: Traversal` | 3 | `OpticHierarchy`; concrete extensions on Leaf/Branch | `BuildProject` |
| `@Traversal` macro + `#inductiveTraversal` | 4 | `OpticsMacros` pass; snapshot tests | MacroTesting suite |
| Traversal laws T1–T4 | 5 | `InductiveTraversalLawTests.swift` | `RunAllTests` |
| Cross-family `isSuperpath` (closes 6794a2c) | 5 | `CrossFamilyAlgebraTests.swift` | `RunAllTests` |
| DocC + CHANGELOG + `InductiveTraversalElement` | 6 | Exports phase | `context-review` |

---

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-0 | [x] complete |
| phase-1 | [x] complete |
| phase-2 | [x] complete |
| phase-3 | [x] complete |
| phase-4 | [x] complete |
| phase-5 | [x] complete |
| phase-6 | [x] complete |
| phase-7 | [x] complete |

---

## Phase `phase-0` — [x]

> **Depends on:** _none (root)_

### Goal

Verify the tree is clean and the branch is rebased on `origin/master` before Phase 1.

### Prerequisites

All prior plans (0.4.14 baseline) final phase checklist `[x]`.

> Judge: exempt — housekeeping phase has no testable unit.

### Steps

1. Run `git status` — confirm no untracked or modified files.
2. If any leftover files exist, stage and commit them with message:
   `Plan 2026-08-09-inductivetraversal · Phase 0 — Housekeeping`.
3. Confirm working tree is clean. Do **not** create a release tag.

### Checklist

- [x] Working tree clean after this phase
- [x] No annotated release tag created

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

### Goal

Add the `InductiveTraversal` library target to `Package.swift` and implement the `@GADT`-generated
`Leaf`/`Branch` structs, `Match` discriminator, and `components: Components` associated type.

### Interfaces

- **Consumes:** `TypeFamilies.HopSequence`, `TypeFamilies.StructuralProduct`, `TypeFamilies.PathHopID`, `TraversalOperations` (forward stub in `KeyPathAlgebra`), `@GADT` macro, `GADTMacroPasses` pass pipeline
- **Produces:** `InductiveTraversal.Leaf<Root, Value>`, `InductiveTraversal.Branch<Root, Next, Tail>`, `InductiveTraversal.Match`, `InductiveTraversal.Induction`, `InductiveTraversalElement` typealias (created here; `public` access audited in Phase 6)

### Prerequisites

Phase 0 checklist all `[x]`.

### Judge

- `InductiveTraversal.Leaf(step:)` initialiser compiles and the stored `step` property is accessible — confirms struct shape.
- `InductiveTraversal.Branch(step:tail:)` initialiser compiles; `tail.match` dispatches to `.leaf` or `.branch` — confirms recursive `Match` discriminator.

> These must produce compiler errors (RED) before implementation and compile cleanly (GREEN) after.

### Steps

1. Add `InductiveTraversal` library target to `Package.swift` (user approval already obtained):

   ```swift
   .target(
       name: "InductiveTraversal",
       dependencies: ["TypeFamilies", "KeyPathAlgebra"],
       path: "Sources/InductiveTraversal"
   ),
   ```

   Add `InductiveTraversal` to the library product's `targets` array. Add a conditional import
   in `OpticsMacros` for the `@Traversal` macro (Phase 4).

2. Create `Sources/InductiveTraversal/` directory. Add `InductiveTraversal.swift`:

   ```swift
   import TypeFamilies
   import KeyPathAlgebra

   public enum InductiveTraversal {
       @GADT(namespace: InductiveTraversal.self, operations: TraversalOperations.self)
       public enum Signature<Root, Next, Value> {
           case leaf(step: WritableKeyPath<Root, [Value]>)
           case branch(step: WritableKeyPath<Root, Next>, tail: Inductive<Next, Value>)
       }
   }

   public typealias InductiveTraversalElement<Root, Value> = InductiveTraversal.Induction<Root, Value>
   ```

3. Confirm `@GADT` generates `Leaf`/`Branch` structs, `Match` enum, `Induction` protocol,
   `components: Components` (where `Components: HopSequence`), and `match: Match` on each case struct.

4. If the `@GADT` pass pipeline needs a traversal-specific pass: benchmark macro expansion on
   `GADTExamples`; if overhead > 10%, fall back to direct `MemberMacro` expansion and record
   the decision in the Decision Log.

### Checklist

- [x] `InductiveTraversal` target added to `Package.swift`
- [x] `Sources/InductiveTraversal/InductiveTraversal.swift` exists
- [x] `InductiveTraversal.Leaf<Root, Value>` and `InductiveTraversal.Branch<Root, Next, Tail>` generated by `@GADT`
- [x] `InductiveTraversal.Match` discriminator generated
- [x] `components: Components` where `Components: HopSequence` present on both case structs
- [x] `InductiveTraversalElement` typealias compiles
- [x] `EmbeddedGADTSmoke` target still builds cleanly
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

### Goal

Implement `forEach`, `setAll`, `over`, `Equatable`, and `Hashable` on `InductiveTraversal.Leaf`
and `InductiveTraversal.Branch` in `+Conformances.swift`.

### Interfaces

- **Consumes:** `InductiveTraversal.Leaf`, `InductiveTraversal.Branch` (Phase 1)
- **Produces:** `forEach`, `setAll`, `over` on `Leaf` and `Branch`; `Equatable` and `Hashable` conformances; `TraversalOperations` fully satisfied

### Prerequisites

Phase 1 checklist all `[x]`.

### Judge

- `InductiveTraversal.Leaf(step: \\.members).forEach(org) { _ in }` compiles and visits each member — confirms `forEach` on Leaf.
- `var org = org; InductiveTraversal.Branch(step: \\.dept, tail: leafPath).setAll(&org, newMembers)` mutates `org` — confirms `setAll` through Branch.

> These must produce compiler errors (RED) before implementation and compile/run correctly (GREEN) after.

### Steps

1. Create `Sources/InductiveTraversal/InductiveTraversal+Conformances.swift`:

   ```swift
   // MARK: - Leaf

   public extension InductiveTraversal.Leaf {
       func forEach(_ root: Root, _ body: (Value) -> Void) {
           root[keyPath: step].forEach(body)
       }

       func setAll(_ root: inout Root, _ values: [Value]) {
           #if DEBUG
           var expected = 0
           forEach(root) { _ in expected += 1 }
           precondition(
               values.count == expected,
               "setAll: values.count \(values.count) ≠ focus count \(expected)"
           )
           #endif
           root[keyPath: step] = values
       }

       func over(_ root: inout Root, _ f: (inout Value) -> Void) {
           for i in root[keyPath: step].indices {
               f(&root[keyPath: step][i])
           }
       }

       static func == (lhs: Self, rhs: Self) -> Bool { lhs.step == rhs.step }
       func hash(into hasher: inout Hasher) { hasher.combine(step) }
   }

   // MARK: - Branch

   public extension InductiveTraversal.Branch {
       func forEach(_ root: Root, _ body: (Value) -> Void) {
           tail.forEach(root[keyPath: step], body)
       }

       func setAll(_ root: inout Root, _ values: [Value]) {
           tail.setAll(&root[keyPath: step], values)
       }

       func over(_ root: inout Root, _ f: (inout Value) -> Void) {
           tail.over(&root[keyPath: step], f)
       }

       static func == (lhs: Self, rhs: Self) -> Bool {
           lhs.step == rhs.step && lhs.tail == rhs.tail
       }
       func hash(into hasher: inout Hasher) { hasher.combine(components) }
   }
   ```

2. Confirm `TraversalOperations` (`forEach` + `components` + `match`) is fully satisfied on
   both `Leaf` and `Branch` — no unimplemented requirements.

### Checklist

- [x] `forEach` implemented on `Leaf` and `Branch`
- [x] `setAll` implemented with `#if DEBUG` cardinality precondition
- [x] `over` implemented on `Leaf` and `Branch`
- [x] `Equatable` conformances satisfied (`==` on both structs)
- [x] `Hashable` conformances satisfied (`hash(into:)` on both structs)
- [x] `TraversalOperations` fully satisfied (no compiler warnings about unimplemented requirements)
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

### Goal

Add the `Traversal` protocol to the `InductiveKeyPath` module (D8) and make `InductiveWritableKeyPath.Leaf` and
`InductiveWritableKeyPath.Branch` conform to it, establishing that every lens is a traversal.

### Interfaces

- **Consumes:** `InductiveTraversal.Leaf`/`Branch` (Phase 2); `InductiveWritableKeyPath.Leaf`/`Branch` (prior plans)
- **Produces:** `Traversal` protocol (in `InductiveKeyPath` module, D8); `InductiveTraversal.Leaf: Traversal`, `InductiveTraversal.Branch: Traversal`, `InductiveWritableKeyPath.Leaf: Traversal`, `InductiveWritableKeyPath.Branch: Traversal`

### Prerequisites

Phase 2 checklist all `[x]`.

### Judge

- `func assertIsTraversal<T: Traversal>(_ t: T) {}; assertIsTraversal(memberTraversal)` compiles — confirms `InductiveTraversal.Leaf: Traversal` (uses generics, not existential boxing).
- `func assertIsTraversal<T: Traversal>(_ t: T) {}; assertIsTraversal(deptLens)` compiles — confirms `InductiveWritableKeyPath: Traversal`.

> These must produce compiler errors (RED) before implementation and compile correctly (GREEN) after.

### Steps

1. Add `Traversal` protocol to `Sources/InductiveKeyPath/Traversal.swift` (new file in the `InductiveKeyPath` module; see D8):

   ```swift
   public protocol Traversal<Root, Value> {
       associatedtype Root
       associatedtype Value
       func forEach(_ root: Root, _ body: (Value) -> Void)
       func setAll(_ root: inout Root, _ values: [Value])
       func over(_ root: inout Root, _ f: (inout Value) -> Void)
   }
   ```

2. Add `InductiveTraversal.Leaf: Traversal` and `InductiveTraversal.Branch: Traversal`
   conformances in `InductiveTraversal+Conformances.swift` (methods already implemented in
   Phase 2 — add the `: Traversal` annotation to the extension declaration).

3. Add `InductiveWritableKeyPath.Leaf: Traversal` and `InductiveWritableKeyPath.Branch: Traversal`
   conformances in `InductiveWritableKeyPath+Traversal.swift` (new file in `InductiveKeyPath` target):

   ```swift
   extension InductiveWritableKeyPath.Leaf: Traversal {
       public func forEach(_ root: Root, _ body: (Value) -> Void) { body(root[keyPath: step]) }
       public func setAll(_ root: inout Root, _ values: [Value]) {
           precondition(values.count == 1, "setAll on a Lens: exactly one value required")
           root[keyPath: step] = values[0]
       }
       public func over(_ root: inout Root, _ f: (inout Value) -> Void) { f(&root[keyPath: step]) }
   }
   extension InductiveWritableKeyPath.Branch: Traversal {
       public func forEach(_ root: Root, _ body: (Value) -> Void) { tail.forEach(root[keyPath: step], body) }
       public func setAll(_ root: inout Root, _ values: [Value]) { tail.setAll(&root[keyPath: step], values) }
       public func over(_ root: inout Root, _ f: (inout Value) -> Void) { tail.over(&root[keyPath: step], f) }
   }
   ```

4. Confirm the `InductiveKeyPath` module does not import `InductiveTraversal` — `Traversal`
   is defined in `InductiveKeyPath`, and `InductiveTraversal` accesses it transitively via
   `KeyPathAlgebra` → `InductiveKeyPath`. The dependency arrow is `InductiveTraversal` →
   `KeyPathAlgebra` → `InductiveKeyPath`, never the reverse. (D8)

### Checklist

- [x] `Traversal` protocol added to `Sources/InductiveKeyPath/Traversal.swift`
- [x] `InductiveTraversal.Leaf: Traversal` and `InductiveTraversal.Branch: Traversal` declared
- [x] `InductiveWritableKeyPath.Leaf: Traversal` and `InductiveWritableKeyPath.Branch: Traversal` declared
- [x] `InductiveKeyPath` module does not import `InductiveTraversal` (no circular dependency; D8)
- [x] `EmbeddedGADTSmoke` still builds cleanly
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

### Goal

Implement the `@Traversal` attached macro (generates hop token + `DependentTypes` conformance
for a `[Value]`-typed stored property) and the `#inductiveTraversal` freestanding term-former
macro (produces an `InductiveTraversal.Leaf` inline). Add macro snapshot tests.

### Interfaces

- **Consumes:** `InductiveTraversal.Leaf` (Phase 1); `GADTMacroPasses` pass pipeline (Plan 4c)
- **Produces:** `@Traversal` attached macro; `#inductiveTraversal(_:)` freestanding macro; hop-token generation for traversal properties; MacroTesting snapshots

### Prerequisites

Phase 3 checklist all `[x]`.

### Judge

- `@Traversal var members: [Member]` on `Organization` expands — snapshot matches expected output (hop token `MembersHop`, `MembersPath: DependentTypes` with `InductiveTraversal.Leaf` value).
- `#inductiveTraversal(\Organization.members)` produces an `InductiveTraversal.Leaf<Organization, Member>` — confirmed by type-check, no `any`-wrapping.

> These must produce compiler errors or wrong snapshots (RED) before implementation and produce correct snapshots (GREEN) after.

### Steps

1. Declare `@Traversal` in `Sources/OpticsMacros/`:

   ```swift
   @attached(extension, conformances: DependentTypes, names: arbitrary)
   public macro Traversal() = #externalMacro(module: "OpticsMacros", type: "TraversalMacro")
   ```

   Implement `TraversalMacro` in `Sources/OpticsMacros/TraversalMacro.swift` using the
   `GADTMacroPasses` pipeline. The macro:
   - Validates that the annotated property has type `[Element]` (or `Array<Element>`).
   - Generates a zero-byte `{PropertyName}Hop` enum (hop token).
   - Generates a `{PropertyName}Path: DependentTypes` struct conformance with
     `typealias D = InductiveTraversal.Leaf<Root, Element>` and a `static let value` using
     `WritableKeyPath`.
   - Records `PathHopID(ObjectIdentifier({PropertyName}Hop.self))` as the `components` argument.

2. Declare `#inductiveTraversal` in `Sources/OpticsMacros/`:

   ```swift
   @freestanding(expression)
   public macro inductiveTraversal<Root, Value>(
       _ keyPath: WritableKeyPath<Root, [Value]>
   ) -> InductiveTraversal.Leaf<Root, Value> =
       #externalMacro(module: "OpticsMacros", type: "InductiveTraversalMacro")
   ```

   Implement `InductiveTraversalMacro` — it constructs an `InductiveTraversal.Leaf(step: keyPath)`
   expression. Return type is the concrete `InductiveTraversal.Leaf<Root, Value>` (D6).

3. Add MacroTesting snapshot tests in `Tests/OpticsMacrosTests/TraversalMacroTests.swift`:
   - `@Traversal var members: [Member]` expansion snapshot
   - `#inductiveTraversal(\Organization.members)` type-check and expansion snapshot

4. Re-record snapshots in this phase's commit — do not defer.

### Checklist

- [x] `@Traversal` macro declared and implemented
- [x] `#inductiveTraversal` macro declared with concrete `InductiveTraversal.Leaf<Root, Value>` return type
- [x] Hop-token (`{PropertyName}Hop`) and `DependentTypes` conformance generated correctly
- [x] MacroTesting snapshot tests written and recorded for both macros
- [x] Snapshot files committed in the same phase commit
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

### Goal

Write the traversal law suite (T1–T4), `over` mutation tests, and the cross-family `isSuperpath`
test that closes bug 6794a2c.

### Interfaces

- **Consumes:** `InductiveTraversal.Leaf`/`Branch` (Phase 2); `Traversal` protocol (Phase 3); `@Traversal`/`#inductiveTraversal` macros (Phase 4)
- **Produces:** `InductiveTraversalLawTests.swift`; `CrossFamilyIsSuperpathTests.swift` entries for traversal ↔ writable-key-path; bug 6794a2c closed

### Prerequisites

Phase 4 checklist all `[x]`. Remove the `deferred` label from bug 6794a2c before starting work:
`git bug bug label rm 6794a2c deferred`.

### Judge

> Verified by: `InductiveTraversalLawTests.swift` in the `RunAllTests` suite — all T1–T4 law
> assertions and the `over` mutation test must pass (GREEN) before the phase is marked complete.

### Steps

1. Register the test target in `Package.swift`:

   ```swift
   .testTarget(
       name: "InductiveTraversalTests",
       dependencies: ["InductiveTraversal"],
       path: "Tests/InductiveTraversalTests"
   ),
   ```

2. Create `Tests/InductiveTraversalTests/InductiveTraversalLawTests.swift`.

   Use a canonical example type (e.g. `Organization` with `@Traversal var members: [Member]` and a nested `@Lens var department: Department` branch). Declare the `capture` helper inside the `@Suite` struct to avoid a top-level free function (coding-standards §2.4):

   ```swift
   @Suite struct InductiveTraversalLawTests {
       // Helper inside @Suite avoids a top-level free function (coding-standards §2.4)
       private func capture<Root, Value>(_ path: some TraversalOperations<Root, Value>, _ root: Root) -> [Value] {
           var vs: [Value] = []
           path.forEach(root) { vs.append($0) }
           return vs
       }

       // T1: capture(setAll(root, capture(root))) == capture(root)
       @Test func t1_setAllCaptureIsIdentityOnFoci() { ... }

       // T2: setAll(setAll(root, vs), vs) == setAll(root, vs)
       @Test func t2_setAllIsIdempotent() { ... }

       // T3: capture(setAll(root, values)).count == capture(root).count
       @Test func t3_cardinalityPreserved() { ... }

       // T4: capture(setAll(root, values)) == values (when counts match)
       @Test func t4_setAllRoundTrip() { ... }

       // over mutation
       @Test func over_mutatesInPlace() { ... }
   }
   ```

3. Add a cross-family `isSuperpath` test to `Tests/KeyPathAlgebraTests/CrossFamilyIsSuperpathTests.swift`
   (file already exists on disk):

   ```swift
   @Test func crossFamily_traversalIsSuperpath_of_writableKeyPath() {
       // A traversal path and a writable-key-path navigating to the same array field
       // must report isSuperpath correctly based on PathHopID token identity.
   }
   ```

4. Close bug 6794a2c via `git bug bug label new 6794a2c closed` after the cross-family test passes.

### Checklist

- [x] `InductiveTraversalTests` test target registered in `Package.swift`
- [x] `InductiveTraversalLawTests.swift` written; T1–T4 pass (helper inside `@Suite` struct)
- [x] `over` mutation test passes
- [x] Cross-family `isSuperpath` test added to `CrossFamilyIsSuperpathTests.swift` and passes
- [x] Bug 6794a2c `deferred` label removed; `closed` label applied after cross-family test passes
- [x] Verified by: `RunAllTests` — zero failures
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

### Goal

Finalise the public API surface, update documentation, and record the CHANGELOG entry.

### Prerequisites

Phase 5 checklist all `[x]`.

> Judge: exempt — documentation and export phase.

### Steps

1. Audit `Sources/InductiveTraversal/` — add `public` to any type or member that belongs in
   the public API. Confirm `InductiveTraversalElement` typealias is public.
2. Add DocC documentation comments on all new public symbols:
   - `InductiveTraversal.Leaf`: summary, `step` property, `forEach`/`setAll`/`over`
   - `InductiveTraversal.Branch`: summary, `step`/`tail`, recursive semantics
   - `Traversal` protocol: summary, traversal laws T1–T4 in the doc comment
   - `@Traversal`: summary, expected expansion example
   - `#inductiveTraversal`: summary, return type note (concrete `Leaf`, not existential)
3. Update `Vision.md` §5 "InductiveTraversal | collection step | fan-out | Plan 4" row to
   reflect the delivered state (no longer deferred).
4. Run `/context-review`; resolve all Must-fix items before proceeding.
5. Add CHANGELOG entries for Phases 1–5 under a new `## [Unreleased]` section.
6. Update the Evolution series progress table in `CHANGELOG.md` for Plan 4 / InductiveTraversal.

### Checklist

- [x] All new public symbols have DocC comments
- [x] `Vision.md` Plan 4 row updated (no longer deferred)
- [x] `InductiveTraversalElement` typealias is public (created Phase 1; access audited here)
- [x] `/context-review` run; all Must-fix items resolved
- [x] CHANGELOG entries added for all phases
- [x] Evolution table updated
- [x] N/A: CLAUDE.md optic-family overview table update — no such table exists; Vision.md row covers this
- [x] N/A: New skills created via `skill-creator` — this plan adds no new skills
- [x] N/A: Stale skill references removed from CLAUDE.md — no skills added or renamed
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-7` — [x]

> **Depends on:** phase-6

### Goal

Create the plan-final commit on the feature branch. The annotated release tag is not created
here — it is computed at land from the `Release: minor` header and `origin`'s max tag.

### Prerequisites

Phase 6 checklist all `[x]`.

> Judge: exempt — commit phase has no testable unit.
> Gate: exempt — commit-only phase, all code gates passed in prior phases.

### Steps

1. `git status` — confirm working tree is clean (or only intentional final files).
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan 2026-08-09-inductivetraversal · Phase 7 — Commit & Tag

   Delivers InductiveTraversal: Leaf/Branch structs (@GADT), forEach/setAll/over
   conformances, Traversal protocol, InductiveWritableKeyPath: Traversal, @Traversal
   and #inductiveTraversal macros, traversal laws T1–T4, cross-family isSuperpath
   test (closes 6794a2c).
   Release kind: minor (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on the feature branch.

### Checklist

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** minor` and `> **Landed:** _assigned at land_`
