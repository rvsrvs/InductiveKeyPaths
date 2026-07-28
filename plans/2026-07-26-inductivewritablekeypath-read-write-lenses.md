# Plan 3 — InductiveWritableKeyPath: Read-Write Lenses

> **Landed:** 0.3.0
> **Version target:** `0.3.0`
> **Depends on:** `0.2.15` (series tip; library baseline `0.2.14`, the `@GADT` self-hosting release)

---

## Overview

Plan 3 opens the 3.0 series by completing the product-type optic: from the current
read-only getter (`InductiveKeyPath`) to a full read-write **lens**
(`InductiveWritableKeyPath`) that supports `get` / `set` / `modify`. It is the *same*
`@GADT` construction as `InductiveKeyPath`, over a `WritableKeyPath<Root, Next>` step
instead of a `KeyPath<Root, Next>` step — no new inductive machinery. The `Leaf`/`Branch`
structs, the `Induction` family bound, `Match`, the `Visitor`, `fold`/`accept`, and the
whole `componentKeyPaths` path algebra are all reused. The plan supplies only what is
step-specific: a `WritableKeyPathOperations` operations protocol, the `Getter`/`Setter`/`Lens`
protocol hierarchy, the writable-family conformances, and the macro-surface changes that
make `@Lens` produce a lens by default.

### Delivered vs. deferred

| | Pre-Plan-3 state (series tip `0.2.15`; library baseline `0.2.14`) | Plan 3 end state |
|---|---|---|
| Lenses | Read-only getter only (`InductiveKeyPath`, `KeyPath` step) | Read-write `InductiveWritableKeyPath` (`WritableKeyPath` step) conforming `Lens`; `InductiveKeyPath` conforms `Getter` |
| Prisms | `InductiveCasePath` (shipped) | Unchanged |
| Traversals | deferred | deferred (Plan 4) |
| Affine / mixed composition | deferred | deferred (Plan 5–6) |
| Path algebra | `~=`, ordering, `KeyPathRelationship` over `InductiveKeyPathElement` / `InductiveCasePathElement` | Same operators additionally cover `InductiveWritableKeyPathElement` — no new spellings |
| `@Lens` | Emits read-only `InductiveKeyPath` value | Emits writable value by default; `readOnly: true` opts back to read-only |
| `#inductive` | Read-only `InductiveKeyPath`/`InductiveCasePath` values | Adds explicit `#inductive(writable:)` for the writable family; default read-only unchanged |

### Unchanged behaviors

Regression contract — the following must behave identically after Plan 3:

- `InductiveKeyPath.{Leaf, Branch, Induction, Match, Visitor}` and
  `InductiveCasePath.{…}` — same shapes, same `@GADT` generation.
- All path-algebra operators (`>=~`, `<=~`, `>~`, `<~`, `~=`, `>=`, `<=`, `>`, `<`),
  `isSuperpath`/`isSubpath`, `KeyPathRelationship`, and `Hashable` alignment
  to `componentKeyPaths`.
- `#inductive(_:)` and `#keypath(…)` read-only behaviour — a bare key-path literal still
  yields the read-only `InductiveKeyPath` family.
- `@Prism`, `@Prism(casePath:)`, `@GADT`, `@BorrowedWitness` — untouched.
- `DependentTypes<D>` protocol — untouched.

---

## Non-Goals

- No traversals (`InductiveTraversal`) — Plan 4.
- No affine traversals or cross-optic `then(_:)` composition — Plan 5–6.
- No new path-algebra operators or operator spellings — the writable family reuses the
  existing algebra.
- No `Package.swift` dependency changes, and **no new target/product** — the writable
  family lives inside the existing `InductiveKeyPath` target (see D3).
- No `Evolution.md` entry — the `@Lens` default flip is not a banned construct and the
  library has no external consumers.
- No change to `#inductive`'s read-only default (only an additive `writable:` form).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Regenerating the borrowed-witness surface on a second `@GADT` family (`WritableKeyPathOperations`) reveals a generator gap | Med | Phase 1 mirrors the proven `KeyPathOperations`/`CasePathOperations` recipe exactly; if `@BorrowedWitness` fails on the new protocol, fall back to the same fix used in Plan 2.14 (requirements on the operations protocol) and log a bug rather than redesign. |
| `KeyPathExpansionTests` snapshot churn hides a real expansion regression | Med | Re-snapshot deliberately in Phase 4, diffing each expected block by hand; add explicit `readOnly: true`, generic-form, and `#inductive(writable:)` cases so both polarities are pinned. |
| Sharing the algebra across families forces an awkward protocol bound | Low | Algebra is defined over `componentKeyPaths` (step-agnostic); generalize the existing operators to the shared requirement rather than duplicating (D4). If generalization is messy, add thin parallel conformances for `InductiveWritableKeyPathElement` reusing the same implementations. |
| Putting the writable family in the `InductiveKeyPath` target bloats that module / couples read-only and writable | Low | Accepted tradeoff (D3); keep files clearly separated (`InductiveWritableKeyPath*.swift`) so a later plan can split them into their own target with only a `Package.swift` change. |
| `vision-consistency-review` checklist is stale post-dogfooding (bug `68da14b`) | Low | Phase 5 review notes the bug; do not treat that skill's stale items as blocking; address `68da14b` separately in tooling. |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated.
- `-warnings-as-errors` on all targets — warnings are build failures.
- No `Combine` — `async`/`await` only.
- No force unwraps.
- No `@escaping` closures outside macro targets (see `coding-standards`).
- No `Any`, no class inheritance in the optic encoding; elimination is static dispatch;
  the whole path is stack-allocated.
- GADT flat names (`InductiveWritableKeyPathLeaf`, …) are banned — always the dotted
  namespace form `InductiveWritableKeyPath.Leaf`.
- Naming locked in Phase 1 and held across all phases: namespace enum
  `InductiveWritableKeyPath`; peers `{Signature, Leaf, Branch, Induction, Match, Visitor}`;
  operations protocol `WritableKeyPathOperations`; base typealiases
  `InductiveWritableKeyPathElement = InductiveWritableKeyPath.Induction` and
  `InductiveWritableKeyPathVisitor = InductiveWritableKeyPath.Visitor`.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Verify reconciled `Vision.md`/`GADT.md`/design spec present & consistent; orient from `INDEX.md`; confirm no `2.16` conflict |
| 1 | Writable family (`@GADT`) | `WritableKeyPathOperations`, `@GADT`-generated `InductiveWritableKeyPath.{Signature→Leaf/Branch/Induction/Match/Visitor}`, `InductiveWritableKeyPathElement`, value-semantics witnesses, `get`/`set`/`modify` |
| 2 | Optic protocol hierarchy + algebra | `Getter`/`Setter`/`Lens` protocols; `InductiveKeyPath: Getter`, `InductiveWritableKeyPath: Lens`; path algebra extended to the writable family (no new spellings) |
| 3 | Macro surface | `@Lens` writable-by-default + `readOnly:` flag + namespace-parameterized builder; additive `#inductive(writable:)`; diagnostics |
| 4 | Migrate + verify | Re-snapshot `KeyPathExpansionTests`; add `readOnly:`/generic/`writable:` cases; update examples; writable demo; lens-law tests |
| 5 | Exports, Docs, CHANGELOG | Public API, DocC, `Vision.md`/`GADT.md` corrections, CHANGELOG, context-review |
| 6 | Commit & Tag | `0.3.0` annotated tag |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | `@Lens` is writable-by-default; `readOnly:` opts out | The macro cannot see a property's `var`/`let` mutability, and key-path literals don't surface `KeyPath` vs `WritableKeyPath` | (a) explicit opt-in writable; (b) type-driven overload resolution; (c) writable-by-default opt-out flag | (c) — `@Lens(keyPath:, readOnly: Bool = false)`; compiler enforces per-hop writability |
| D2 | `#inductive` gains explicit `writable:` form; read-only stays the default | `#inductive` is the path-*inspection* term-former, heavily used read-only across the algebra/tests | (a) flip `#inductive` default to writable too (symmetry); (b) additive opt-in `writable:` | (b) — asymmetry vs `@Lens` is intentional and non-breaking |
| D3 | Writable family lives in the existing `InductiveKeyPath` target — no new target/product | One-family-per-target parallel structure vs. avoiding a `Package.swift` change | (a) new `InductiveWritableKeyPath` target+product; (b) inside `InductiveKeyPath` target | (b) — per user; keep files split for a later target extraction |
| D4 | Path algebra is generalized/reused for the writable family, not duplicated | Algebra is defined over the `componentKeyPaths` normal form, which is step-agnostic | (a) duplicate operators for the writable element; (b) generalize over the shared requirement | (b) — same operator spellings cover all element families |
| D5 | Introduce `Getter`/`Setter`/`Lens` protocol hierarchy | The full lens needs a named optic-capability hierarchy; `InductiveKeyPath` is a getter, the writable family a lens | (a) ad-hoc methods only; (b) explicit protocol hierarchy per GADT §5.8 | (b) — `Getter` → `Setter: Getter` → `Lens: Setter` |

### D1 — `@Lens` writable-by-default with `readOnly:` opt-out

See `docs/specs/2026-07-26-lens-writable-selection-design.md` for the full account. The
macro emits `WritableKeyPath` step literals into `InductiveWritableKeyPath.Leaf/Branch`
constructors by default; a `let` hop fails to coerce to `WritableKeyPath` and the compiler
rejects it at the generated `static let value`, directing the caller to `readOnly: true`.
The macro never introspects `Root`.

```swift
@Lens(keyPath: \Company.division.region.hub)                 // → InductiveWritableKeyPath value (lens)
public struct CompanyToHub {}

@Lens(keyPath: \Company.division.region.hub, readOnly: true) // → InductiveKeyPath value (getter)
public struct CompanyToHubReadOnly {}
```

### D2 — `#inductive(writable:)` additive opt-in

`@Lens` builds a *lens* (semantically read-write), so writable is its natural default.
`#inductive` builds an *inspectable path value* used mostly for the `componentKeyPaths`
algebra, where writability is irrelevant and paths may legitimately include `let` hops; so
its read-only default is retained and writable is an explicit opt-in. The asymmetry is
deliberate and keeps every existing `#inductive` call site byte-for-byte unchanged.

```swift
#inductive(\Company.division.region)            // read-only InductiveKeyPath value (unchanged)
#inductive(writable: \Company.division.region)  // InductiveWritableKeyPath value
```

> **Delivered as `#inductiveWritable(_:)` (bug `176e874`).** The `writable:` label was intended
> as a second overload of `#inductive`, but overloading a freestanding *expression* macro defeats
> Swift's type-directed re-expansion: once `#inductive` is overloaded the front-end type-checks the
> bare `#inductive(_:)` at its declared existential return type instead of inlining the concrete
> `Leaf`/`Branch`, breaking existing `some InductiveKeyPathElement` call sites. The writable
> term-former therefore ships as a distinctly named `#inductiveWritable(_:)`, leaving `#inductive(_:)`
> byte-for-byte unchanged. The D2 *intent* (additive writable opt-in, read-only default untouched)
> holds; only the spelling differs. Read `#inductive(writable:)` below as `#inductiveWritable(_:)`.

### D3 — Writable family inside the `InductiveKeyPath` target

The writable family is added to the `InductiveKeyPath` target rather than a new
`InductiveWritableKeyPath` target. This avoids any `Package.swift` change and means
`import InductiveKeyPath` (which `@Lens` callers already have via the `KeyPathAlgebra`
re-export) brings both families. It breaks the one-family-per-target parallel the library
has followed since Plan 2.3; to keep a future extraction cheap, all writable-family source
lives in clearly named files (`InductiveWritableKeyPath*.swift`) so a later plan can move
them to a dedicated target with only a manifest edit.

### D4 — Reused path algebra

The `~=`/ordering/`KeyPathRelationship`/`Hashable` machinery is defined over `componentKeyPaths`,
which every optic family exposes identically. Phase 2 generalizes the existing
`KeyPathAlgebra` operator implementations so they also accept
`InductiveWritableKeyPathElement`, introducing no new operator spellings. If a clean shared
bound proves awkward, thin parallel conformances that delegate to the same implementations
are the fallback.

```swift
let w = CompanyToHub.value                       // InductiveWritableKeyPath.Branch<…>
let r = #inductive(\Company.division)            // InductiveKeyPath value
r.isSuperpath(of: w)                             // true — same componentKeyPaths algebra
KeyPathRelationship(r, w)                        // .superpath
```

### D5 — `Getter`/`Setter`/`Lens` protocol hierarchy

```swift
public protocol Getter<Root, Value> {
    associatedtype Root
    associatedtype Value
    func get(_ root: Root) -> Value
}
public protocol Setter<Root, Value>: Getter {
    func set(_ root: inout Root, to value: Value)
    func modify(_ root: inout Root, _ f: (inout Value) -> Void)
}
public protocol Lens<Root, Value>: Setter {}
```

`InductiveKeyPath`'s family conforms `Getter` (read-only); `InductiveWritableKeyPath`'s
family conforms `Lens`. The hierarchy lives in the `InductiveKeyPath` target alongside the
families (D3).

---

## Phase 0 — Housekeeping

### Goal

Confirm the reconciled reference docs and the design spec are present and consistent, and
orient from the plan ledger — the Vision/GADT reconciliation is already committed, so this
phase verifies rather than redoes it.

### Prerequisites

Plan 2 series complete; `bfed111` (reconciliation) and `28a8a23` (placeholder fixes) present
on `wt/vision`.

### Steps

1. `git log --oneline -3` — confirm the reconciliation commits are present.
2. Confirm the design spec exists: `docs/specs/2026-07-26-lens-writable-selection-design.md`.
3. Grep `Vision.md` §"Plan 3" and `GeneralizedAlgebraicDataTypes.md` §5.4/§5.11 for the
   `@GADT`/`Signature`/`WritableKeyPathOperations` form; confirm no `OpticPathTypes`/
   `WritableLensTypes` residue and no `as of Plan N` markers.
4. Read `plans/INDEX.md`; confirm the Plan 3 row exists (added by plan-create) and do **not**
   touch any `2.16` state (owned by another worktree).

### Checklist

- [x] Reconciliation commits present; design spec present
- [x] `Vision.md`/`GADT.md` Plan-3 sections consistent with the `@GADT` writable design
- [x] `INDEX.md` Plan 3 row present; `2.16` state untouched

---

## Phase 1 — Writable family (`@GADT`-generated)

### Goal

Generate the `InductiveWritableKeyPath` family from a bare `Signature` enum over a
`WritableKeyPath` step, with a hand-written `WritableKeyPathOperations` protocol and the
value-semantics/domain residue that completes the conformance.

### Interfaces

- **Consumes:** `@GADT`, `@BorrowedWitness`, `Inductive<…>` marker, `TypeFamilies.InductiveElement`, `KeyPathOperations`/`CasePathOperations` as the recipe.
- **Produces:** `InductiveWritableKeyPath.{Signature, Leaf, Branch, Induction, Match, Visitor}`, `WritableKeyPathOperations`, `InductiveWritableKeyPathElement`, `InductiveWritableKeyPathVisitor`, `get`/`set`/`modify`, `BorrowedWritableKeyPathOperations` (the `@BorrowedWitness` surface).

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Add the operations protocol (mirror `KeyPathOperations`), `@BorrowedWitness`-decorated,
   refining `Sendable`/`Hashable`/`Equatable`:

   ```swift
   @BorrowedWitness
   public protocol WritableKeyPathOperations<Root, Value>: Sendable, Hashable, Equatable {
       associatedtype Root
       associatedtype Value
       var keyPath: WritableKeyPath<Root, Value> { get }
       var componentKeyPaths: [String] { get }
       var match: InductiveWritableKeyPath.Match { get }
       func get(_ root: Root) -> Value
       func set(_ root: inout Root, to value: Value)
       func modify(_ root: inout Root, _ f: (inout Value) -> Void)
   }
   ```

2. Add the namespace enum and `@GADT` `Signature`, in a new file
   `Sources/InductiveKeyPath/InductiveWritableKeyPath.swift` (D3):

   ```swift
   public enum InductiveWritableKeyPath {
       @GADT(namespace: InductiveWritableKeyPath.self, operations: WritableKeyPathOperations.self)
       public enum Signature<Root, Next, Value> {
           case leaf(step: WritableKeyPath<Root, Value>, name: String)
           case branch(step: WritableKeyPath<Root, Next>, name: String, tail: Inductive<Next, Value>)
       }
   }
   public typealias InductiveWritableKeyPathElement = InductiveWritableKeyPath.Induction
   public typealias InductiveWritableKeyPathVisitor = InductiveWritableKeyPath.Visitor
   ```

   The `InductiveWritableKeyPathVisitor` typealias mirrors the read-only family's hand-written
   `InductiveKeyPathVisitor = InductiveKeyPath.Visitor` — `@GADT` only generates the namespaced
   `InductiveWritableKeyPath.Visitor`, so the un-namespaced name is a hand-written typealias.

3. Hand-write the domain operations (`keyPath` via `step.appending(path: tail.keyPath)`,
   cut-eliminated `componentKeyPaths`) and the `get`/`set`/`modify` implementations on the
   generated `Leaf`/`Branch`, plus the `Sendable`/`Hashable`/`Equatable` witnesses — the
   same residue pattern as `InductiveKeyPath+Conformances.swift`.
4. Confirm the composition invariant `keyPath == step.appending(path: tail.keyPath)` holds
   for the writable step (the composed `WritableKeyPath` is writable iff every hop is).

### Checklist

- [x] `WritableKeyPathOperations` compiles with `@BorrowedWitness` surface generated
- [x] `@GADT` emits `InductiveWritableKeyPath.{Leaf, Branch, Induction, Match, Visitor}`
- [x] `InductiveWritableKeyPathElement` and `InductiveWritableKeyPathVisitor` typealiases present
- [x] `get`/`set`/`modify` + value-semantics witnesses complete the conformance
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 2 — Optic protocol hierarchy + path algebra

### Goal

Introduce `Getter`/`Setter`/`Lens`, conform the two product families, and extend the
`componentKeyPaths` path algebra to the writable family without adding operator spellings.

### Interfaces

- **Consumes:** `InductiveWritableKeyPath.*` (Phase 1), `InductiveKeyPathElement`, existing `KeyPathAlgebra` operators.
- **Produces:** `Getter`, `Setter`, `Lens`; `InductiveKeyPath.*: Getter`; `InductiveWritableKeyPath.*: Lens`; algebra operators accepting `InductiveWritableKeyPathElement`.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Add `Getter`/`Setter`/`Lens` (D5) in the `InductiveKeyPath` target.
2. Conform `InductiveKeyPath.Leaf`/`Branch` to `Getter` (`get` via `root[keyPath: keyPath]`)
   and `InductiveWritableKeyPath.Leaf`/`Branch` to `Lens`.
3. Generalize the `KeyPathAlgebra` operators (`>=~`, `<=~`, `>~`, `<~`, `~=`, `>=`, `<=`,
   `>`, `<`), `isSuperpath`/`isSubpath`, `KeyPathRelationship`, and `Hashable`
   to accept `InductiveWritableKeyPathElement` (D4) — same spellings, same implementations
   keyed on `componentKeyPaths`.
4. Confirm cross-family comparison works (a writable path vs a read-only path with the same
   `componentKeyPaths` are `~=`).

### Checklist

- [x] `Getter`/`Setter`/`Lens` added; `InductiveKeyPath: Getter`, `InductiveWritableKeyPath: Lens`
- [x] All algebra operators accept the writable element; no new spellings introduced
- [x] Cross-family `~=`/`KeyPathRelationship` verified
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 3 — Macro surface (`@Lens` `readOnly:` + `#inductive(writable:)`)

### Goal

Make `@Lens` writable-by-default with a `readOnly:` opt-out, parameterize the GADT-expression
builder by namespace, and add the additive `#inductive(writable:)` form.

### Interfaces

- **Consumes:** `InductiveWritableKeyPath.*` (Phase 1), `LensAttachedMacro`, `ExprSyntax(inductiveKeyPath:components:)`, `InductiveMacro` (`#inductive`).
- **Produces:** `@Lens(keyPath:, readOnly:)`, `ExprSyntax(inductiveKeyPath:components:namespace:)`, `#inductive(writable:)`, updated `LensAttachedDiagnostic`.

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Parameterize the builder by namespace token, defaulting to `InductiveWritableKeyPath`:

   ```swift
   init(inductiveKeyPath root: String?, components: [String],
        namespace: String = "InductiveWritableKeyPath")
   ```

   Thread `namespace` through the `Leaf`/`Branch` member-access emission. The literal
   `"InductiveKeyPath"` is hard-coded one level deeper than the public initializer: in the
   internal helpers `inductiveKeyPathLeaf` / `inductiveKeyPathBranch`
   (`Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift`), and the recursion
   there currently drops any threaded argument. Thread `namespace` all the way down to those
   helpers and through the recursive calls — not only at the public entry point.
2. In `LensAttachedMacro`, parse `readOnly:` as a boolean **literal**; choose the namespace
   (`InductiveKeyPath` when `readOnly: true`, else `InductiveWritableKeyPath`). Add a
   `LensAttachedDiagnostic` case for a non-literal `readOnly:` argument.
3. Update the `@Lens` macro declaration in `Sources/KeyPathAlgebra/AttachedMacros.swift` to
   the `readOnly: Bool = false` signature.
4. Add the `#inductive(writable:)` form (D2) in `InductiveMacro` + its syntax helper: emit
   the `InductiveWritableKeyPath` namespace; leave the bare `#inductive(_:)` read-only path
   untouched.
5. Update the diagnostic text and any macro doc-comments to describe the default.

### Checklist

- [x] Builder emits either namespace; default is `InductiveWritableKeyPath`
- [x] `@Lens(keyPath:)` → writable value; `@Lens(keyPath:, readOnly: true)` → read-only value
- [x] Non-literal `readOnly:` diagnosed; a `let` hop under the writable default yields a clear compiler error at the generated `value`
- [x] Writable term-former emits the writable family; `#inductive(_:)` unchanged — delivered as the distinctly named `#inductiveWritable(_:)` rather than a `#inductive(writable:)` overload, because overloading a freestanding expression macro defeats Swift's type-directed re-expansion and breaks existing read-only call sites (bug `176e874`)
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — Migrate sites, snapshots, demo, and laws

### Goal

Migrate existing `@Lens` call sites and macro-expansion snapshots to the writable default,
add a writable demo, and verify the lens laws.

### Interfaces

- **Consumes:** Phase 1–3 outputs.
- **Produces:** updated `KeyPathExpansionTests`, updated examples, writable demo, lens-law tests.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Re-snapshot `Tests/InductiveMacroTests/KeyPathExpansionTests.swift` (7 tests) to the
   writable default output; add new cases for `readOnly: true` (unchanged
   `InductiveKeyPath.*` output), the generic `@Lens<Root>` form, and `#inductive(writable:)`.
2. Review the `@Lens(keyPath:)` sites in `KeyPathAlgebraExamples`, `DependentTypeExamples`,
   and `Tests/KeyPathAlgebraTests/RuntimeTests.swift`. All current fixtures use `var` hops,
   so the writable default compiles unchanged; where a site's intent is genuinely read-only,
   move it to `readOnly: true`.
3. Add a writable demo (extend an existing example executable) exercising `get`/`set`/`modify`.
4. Add runtime lens-law tests and verify with `/law-verify`:
   - get∘set: `set` then `get` returns the set value.
   - set∘get: `set(get(x))` leaves `x` unchanged.
   - set∘set: the second `set` wins.

### Checklist

- [x] `KeyPathExpansionTests` re-snapshotted; `readOnly:`/generic/`writable:` cases added and passing
- [x] Example/test `@Lens` sites compile under the writable default; read-only-intent sites use `readOnly: true`
- [x] Writable demo added; `swift run` of affected example executables succeeds
- [x] Lens-law tests pass; `/law-verify` clean for the lens laws
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `RunAllTests` — zero failures
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 5 — Exports, Docs, CHANGELOG

### Goal

Finalise the public API surface, update documentation, and record the CHANGELOG entry.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Audit `Sources/` — `public` on every writable-family type/member intended for the API.
2. DocC comments on all new public symbols (`InductiveWritableKeyPath.*`,
   `WritableKeyPathOperations`, `Getter`/`Setter`/`Lens`, `#inductive(writable:)`, the
   `@Lens` `readOnly:` argument).
3. Update `Vision.md` (Plan 3 section → mark the writable lens as shipped in the
   "Optics as Instances of a Single GADT" status table; `@Lens` default note) and
   `GeneralizedAlgebraicDataTypes.md` §5.4/§5.8/§5.11 to reflect the delivered API — in
   timeless present tense.
4. Run `/context-review`; resolve Must-fix items.
5. Add CHANGELOG entries for all Plan 3 phases; update the Evolution series progress table
   **and** the overall-progress table in `CHANGELOG.md` (advance the Plan 3 phase rows).
6. Note bug `68da14b` (stale `vision-consistency-review` checklist) if the review surfaces it;
   do not block on it.

### Checklist

- [x] All new public symbols have DocC comments
- [x] `Vision.md`/`GADT.md` reflect the shipped writable lens (present tense)
- [x] `/context-review` run; Must-fix items resolved
- [x] CHANGELOG entries added for all phases; Evolution series progress table updated
- [x] Overall-progress table in `CHANGELOG.md` updated (Plan 3 phase rows advanced)
- [x] N/A — no new skills created (this plan introduces no skills; `skill-creator`/CLAUDE.md unaffected)
- [x] N/A — no stale skill references to remove from CLAUDE.md
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files (docs-only, but `public` audit touches source)
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 6 — Commit & Tag

### Goal

Create the `0.3.0` release commit and annotated tag.

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. `git status` — confirm the working tree is clean.
2. Stage any files not yet committed.
3. Commit:

   ```text
   Plan 3 · Phase 6 — Commit & Tag

   Deliver InductiveWritableKeyPath — the read-write lens over a WritableKeyPath step,
   @GADT-generated as the product-family parallel to InductiveKeyPath. Add the
   Getter/Setter/Lens hierarchy, extend the componentKeyPaths algebra to the writable
   family, and make @Lens writable-by-default with a readOnly: opt-out plus an additive
   #inductive(writable:) form.

   Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>
   ```

4. Tag via the merge flow — the annotated `0.3.0` tag lands on the **master merge commit**,
   never the worktree branch. Do **not** run a bare `git tag` in the worktree. Open the PR
   (`/gh-pr-create`), gate it (`/gh-pr-review`), then land and tag in one step with
   `/gh-pr-merge`, which merges to `master` and applies the `0.3.0` tag to the merge commit:

   ```text
   /gh-pr-merge   # merges the PR to master and tags 0.3.0 on the merge commit
   ```

   After the merge, `git describe --tags` on updated `master` reports `0.3.0`.

### Checklist

- [x] Working tree clean
- [x] Commit created with correct message format
- [ ] Tag `0.3.0` on the master merge commit (per project tagging flow)
- [ ] `plans/INDEX.md` Plan 3 row marked complete with PR + tag links

---

## Open Questions

- **Q1 — Home of `Getter`/`Setter`/`Lens`.** Placed in the `InductiveKeyPath` target for
  now (D3/D5). If a later plan wants `InductiveCasePath` to conform `Prism: Getter`, this
  hierarchy may need to move to `TypeFamilies` (the shared support target). Deferred until a
  cross-family need is concrete.
- **Q2 — Algebra generalization mechanism.** D4 fixes the *outcome* (same spellings cover
  the writable family) but leaves the mechanism (a shared protocol bound vs. thin parallel
  conformances) to Phase 2 implementation; `/plan-review` should confirm the chosen bound
  doesn't force a source-breaking change to the existing operator signatures.

---

## Implementation History

- `2f1de5e` Add Plan 3 — InductiveWritableKeyPath: Read-Write Lenses (0.3.0)
- `75439f2` Plan 3 · Phase 0 — Housekeeping
- `636541e` Plan 3 · Phase 1 — Writable family (@GADT-generated)
- `85f7cc7` Plan 3 · Phase 2 — Optic protocol hierarchy + path algebra
- `c4584af` Plan 3 · Phase 3 — Macro surface (@Lens readOnly: + writable term-former)
- `21be3b8` Plan 3 · Phase 4 — Migrate sites, snapshots, demo, and laws
- `0daa0e3` Plan 3 · Phase 5 — Exports, Docs, CHANGELOG
- `cf44b29` Plan 3 · Phase 6 — Commit & Tag
- `7aab3b3` plans/INDEX.md: mark Plan 3 complete
