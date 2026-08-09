# Design: @GADT Macro Completion — `.copyable` Witness + Borrowed Peel Unification

> **Status:** Approved for plan-create  
> **Date:** 2026-08-02  
> **Release:** patch  
> **Refines:** Plan `2026-07-25-full-gadt-dogfooding-self-host-the-optic-families-on-the-macro` (deferred `.copyable` stub, Plan 2.14 D2) and Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk` (deferred Approach C peel unification)
>
> **Post-landing note (2026-08-08):** This design shipped as part of Plan
> `2026-08-02-gadt-macro-completion-copyable-witness-borrowed-peel-unification`
> (tagged `0.3.12` via `plan-tag-on-merge.sh` on the merge commit). Approach C peel
> unification (Phase 4) was a no-op: the Phase 0 gate found that all production
> `.borrowed`-generated families carrying `name: StaticString` fields already conform
> to `NonCopyableInductivePath`; no retroactive extensions were needed. The macro
> decomposition plan (`2026-08-08-gadt-macro-decomposition`) later extracted the
> `@Lens`/`@Prism` expansion logic into the named `GADTMacroPasses` pass pipeline,
> which this design's pass-inventory analysis directly influenced.

---

## Scope

Two independent features shipped together as one squash PR:

1. **`.copyable` vtable witness** — implement the `@GADT(witness: .copyable)` mode that currently emits `copyableWitnessNotYetImplemented`. Generates a `CopyableInduction<Root, Value>` snapshot struct and a `copyableWitness` property on each case struct.
2. **Retroactive `NonCopyableInductivePath` conformances** on `.borrowed` families — add peel-walk access to the `~Copyable` GADT families that currently only support the borrowed-witness walk. No protocol changes; extensions only.

**Explicitly out of scope:**

- `Components` type-level path-length encoding (blocked; deferred to a later plan)
- Lazy/coinductive GADTs (deferred to a theory plan)
- Any `Package.swift` dependency changes

---

## Feature 1: `.copyable` Vtable Witness

### Motivation

`@GADT(witness: .copyable)` currently emits a hard error (`copyableWitnessNotYetImplemented`). Callers that want a storable, escapable witness today must use `.borrowed`, which requires a closure scope and a `~Copyable` value. The `.copyable` mode fills the gap for families whose case structs are `Copyable` and whose callers need to store the witness across call boundaries.

### Design

#### `CopyableInduction<Root, Value>`

A `Copyable`, `Sendable` snapshot struct generated into the namespace enum alongside `Match` and `Visitor`. It has **one stored property per non-generic requirement** in the `operations:` protocol — properties whose return types do not involve `some`, associated types other than `Root`/`Value`, or function arities that make them unsuitable for direct storage.

```swift
// Generated from @GADT(namespace: Chain.self, operations: ChainReducible.self, witness: .copyable)
public struct CopyableInduction<Root, Value>: Copyable, Sendable {
    public var depth: Int    // pre-computed from ChainReducible.depth
    public var match: Match  // discriminator, always included
}
```

Properties are **pre-computed at construction**, not stored as closures. This gives:

- No heap allocation (value type, stack or inline storage)
- No `@escaping` closure captures
- No raw pointer bookkeeping
- `Sendable` conformance at no extra cost

The trade-off: `CopyableInduction` is a snapshot — re-reading a mutable node after mutation would require constructing a new witness. For optics (whose structure is immutable after construction), this is correct.

Generic requirements (`fold`, `accept`, `Visitor`-dispatch) are not included in `CopyableInduction`; they remain on the case struct's own protocols. Only concrete-typed computed properties qualify.

#### `var copyableWitness` on each case struct

```swift
// Generated on each case struct (e.g. Chain.Leaf):
public var copyableWitness: Chain.CopyableInduction<Root, Value> {
    .init(match: self.match, depth: self.depth)
}
```

Construction fills each field by calling the corresponding property on `self`. The compiler monomorphises this to the concrete case type — no runtime dispatch.

#### `CopyableWitnessAssembly`

A new `CopyableWitnessAssembly` struct in `GADTWitnessGeneration.swift`, parallel to `GADTWitnessAssembly`, responsible for:

1. Generating the `CopyableInduction<…>` struct source text (stored-property fields, `init`, `Copyable`/`Sendable` conformances)
2. Generating the `var copyableWitness: …` property source text appended to each case struct

`CopyableWitnessAssembly` does **not** use `BorrowedWitnessMacro.GenerationContext` (no vtable pointer machinery). It operates directly on the `operations:` protocol requirements list extracted from the generated `Induction` protocol source.

#### `GADTMacro.swift` change

The `.copyable` case in `expansion(_:providingPeersOf:in:)` currently emits the error and returns `[]`. It is replaced by a `copyablePeerDeclarations(for:)` path analogous to `borrowedPeerDeclarations(for:)`:

```swift
case .copyable:
    return copyablePeerDeclarations(for: generation)
```

The `GADTDiagnostic.copyableWitnessNotYetImplemented` case and its `MessageID` are removed.

#### What `.copyable` does NOT do

- Does **not** suppress `Copyable` on the `Induction` protocol or case structs (`.borrowed` does; `.copyable` leaves them copyable)
- Does **not** generate `~Escapable` witnesses
- Does **not** generate `_BorrowedWitnessFactory` or raw-pointer helpers
- Does **not** generate mutable (`settable:`) peers — mutable copyable witnesses are out of scope

### Verification

- MacroTesting snapshot: `GADTMacroExpansionTests+Witness.swift` — add a `.copyable` fixture mirroring the existing `.borrowed` tree/chain fixtures
- `GADTExamples`: add `runCopyableWitnessExample()` in a new file `CopyableWitnessExample.swift`, called from `main.swift`
- `BuildProject` zero warnings/errors after removal of the `copyableWitnessNotYetImplemented` diagnostic case

---

## Feature 2: Retroactive `NonCopyableInductivePath` Conformances

### Motivation

The `NonCopyableInductiveKeyPath.Leaf/Branch`, `NonCopyableInductiveCasePath.Leaf/Branch`, and `NonCopyableInductiveWritableKeyPath.Leaf/Branch` types already conform to `NonCopyableInductivePath` (peel walk: `_firstComponent`, `_dropFirstThen`, `componentKeyPaths`). These are hand-written `~Copyable` optic families.

The `@GADT(witness: .borrowed)`-generated families (e.g. `BorrowedChain`, `BorrowedTree` in `GADTExamples`) currently support only the borrowed-witness walk (`withBorrowedWitness`). **Phase 0 determines concretely which `.borrowed` families actually benefit from peel access**, since the `GADTExamples` families lack `name: StaticString` fields and have trivial peel implementations.

### Phase 0 decision gate

Phase 0 reads the shipping source and answers: do any `.borrowed`-generated families in `InductiveKeyPath` (not just `GADTExamples`) exist that both (a) carry `name: StaticString` per case and (b) do not already conform to `NonCopyableInductivePath`? If yes, proceed with retroactive conformances for those families. If no, record the finding and close this feature as already-complete-by-other-means, narrowing the plan to Feature 1 only.

### Conformance shape (if applicable)

Extensions are retroactive — no changes to `@GADT` generation, no changes to the `NonCopyableInductivePath` protocol. Each case struct in the relevant `.borrowed` family gets an extension:

```swift
extension SomeFamily.Leaf: NonCopyableInductivePath {
    // Leaf: no further hops
    public var componentKeyPaths: [String] { [] }
    public borrowing func _firstComponent() -> StaticString? { nil }
    public consuming func _dropFirstThen<R>(_ body: (borrowing some NonCopyableInductivePath & ~Copyable & ~Escapable) -> R) -> R? { nil }
}

extension SomeFamily.Branch: NonCopyableInductivePath {
    // Branch: one hop, then tail
    public var componentKeyPaths: [String] { [String(name)] + tail.componentKeyPaths }
    public borrowing func _firstComponent() -> StaticString? { name }
    public consuming func _dropFirstThen<R>(_ body: (borrowing some NonCopyableInductivePath & ~Copyable & ~Escapable) -> R) -> R? {
        withBorrowedWitness { witness in body(witness) }  // or direct tail dispatch
    }
}
```

### Verification

- `NonCopyableGADTExample.swift` extended with a call to `componentNames(of:)` on a `.borrowed` family (if applicable)
- Existing `NonCopyableInductivePath` law tests pass unchanged — no regression on conformers that already exist

---

## Phase Plan

| Phase | Title | Deliverable |
|---|---|---|
| 0 | Housekeeping + peel-scope gate | Confirm which `.borrowed` families need peel conformances; note any leftover housekeeping from prior plan |
| 1 | `CopyableWitnessAssembly` design fixture | Snapshot test for `.copyable` expansion on a minimal single-recursive shape; assembly struct scaffolded |
| 2 | Implement `.copyable` mode end-to-end | `GADTMacro` + `GADTWitnessGeneration` changes; remove diagnostic; snapshots pass |
| 3 | `GADTExamples` `.copyable` worked example | `CopyableWitnessExample.swift` + `main.swift` wired; `BuildProject` clean |
| 4 | Retroactive `NonCopyableInductivePath` conformances | Extensions on identified `.borrowed` families (or this phase is a no-op per Phase 0 gate) |
| 5 | Tests + `law-verify` | Peel law tests for new conformances; snapshot suite green |
| 6 | DocC + `GeneralizedAlgebraicDataTypes.md` | Update §6.6 (mark `Components` still open); update §3.5 to note `.copyable` shipped; DocC API pages |

---

## Constraints

- Zero warnings — `Package.swift` treats warnings as errors; removing `copyableWitnessNotYetImplemented` must not leave an unused-case warning anywhere
- No `Package.swift` dependency changes
- `NonCopyableInductivePath` protocol is not modified — conformances are purely additive extensions
- `@GADT`-generated `.none` and `.borrowed` paths are not changed by the `.copyable` work

---

## Open Questions

**OQ1 — Generic requirements in `CopyableInduction`.**  
If an `operations:` protocol has a requirement that returns an associated type (e.g. `var elements: [Value]`), should `CopyableInduction` include it? Recommendation: yes, since `Root` and `Value` are the family's own type parameters and appear in the struct's generic signature. Requirements that return opaque types (`some P`) or require non-trivial erasure are excluded and documented in the macro's diagnostic.

**OQ2 — Mutable copyable witnesses.**  
`@GADT(witness: .copyable, settable: "x")` is not in scope for this plan. The `settable:` argument under `.copyable` should emit a warning (not an error) noting that the mutable copyable role is not yet implemented, and proceed with the read-only `.copyable` generation. This avoids a hard failure for callers who combine arguments.
