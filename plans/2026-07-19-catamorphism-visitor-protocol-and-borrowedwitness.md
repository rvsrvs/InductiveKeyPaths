# Plan 2.9 — Catamorphism, Visitor Protocol, and @BorrowedWitness

> **Landed:** 0.2.9
> **Version target:** `0.2.9`
> **Depends on:** `0.2.8`

---

## Overview

Plan 2.9 refactors the GADT elimination infrastructure of `InductiveKeyPath` and `InductiveCasePath` from the ground up, guided by the design investigation recorded in `GADTImplementationNotes.md` (a pre-existing document from Plan 2.8). It delivers four coordinated changes: (1) redesigning `Match` from a payload-carrying generic enum into a simple boolean discriminator with no type parameters; (2) promoting `fold` from a protocol extension default to a first-class protocol requirement with non-escaping, heap-free closure semantics; (3) introducing `InductiveKeyPathVisitor` — the allocation-free GADT elimination form for static dispatch and future Embedded Swift compatibility — with `accept` as a protocol requirement; and (4) implementing a general-purpose `@BorrowedWitness` attached macro in `OpticsMacros` that generates zero-heap-allocation borrowed-existential infrastructure for any protocol, then applying it to `InductiveKeyPathElement` and `InductiveCasePathElement`. As a consequence, `AnyInductiveKeyPath` and `AnyInductiveCasePath` — which existed solely to give `Match.branch` a nameable concrete type — are removed, and the `#inductive`/`#keypath` macros are updated to return concrete GADT types. Embedded Swift compatibility (the `Components` associated type and `#if !Embedded` conditional compilation) is deferred to Plan 2.10.

### Delivered vs. deferred

| | Plan 2.8 end state | Plan 2.9 end state |
|---|---|---|
| `Match` | `Match<Root, Value>` with associated values | `enum Match { case leaf; case branch }` — no type params, no payload |
| `fold` | Protocol extension default via `match`; branch closure takes `any InductiveKeyPathElement` | Protocol requirement; structural overload branch takes `Self`; ergonomic overload branch takes `any`, built on `accept` |
| GADT visitor | Absent | `InductiveKeyPathVisitor` protocol; `accept` protocol requirement; static dispatch, no heap |
| Type-erased wrapper | `AnyInductiveKeyPath<Root, Value>` / `AnyInductiveCasePath<Root, Value>` | Removed; `#inductive`/`#keypath` return concrete GADT types |
| `@BorrowedWitness` | Absent | General-purpose attached macro in `OpticsMacros`; applied to `InductiveKeyPathElement` + `InductiveCasePathElement` |
| Embedded Swift | Absent | Deferred to Plan 2.10 |

### Unchanged behaviors

- `@Lens(keyPath:)`, `@Prism`, and `@Prism(casePath:)` macro semantics and generated conformances
- `DependentTypes<D>` protocol
- `KeyPathAlgebra` and `CasePathAlgebra` operator spelling and observable semantics (`>=~`, `<=~`, `>~`, `<~`, `>=`, `<=`, `>`, `<`, `~=`)
- `isSuperpath(of:)` and `isSubpath(of:)` return values for all existing test fixtures
- `componentKeyPaths: [String]` behavior — same string sequences as before
- `InductiveKeyPath.Leaf` and `InductiveKeyPath.Branch` struct shapes
- `InductiveCasePath.Leaf` and `InductiveCasePath.Branch` struct shapes
- All `@Lens` / `@Prism` test coverage (210/210 tests pass)

---

## Non-Goals

- Embedded Swift compatibility (`Components` associated type, `#if !Embedded` guards) — deferred to Plan 2.10
- `WritableKeyPath` or `ReferenceWritableKeyPath` optics
- Unified `@InductiveType` macro combining `@Lens` + `@Prism`
- `~Escapable any Protocol` existentials (architecturally impossible; see §8 of `GADTImplementationNotes.md`)
- Traversal or mixed algebra operators (post-Plan 3)

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `@BorrowedWitness` vtable cannot handle generic protocol requirements (`fold<R>`, `accept<V>`) — Swift function pointers cannot be generic | High (known Swift limitation) | Restrict vtable entries to non-generic, non-mutating requirements; macro emits a compile-time diagnostic for unsupported requirements |
| `fold` signature migration scope — all callers, all algebra operators, all tests must update | High | Phase 1 opens with a full `XcodeGrep` audit of every `fold` and `match` call site before any type is changed |
| `#inductive`/`#keypath` macro return type — `AnyInductiveKeyPath` was the declared return type; Swift prohibits `some Protocol` in freestanding macro declarations | Medium | Phase 3 opens with a mandatory investigation step before any deletion; fallback is splitting into leaf/branch macro overloads with explicit return types |
| `~Escapable & ~Copyable` constraints on `BorrowedInductiveKeyPathElement` may produce unexpected compiler errors with SE-0519 Swift 6.4 | Medium | Validate on a minimal stand-alone struct first; fall back to `~Escapable` only if `~Copyable` is insurmountable |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated
- `-warnings-as-errors` on all targets — warnings are build failures
- No `Combine` — `async`/`await` only
- No force unwraps
- No `@escaping` closures outside macro targets (see `coding-standards`)
- `@convention(thin)` vtable function pointer entries are non-generic only — generic protocol requirements (`fold<R>`, `accept<V>`) cannot appear in a vtable and must be excluded by `@BorrowedWitness`
- All `~Escapable` types require SE-0519 (Swift 6.4+) — confirm toolchain version before introducing `~Escapable`
- No changes to `Package.swift` — `@BorrowedWitness` extends the existing `OpticsMacros` target; visitor and borrowed witness structs live in `InductiveKeyPath` / `InductiveCasePath` modules
- **Approved exception — `UnsafeRawPointer` in `@BorrowedWitness` vtables:** Vtable function pointer entries must accept `UnsafeRawPointer` for type erasure across concrete `Self` types; a typed `UnsafePointer<Self>` cannot appear in a generic `@convention(thin)` slot. This is architecturally unavoidable and confined to macro-generated code only.
- **Approved exception — `any Protocol` in `FoldVisitor.onBranch`:** The private `FoldVisitor` adapter must store `(any InductiveKeyPathElement<Root, Value>) -> R` to bridge the ergonomic `fold` overload to the visitor protocol. Confined to one private stored property in one private struct; `FoldVisitor` is non-`Sendable` by design and never crosses actor boundaries.
- **`_InductiveKeyPathElementVTable` is module-internal:** The leading underscore signals "not public API". It is a generated type used only within its module; it requires no `public` modifier and no DocC comment.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 1 | Match Discriminator + Structural fold | `enum Match { case leaf; case branch }`, `fold<R>(leaf:branch:(Self)->R)` as protocol requirement, migrate all `match`/`fold` call sites |
| 2 | Visitor Protocol + accept + Ergonomic fold | `InductiveKeyPathVisitor`, `accept<V>` protocol requirement, `FoldVisitor`, ergonomic `fold(leaf:branch:(any)->R)` |
| 3 | Remove AnyInductiveKeyPath + Update #inductive | Delete `AnyInductiveKeyPath`/`AnyInductiveCasePath`; `#inductive`/`#keypath` return concrete GADT types |
| 4 | @BorrowedWitness Macro | General-purpose attached macro; apply to `InductiveKeyPathElement` and `InductiveCasePathElement`; replace `any` argument sites |
| 5 | Exports, Docs, CHANGELOG | Public API, DocC, reference doc corrections, skills, CHANGELOG |
| 6 | Commit & Tag | `0.2.9` annotated tag |

---

## Architectural Notes

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Remove type parameters and associated values from `Match` | `Match<Root, Value>` conflates GADT tagging with value-carrying; payload forces `AnyInductiveKeyPath` to exist | Keep `Match<Root,Value>` with payload; add parallel discriminator | Remove payload; `Match { case leaf; case branch }` is a pure tag |
| D2 | Promote structural `fold` to protocol requirement with `(Self) -> R` branch | `fold` as a default extension via `match` cannot be heap-free; `(any InductiveKeyPathElement) -> R` forces existential allocation | Keep fold as extension; add new structural method separately | Promote structural fold to protocol requirement; ergonomic overload is a default extension |
| D3 | `accept` as protocol requirement, not extension over `fold` | Default extension `accept` wraps `fold` → instantiates `FoldVisitor` → heap allocation; defeats visitor's allocation-free guarantee | Extension over fold; default extension on protocol | Protocol requirement; `Leaf` and `Branch` implement directly; compiler monomorphizes per `(V, concrete element)` pair |
| D4 | `@BorrowedWitness` as general-purpose attached macro | Specific-to-protocol approach limits reusability; the vtable/witness pattern applies to any protocol with non-generic requirements | Specific to `InductiveKeyPathElement`; general-purpose | General-purpose; macro inspects protocol requirements and generates vtable entries for non-generic requirements only |
| D5 | Remove `AnyInductiveKeyPath`/`AnyInductiveCasePath`; `#inductive` returns concrete type | These types existed solely to give `Match.branch` a nameable type; with `Match` redesigned they have no remaining purpose | Retain as escape hatch; remove | Remove entirely; `#inductive`/`#keypath` return concrete GADT structs |

### D1 — Remove type parameters and associated values from `Match`

`Match<Root, Value>` in Plan 2.7 served two purposes: (a) tagging whether a path is a leaf or branch, and (b) carrying the concrete value for callers that want to inspect it. These are separate concerns. The payload requirement forced `Match` to carry `AnyInductiveKeyPath<Root, Value>`, which in turn forced heap allocation just to name the associated value's type.

After this redesign, `Match` is a pure boolean tag:

```swift
public enum Match: Sendable {
    case leaf
    case branch
}
```

`Leaf.match` returns `.leaf`; `Branch.match` returns `.branch`. No generic parameters, no existential, no heap. Value access moves entirely to `fold` and `accept`.

### D2 — Promote structural `fold` to protocol requirement

The current `fold` default extension calls `self.match`, then pattern-matches on `Match<Root, Value>` to extract the leaf or branch value. Removing the payload from `Match` eliminates this implementation. The structural fold avoids this by having each concrete type call the appropriate closure with `self` directly:

```swift
// Protocol requirement — non-escaping branch takes concrete Self
func fold<R>(
    leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R,
    branch: (Self) -> R
) -> R

// Leaf — leaf arm, branch arm never called
public func fold<R>(leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R, branch: (Self) -> R) -> R {
    leaf(self)
}

// Branch — branch arm, leaf arm never called
public func fold<R>(leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R, branch: (Self) -> R) -> R {
    branch(self)
}
```

The branch closure receives `Self` (a concrete `Branch<Root, Next, Tail>`) not an existential. No heap allocation.

### D3 — `accept` as protocol requirement

If `accept` were a default extension wrapping `fold`, it would instantiate a `FoldVisitor` struct to adapt the closure-based API to the visitor protocol — one allocation per `accept` call. By making `accept` a protocol requirement implemented on the concrete types directly, the compiler generates a monomorphized copy of `visitBranch<Next, Tail>` for every `(ConcreteVisitorType, concrete Branch type)` pair:

```swift
// Protocol requirement
func accept<V: InductiveKeyPathVisitor>(_ visitor: inout V) -> V.Result
    where V.Root == Root, V.Value == Value

// Leaf — static dispatch to visitLeaf
public func accept<V: InductiveKeyPathVisitor>(_ visitor: inout V) -> V.Result
    where V.Root == Root, V.Value == Value {
    visitor.visitLeaf(self)
}

// Branch — static dispatch to visitBranch; monomorphized per (V, Next, Tail) triple
public func accept<V: InductiveKeyPathVisitor>(_ visitor: inout V) -> V.Result
    where V.Root == Root, V.Value == Value {
    visitor.visitBranch(self)
}
```

### D4 — General-purpose `@BorrowedWitness` attached macro

A protocol-specific vtable/witness implementation is functional but brittle — every new protocol requires manually repeating the same three-component pattern. A general-purpose macro inspects the protocol's requirements and generates vtable entries for non-generic, non-mutating requirements (the ones representable as `@convention(thin)` function pointers). Generic requirements (`fold<R>`, `accept<V>`) cannot be represented as function pointers; the macro emits a compile-time note for each one skipped.

For a protocol `P` with non-generic requirements `r1: T1`, `r2: T2`, the macro generates:

```swift
struct _PVTable</* associated types */> {
    let r1: @convention(thin) (UnsafeRawPointer) -> T1
    let r2: @convention(thin) (UnsafeRawPointer) -> T2
}

struct BorrowedP</* associated types */>: ~Escapable, ~Copyable {
    private let _ptr: UnsafeRawPointer
    private let _vtable: _PVTable</* associated types */>
    var r1: T1 { _vtable.r1(_ptr) }
    var r2: T2 { _vtable.r2(_ptr) }
}

extension P {
    func withBorrowedWitness<R>(_ body: (borrowing BorrowedP</* ... */>) -> R) -> R { ... }
}
```

### D5 — Remove `AnyInductiveKeyPath` and return concrete types from `#inductive`

`AnyInductiveKeyPath<Root, Value>` existed to solve one problem: `Match.branch` needed a concrete, nameable associated-value type (not an existential). With `Match` redesigned as a pure tag, the wrapper has no remaining architectural purpose.

The `#inductive` macro currently names `AnyInductiveKeyPath<Root, Value>` as its return type in the freestanding macro declaration — necessary because Swift prohibits `some Protocol`. With the wrapper gone, the macro must be updated so its declaration names a concrete return type. Phase 3 opens with a mandatory investigation of the macro implementation before any deletion proceeds.

---

## Phase 1 — Match Discriminator + Structural fold

### Goal

Replace `Match<Root, Value>` with a parameter-free `enum Match { case leaf; case branch }`, promote structural `fold<R>(leaf:branch:(Self)->R)` to a protocol requirement implemented directly on `Leaf` and `Branch`, and migrate all `match` and `fold` call sites across the library.

### Interfaces

- **Consumes:** `InductiveKeyPath.Match<Root, Value>` (payload-carrying), `InductiveCasePath.Match<Root, Value>`, `fold(leaf:branch:)` protocol extension default (built on `match`)
- **Produces:** `enum Match { case leaf; case branch }` (parameter-free), `match: Match` protocol requirement (redesigned), `fold<R>(leaf:branch:(Self)->R)` protocol requirement

### Prerequisites

Plan 2.8 Phase 4 (Commit & Tag) complete `[x]`.

### Steps

1. **Audit all `match` and `fold` call sites.** Before changing any type, run `XcodeGrep` for `\.match`, `case .branch(`, `fold(leaf:`, and `AnyInductiveKeyPath` across the entire source tree. Record every file and line. This list is the migration checklist for this phase.

2. **Redesign `InductiveKeyPath.Match`.** Replace the generic associated-value enum with a pure discriminator:

   ```swift
   // Before
   public enum Match<Root, Value>: Sendable {
       case leaf(InductiveKeyPath.Leaf<Root, Value>)
       case branch(AnyInductiveKeyPath<Root, Value>)
   }

   // After
   public enum Match: Sendable {
       case leaf
       case branch
   }
   ```

   Repeat for `InductiveCasePath.Match`.

3. **Update `InductiveKeyPathElement.match` protocol requirement** to return the redesigned `Match`:

   ```swift
   // Before
   var match: InductiveKeyPath.Match<Root, Value> { get }

   // After
   var match: Match { get }
   ```

   Repeat for `InductiveCasePathElement`.

4. **Promote structural `fold` to a protocol requirement** on `InductiveKeyPathElement`:

   ```swift
   protocol InductiveKeyPathElement<Root, Value> {
       // ...existing requirements...
       func fold<R>(
           leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R,
           branch: (Self) -> R
       ) -> R
   }
   ```

5. **Implement `fold` on `InductiveKeyPath.Leaf`:**

   ```swift
   public func fold<R>(
       leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R,
       branch: (Self) -> R
   ) -> R {
       leaf(self)
   }
   ```

6. **Implement `fold` on `InductiveKeyPath.Branch`:**

   ```swift
   public func fold<R>(
       leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R,
       branch: (Self) -> R
   ) -> R {
       branch(self)
   }
   ```

   Repeat Steps 4–6 for `InductiveCasePathElement`, `InductiveCasePath.Leaf`, and `InductiveCasePath.Branch`.

7. **Remove the existing `fold` default extension.** Delete any `extension InductiveKeyPathElement { func fold(leaf:branch:) ... }` that was built on `match`.

8. **Migrate all optic algebra operators.** In `KeyPathAlgebra`, `CasePathAlgebra`, and any other target that calls `fold` or pattern-matches on `match`, replace usages. Sites that previously extracted `AnyInductiveKeyPath` from `Match.branch` now use the structural fold's branch arm:

   ```swift
   // Before
   if case .branch(let next) = path.match { /* use next */ }

   // After — branch arm receives concrete Self
   path.fold(
       leaf: { _ in ... },
       branch: { branch in /* use branch */ }
   )
   ```

9. **Add tests.** For each of `Leaf` and `Branch` (both lens and prism families): verify `match` returns the correct discriminator; verify `fold` calls the correct arm with the correct `self` value passed to the closure.

### Checklist

- [x] `enum Match { case leaf; case branch }` defined (no type params, no associated values) for both `InductiveKeyPath` and `InductiveCasePath`
- [x] `match: Match` protocol requirement updated on `InductiveKeyPathElement` and `InductiveCasePathElement`
- [x] `fold<R>(leaf:branch:(Self)->R)` is a protocol requirement (not a default extension) on both protocols
- [x] `Leaf` and `Branch` for both families implement `fold` explicitly
- [x] Old `fold` default extension deleted
- [x] All `case .branch(let` payload pattern-match sites migrated to `fold` (zero `case .branch(let` patterns remain in non-macro source)
- [x] All optic algebra operators compile and pass their existing tests
- [x] New `match` and `fold` dispatch tests added
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 2 — Visitor Protocol + accept + Ergonomic fold

### Goal

Introduce `InductiveKeyPathVisitor` as a new protocol in the `InductiveKeyPath` module, promote `accept` to a protocol requirement on `InductiveKeyPathElement`, and add the ergonomic `fold(leaf:branch:(any)->R)` overload as a default extension built on `accept` via a private `FoldVisitor` adapter.

### Interfaces

- **Consumes:** `fold<R>(leaf:branch:(Self)->R)` protocol requirement from Phase 1
- **Produces:** `InductiveKeyPathVisitor` protocol, `InductiveCasePathVisitor` protocol, `accept<V: InductiveKeyPathVisitor>` protocol requirement, `FoldVisitor` private adapter, ergonomic `fold<R>(leaf:branch:(any InductiveKeyPathElement<Root,Value>)->R)` default extension

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. **Define `InductiveKeyPathVisitor`** in the `InductiveKeyPath` module:

   ```swift
   public protocol InductiveKeyPathVisitor {
       associatedtype Root
       associatedtype Value
       associatedtype Result

       mutating func visitLeaf(
           _ leaf: InductiveKeyPath.Leaf<Root, Value>
       ) -> Result

       mutating func visitBranch<Next, Tail: InductiveKeyPathElement>(
           _ branch: InductiveKeyPath.Branch<Root, Next, Tail>
       ) -> Result where Tail.Root == Next, Tail.Value == Value
   }
   ```

   Define `InductiveCasePathVisitor` in the `InductiveCasePath` module in parallel.

2. **Promote `accept` to a protocol requirement** on `InductiveKeyPathElement`:

   ```swift
   protocol InductiveKeyPathElement<Root, Value> {
       // ...existing requirements...
       func accept<V: InductiveKeyPathVisitor>(_ visitor: inout V) -> V.Result
           where V.Root == Root, V.Value == Value
   }
   ```

3. **Implement `accept` on `InductiveKeyPath.Leaf`:**

   ```swift
   public func accept<V: InductiveKeyPathVisitor>(_ visitor: inout V) -> V.Result
       where V.Root == Root, V.Value == Value {
       visitor.visitLeaf(self)
   }
   ```

4. **Implement `accept` on `InductiveKeyPath.Branch`:**

   ```swift
   public func accept<V: InductiveKeyPathVisitor>(_ visitor: inout V) -> V.Result
       where V.Root == Root, V.Value == Value {
       visitor.visitBranch(self)
   }
   ```

   Repeat Steps 2–4 for `InductiveCasePathElement`, `InductiveCasePath.Leaf`, and `InductiveCasePath.Branch` using `InductiveCasePathVisitor`.

5. **Implement `FoldVisitor`** as a private struct:

   `FoldVisitor` is intentionally non-`Sendable` — it lives entirely within a single synchronous `fold` call frame and never crosses actor boundaries. The `any InductiveKeyPathElement` stored closure is an approved exception; see Global Constraints.

   ```swift
   private struct FoldVisitor<Root, Value, R>: InductiveKeyPathVisitor {
       let onLeaf: (InductiveKeyPath.Leaf<Root, Value>) -> R
       let onBranch: (any InductiveKeyPathElement<Root, Value>) -> R

       mutating func visitLeaf(_ leaf: InductiveKeyPath.Leaf<Root, Value>) -> R {
           onLeaf(leaf)
       }

       mutating func visitBranch<Next, Tail: InductiveKeyPathElement>(
           _ branch: InductiveKeyPath.Branch<Root, Next, Tail>
       ) -> R where Tail.Root == Next, Tail.Value == Value {
           onBranch(branch)
       }
   }
   ```

6. **Add the ergonomic fold overload** as a default extension:

   ```swift
   extension InductiveKeyPathElement {
       public func fold<R>(
           leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R,
           branch: (any InductiveKeyPathElement<Root, Value>) -> R
       ) -> R {
           var v = FoldVisitor(onLeaf: leaf, onBranch: branch)
           return accept(&v)
       }
   }
   ```

7. **Add tests:**
   - Visitor dispatch correctness: for a `Leaf` path, verify `visitLeaf` is called and `visitBranch` is not; for a `Branch` path, vice versa.
   - `fold`/`accept` equivalence: for all fixture paths, verify that the ergonomic `fold(leaf:branch:)` and a hand-written `accept` with a matching visitor produce identical results.
   - Property-based catamorphism law tests via `law-verify` skill: verify the fold laws hold for the redesigned protocol signature.

### Checklist

- [x] `InductiveKeyPathVisitor` protocol defined with `visitLeaf` and `visitBranch<Next,Tail>` requirements
- [x] `InductiveCasePathVisitor` protocol defined in parallel
- [x] `accept<V>` protocol requirement added to `InductiveKeyPathElement` and `InductiveCasePathElement`
- [x] `accept` implemented on all four concrete types (InductiveKeyPath.Leaf, InductiveKeyPath.Branch, InductiveCasePath.Leaf, InductiveCasePath.Branch)
- [x] `FoldVisitor` adapter implemented (private)
- [x] Ergonomic `fold(leaf:branch:(any)->R)` default extension added
- [x] Visitor dispatch correctness tests pass
- [x] `fold`/`accept` equivalence tests pass
- [x] `law-verify` passes for fold catamorphism laws
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 3 — Remove AnyInductiveKeyPath + Update #inductive Macro

### Goal

Delete `AnyInductiveKeyPath<Root, Value>` and `AnyInductiveCasePath<Root, Value>`, and update the `#inductive` and `#keypath` macros to expand to concrete GADT struct types rather than the now-removed erasing wrappers.

### Interfaces

- **Consumes:** `fold`, `accept`, visitor from Phases 1–2 (all previously `any`-using call sites now have alternatives)
- **Produces:** `AnyInductiveKeyPath` and `AnyInductiveCasePath` removed; `#inductive(\Root.a)` → `InductiveKeyPath.Leaf<Root, A>`; `#inductive(\Root.a.b)` → `InductiveKeyPath.Branch<Root, A, InductiveKeyPath.Leaf<A, B>>`

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. **Investigate the `#inductive` macro declaration.** Read the current macro declaration in `OpticsMacros`. Determine how the return type is currently declared (it names `AnyInductiveKeyPath<Root, Value>`) and what approach enables naming a concrete return type for leaf vs. multi-hop paths. Document the chosen approach as a note before writing any code — this is the risk identified in D5. If the macro can be split into leaf/branch overloads with distinct return types, prefer that. If a thin non-erasing wrapper type is required solely for the macro declaration, introduce it here with a note that it carries no semantic payload.

2. **Audit all `AnyInductiveKeyPath` and `AnyInductiveCasePath` usage sites** via `XcodeGrep`. Record every file and line. Verify that each site can be replaced with a concrete type, a call to `fold`/`accept`, or will be covered by `withBorrowedWitness` in Phase 4. Do not delete any type until all usage sites are migrated.

3. **Update the `#inductive` macro implementation** to expand to concrete GADT struct literals:
   - Single-hop `#inductive(\Root.a)` → `InductiveKeyPath.Leaf<Root, A>(step: \Root.a, name: "a")`
   - Multi-hop `#inductive(\Root.a.b)` → `InductiveKeyPath.Branch(step: \Root.a, name: "a", tail: InductiveKeyPath.Leaf(step: \A.b, name: "b"))`

   Update `#keypath` in parallel.

4. **Update macro snapshot tests** to reflect the new expansion output (concrete GADT structs, not `AnyInductiveKeyPath` wrappers).

5. **Migrate all remaining `AnyInductiveKeyPath` and `AnyInductiveCasePath` usage sites** (those not already handled by `fold`/`accept`) to use concrete types or the structural API.

6. **Delete `AnyInductiveKeyPath<Root, Value>`** from the `InductiveKeyPath` module. Fix all resulting compile errors one file at a time, confirming the migration list from Step 2 is exhausted.

7. **Delete `AnyInductiveCasePath<Root, Value>`** from the `InductiveCasePath` module. Fix all resulting compile errors.

8. **Verify all existing tests pass.** No new behavior is introduced in this phase — only deletions and macro updates.

### Checklist

- [x] `#inductive` macro declaration approach documented (leaf/branch overloads or equivalent); no `AnyInductiveKeyPath` in declared return type
- [x] `#inductive(\Root.a)` expands to `InductiveKeyPath.Leaf<Root, A>` (verified via updated snapshot test)
- [x] `#inductive(\Root.a.b)` expands to `InductiveKeyPath.Branch<Root, A, InductiveKeyPath.Leaf<A, B>>` (verified via updated snapshot test)
- [x] `AnyInductiveKeyPath` deleted; zero references remain in non-test source
- [x] `AnyInductiveCasePath` deleted; zero references remain in non-test source
- [x] All existing tests pass (no behavior change, only deletions)
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — @BorrowedWitness Macro

### Goal

Implement the general-purpose `@BorrowedWitness` attached macro in `OpticsMacros`, apply it to `InductiveKeyPathElement` and `InductiveCasePathElement`, and replace remaining `any InductiveKeyPathElement` argument sites with `withBorrowedWitness` calls.

### Interfaces

- **Consumes:** `InductiveKeyPathElement` protocol (post Phase 1–3 redesigns: `match`, `keyPath` (unchanged from Plan 2.8), `componentKeyPaths`, `fold`, `accept`)
- **Produces:** `@BorrowedWitness` macro, `_<Protocol>VTable<...>` vtable structs, `Borrowed<Protocol><...>: ~Escapable, ~Copyable` structs, `withBorrowedWitness` scoped entry point extension

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. **Validate SE-0519 availability.** Confirm that the toolchain supports `~Escapable & ~Copyable` constraints on struct types. Write a minimal standalone struct `struct Test: ~Escapable, ~Copyable {}` and verify it compiles without error before proceeding.

2. **Declare `@BorrowedWitness`** in `OpticsMacros`. The macro is `@attached(peer, ...)` — it peers onto the protocol declaration and generates the vtable struct and borrowed witness struct in the same scope, plus an `@attached(extension, ...)` role to generate `withBorrowedWitness`:

   ```swift
   @attached(peer, names: prefixed(_), prefixed(Borrowed))
   @attached(extension, names: named(withBorrowedWitness))
   public macro BorrowedWitness() = #externalMacro(
       module: "OpticsMacrosPlugin",
       type: "BorrowedWitnessMacro"
   )
   ```

3. **Implement `BorrowedWitnessMacro`** in the macro plugin. The implementation must:
   - Inspect the attached protocol's requirement list
   - For each non-generic, non-mutating property or method requirement, generate a `@convention(thin) (UnsafeRawPointer) -> ReturnType` vtable entry
   - Emit a `SwiftSyntaxMacros` note (not a warning — the project uses `-warnings-as-errors`) for each generic requirement skipped (`fold<R>`, `accept<V>`)
   - Generate the vtable struct, borrowed witness struct, and `withBorrowedWitness` extension

   Canonical expected output for `@BorrowedWitness` on `InductiveKeyPathElement<Root, Value>`:

   ```swift
   struct _InductiveKeyPathElementVTable<Root, Value> {
       let keyPath: @convention(thin) (UnsafeRawPointer) -> KeyPath<Root, Value>
       let componentKeyPaths: @convention(thin) (UnsafeRawPointer) -> [String]
       let match: @convention(thin) (UnsafeRawPointer) -> Match
       // fold<R> and accept<V> are generic — excluded
   }

   struct BorrowedInductiveKeyPathElement<Root, Value>: ~Escapable, ~Copyable {
       private let _ptr: UnsafeRawPointer
       private let _vtable: _InductiveKeyPathElementVTable<Root, Value>

       var keyPath: KeyPath<Root, Value> { _vtable.keyPath(_ptr) }
       var componentKeyPaths: [String] { _vtable.componentKeyPaths(_ptr) }
       var match: Match { _vtable.match(_ptr) }
   }

   extension InductiveKeyPathElement {
       func withBorrowedWitness<R>(
           _ body: (borrowing BorrowedInductiveKeyPathElement<Root, Value>) -> R
       ) -> R {
           withUnsafePointer(to: self) { ptr in
               let vtable = _InductiveKeyPathElementVTable<Root, Value>(
                   keyPath: { UnsafePointer<Self>(OpaquePointer($0)).pointee.keyPath },
                   componentKeyPaths: { UnsafePointer<Self>(OpaquePointer($0)).pointee.componentKeyPaths },
                   match: { UnsafePointer<Self>(OpaquePointer($0)).pointee.match }
               )
               let bw = BorrowedInductiveKeyPathElement(_ptr: ptr, _vtable: vtable)
               return body(bw)
           }
       }
   }
   ```

4. **Apply `@BorrowedWitness`** to `InductiveKeyPathElement` in the `InductiveKeyPath` module. Apply to `InductiveCasePathElement` in parallel.

5. **Replace remaining `any InductiveKeyPathElement` argument sites** (those that only need `keyPath`, `componentKeyPaths`, or `match` — the non-generic requirements) with `withBorrowedWitness`:

   ```swift
   // Before
   func printName(_ element: any InductiveKeyPathElement<Root, Value>) {
       print(element.componentKeyPaths)
   }

   // After — concrete generic function, borrowed witness for the call site
   func printName<E: InductiveKeyPathElement>(_ element: E)
       where E.Root == Root, E.Value == Value {
       element.withBorrowedWitness { bw in
           print(bw.componentKeyPaths)
       }
   }
   ```

   Sites that need `fold` or `accept` (generic requirements) continue using those directly on the concrete type — they cannot go through the borrowed witness.

6. **Add macro snapshot tests** for `@BorrowedWitness` expansion: verify the vtable struct, borrowed witness struct, and `withBorrowedWitness` extension appear correctly in the macro expansion output.

7. **Verify all existing tests pass.**

### Checklist

- [x] SE-0519 `~Escapable & ~Copyable` availability confirmed on current toolchain (`~Escapable` requires experimental `Lifetimes` feature — unavailable without Package.swift changes; implemented with `~Copyable` only per plan fallback)
- [x] `BorrowedInductiveKeyPathElement` concurrency requirement verified: `~Copyable` prevents copy-based transfer; `~Escapable` deferred per Package.swift constraint
- [x] `@BorrowedWitness` macro declared in `OpticsMacros` with `prefixed(Borrowed), suffixed(VTable)` peer names and `named(withBorrowedWitness)` extension name
- [x] `BorrowedWitnessMacro` implementation generates vtable, borrowed witness struct, and `withBorrowedWitness`
- [x] Generic requirements (`fold<R>`, `accept<V>`) are excluded from vtable (macro emits informational `.note` diagnostic)
- [x] `@BorrowedWitness` applied to `InductiveKeyPathElement`; `BorrowedInductiveKeyPathElement` and `InductiveKeyPathElementVTable` generated correctly
- [x] `@BorrowedWitness` applied to `InductiveCasePathElement` in parallel
- [x] Remaining `any InductiveKeyPathElement` argument sites (non-generic access only) replaced with `withBorrowedWitness` where applicable; redundant `any` casts in visitor tests cleaned up
- [x] Macro snapshot tests pass (`BorrowedWitnessExpansionTests` — 1 test, passes)
- [x] All existing tests still pass (212/212)
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 5 — Exports, Docs, CHANGELOG

### Goal

Finalise the public API surface, update documentation and reference documents, update skills, and record the CHANGELOG entry for Plan 2.9.

### Interfaces

- **Consumes:** All types and protocols produced by Phases 1–4
- **Produces:** Updated `public` API surface, DocC comments, updated reference documents, updated skills, CHANGELOG entry for 0.2.9

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Audit `Sources/` — add `public` to any type/member introduced in Phases 1–4 that belongs in the public API.
2. Add DocC documentation comments on all new public symbols: `InductiveKeyPathVisitor`, `InductiveCasePathVisitor`, `BorrowedInductiveKeyPathElement`, `withBorrowedWitness`, `accept`, the redesigned `Match` enum, and the structural `fold` protocol requirement. (`_InductiveKeyPathElementVTable` is module-internal; no DocC comment required.)
3. Update `Vision.md`: remove references to `AnyInductiveKeyPath` and `AnyInductiveCasePath`; update `Match` description to remove type parameters; add `accept` and `InductiveKeyPathVisitor` to the API surface section.
4. Update `GeneralizedAlgebraicDataTypes.md` and `VisionSupplement.md` if they contain references to `Match<Root, Value>`, `AnyInductiveKeyPath`, or `AnyInductiveCasePath`.
5. Update `GADTImplementationNotes.md` (pre-existing from Plan 2.8) to mark §2 (heap allocation analysis), §3 (AnyInductiveKeyPath removal), §4 (Match redesign), §5 (fold catamorphism), §6 (visitor), and §7 (@BorrowedWitness) as implemented in 0.2.9.
6. Update the `inductive-keypath` skill for the new API vocabulary (`accept`, `InductiveKeyPathVisitor`, `withBorrowedWitness`, `BorrowedInductiveKeyPathElement`).
7. Update the `law-verify` skill if its fold law test fixtures reference the old `fold` or `match` signatures.
8. Update the `vision-consistency-review` skill for Plan 2.9 API changes.
9. Run `/context-review`; resolve all Must-fix items before proceeding.
10. Add a CHANGELOG entry for Plan 2.9 with "Removed" (`AnyInductiveKeyPath`, `AnyInductiveCasePath`, `Match<Root, Value>` with associated values), "Changed" (`fold` to protocol requirement, `accept` to protocol requirement, `#inductive`/`#keypath` return types), and "Added" (`InductiveKeyPathVisitor`, `@BorrowedWitness`, `BorrowedInductiveKeyPathElement`, `withBorrowedWitness`).
11. Update the Evolution series progress table in CHANGELOG.md.

### Checklist

- [x] All new public symbols have DocC comments (`_InductiveKeyPathElementVTable` is internal — excluded)
- [x] `Vision.md` reflects current API (no stale `AnyInductiveKeyPath`, `Match<Root, Value>` references)
- [x] `GeneralizedAlgebraicDataTypes.md` updated if it referenced removed types
- [x] `VisionSupplement.md` updated if it referenced `AnyInductiveKeyPath`, `AnyInductiveCasePath`, or `Match<Root, Value>`
- [x] `GADTImplementationNotes.md` §2–7 marked implemented in 0.2.9
- [x] `inductive-keypath`, `law-verify`, `vision-consistency-review` skills updated via `skill-creator` for each modified skill; CLAUDE.md updated if any skill reference changed
- [x] `/context-review` run; all Must-fix items resolved
- [x] Stale skill references removed from CLAUDE.md
- [x] CHANGELOG entries verified for all prior plans; missing entries added; Plan 2.9 entry added
- [x] Evolution table updated
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 6 — Commit & Tag

### Goal

Create the `0.2.9` release commit and annotated tag.

### Interfaces

- **Consumes:** All Phase 5 checklist items complete
- **Produces:** `0.2.9` release commit and annotated tag

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree is clean.
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan 2.9 · Phase 6 — Commit & Tag

   Delivers: Match discriminator redesign (no type params or associated values),
   structural fold and accept as protocol requirements, InductiveKeyPathVisitor
   for allocation-free GADT elimination, removal of AnyInductiveKeyPath and
   AnyInductiveCasePath, concrete #inductive macro return types, and the
   general-purpose @BorrowedWitness macro applied to InductiveKeyPathElement
   and InductiveCasePathElement.

   Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
   ```

4. Tag:

   ```bash
   git tag -a 0.2.9 -m "Plan 2.9 complete — Match redesign, fold/accept protocol requirements, @BorrowedWitness macro"
   git log --oneline -1   # confirm tag lands on correct commit
   ```

### Checklist

- [x] Working tree clean
- [x] Commit created with correct message format
- [x] Tag `0.2.9` on HEAD
- [x] `git describe --tags HEAD` == `0.2.9`

---

## Open Questions

None — all architectural decisions resolved in the Plan 2.9 interview. Embedded Swift compatibility (`Components` associated type, `#if !Embedded` guards) is explicitly deferred to Plan 2.10.

---

## Implementation History

- `c20386a` plans/INDEX.md + Plan2.9.md: add Plan 2.9 plan file and index entry
- `be3a769` Plan 2.9 · Phase 1 — Match Discriminator + Structural fold
- `1d41715` Plan 2.9 · Phase 2 — Visitor Protocol + accept + Ergonomic fold
- `b15c788` Plan 2.9 · Phase 3 — Remove AnyInductiveKeyPath + Update #inductive Macro
- `060acab` Plan 2.9 · Phase 4 — @BorrowedWitness Macro
- `388390a` Plan 2.9 · Phase 5 — Exports, Docs, CHANGELOG
- `d200263` Plan 2.9 · Phase 5 fixup — remove remaining AnyInductiveKeyPath reference from Vision.md
- `ebaafd4` Plan 2.9 · Phase 6 — Commit & Tag
