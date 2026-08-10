# InductiveTraversal

> **Release:** patch
> **Landed:** 0.4.16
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



---

## Phase `phase-1` — [x]

> **Depends on:** phase-0



---

## Phase `phase-2` — [x]

> **Depends on:** phase-1



---

## Phase `phase-3` — [x]

> **Depends on:** phase-2



---

## Phase `phase-4` — [x]

> **Depends on:** phase-3



---

## Phase `phase-5` — [x]

> **Depends on:** phase-4



---

## Phase `phase-6` — [x]

> **Depends on:** phase-5



---

## Phase `phase-7` — [x]

> **Depends on:** phase-6
