# @GADT Macro Completion: `.copyable` Witness + Borrowed Peel Unification

> **Release:** patch
> **Landed:** 0.3.35
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

This plan ships two deferred features from the GADT uplift arc. Feature 1 implements the `@GADT(witness: .copyable)` macro mode, which currently emits a hard `copyableWitnessNotYetImplemented` error; it generates a `CopyableInduction<Root, Value>: Copyable, Sendable` snapshot struct and a `var copyableWitness` property on each case struct. Feature 2 retroactively adds `NonCopyableInductivePath` conformances on `.borrowed`-generated families that carry named fields, giving them peel-walk access alongside the existing borrowed-witness surface — or records the gate decision if no qualifying families exist.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| `.copyable` witness | Hard `copyableWitnessNotYetImplemented` error (`2026-07-25-full-gadt-dogfooding-self-host-the-optic-families-on-the-macro` D2 deferred) | `CopyableInduction<Root,Value>` snapshot struct + `var copyableWitness` generated; diagnostic removed |
| Borrowed peel unification | `NonCopyableInductivePath` on hand-written optics only (`2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk` Approach C deferred) | Retroactive extensions on identified `.borrowed` families, or documented no-op per Phase 0 gate |
| `Components` type | Deferred (language feature gap) | Still deferred |
| Embedded smoke | Host-executable fallback (`2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk` Phase 6 gap) | Unchanged — addressed by parallel Plan B |

### Unchanged behaviors

- All existing `@GADT(witness: .borrowed)` expansions produce identical output
- All existing `@GADT(witness: .none)` (default) expansions produce identical output
- `NonCopyableInductivePath` protocol definition is not modified
- Hand-written conformances (`NonCopyableInductiveKeyPath`, `NonCopyableInductiveCasePath`, `NonCopyableInductiveWritableKeyPath`) are not touched
- `Package.swift` dependency set is not changed

---

## Non-Goals

- Mutable copyable witnesses — `@GADT(witness: .copyable, settable: "x")` is not implemented; passing `settable:` with `.copyable` emits a warning (not an error) and proceeds with read-only generation
- `Components` type-level path-length encoding (dependency gap; deferred)
- Coinductive / lazy GADT families (theory horizon; deferred)
- Embedded-Swift smoke build script (parallel Plan B)
- Any `Package.swift` dependency changes

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `CopyableInduction` field discovery misses requirements with opaque or associated return types | Med | Phase 1 snapshot fixture exercises the boundary; Phase 2 adds a diagnostic for excluded requirements |
| Phase 0 gate finds no qualifying `.borrowed` families — plan scope narrows | Low | Phase 4 becomes a documented no-op; plan still delivers Feature 1 in full |
| Removing `copyableWitnessNotYetImplemented` leaves an unused-case warning | Low | Verify with `BuildProject` immediately after removal; fix any residual `switch` exhaustiveness gaps |
| MacroTesting snapshot re-record required | Low | Follow `coding-standards` §10.5 macro re-record procedure |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated
- `-warnings-as-errors` on all targets — warnings are build failures
- No `Combine` — `async`/`await` only
- No force unwraps
- No `@escaping` closures outside macro targets
- `CopyableInduction` must be `Copyable` and `Sendable` — no raw pointers, no `~Copyable` suppression
- `NonCopyableInductivePath` protocol is not modified — conformances are purely additive extensions

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Snapshot struct over closure vtable for `.copyable` | `.borrowed` uses raw `UnsafePointer` closures; `.copyable` needs `Copyable + Sendable` | (A) Closure vtable with `@Sendable` captures; (B) Snapshot struct with pre-computed stored properties | B — snapshot struct: no heap, no closures, `Sendable` for free |
| D2 | Retroactive extensions for peel unification | Modifying `@GADT` generation or the protocol would break existing conformers | (A) Modify `@GADT` generation; (B) Change `NonCopyableInductivePath`; (C) Retroactive extensions only | C — purely additive, no protocol changes, no macro changes |
| D3 | Phase 0 gate to scope peel conformances | `GADTExamples` `.borrowed` families lack `name: StaticString` fields; peel may be vacuous | Unconditionally add conformances; gate on Phase 0 evidence | Gate — avoid phantom conformances on families with no peel benefit |

### D1 — Snapshot struct over closure vtable for `.copyable`

The `.borrowed` witness mode generates raw `UnsafePointer` closures inside `InductionVTable` so the `~Copyable` case struct can be accessed without copying its non-copyable value. For `.copyable`, the case struct is already `Copyable`, so pointer indirection is unnecessary. A snapshot struct (`CopyableInduction<Root, Value>`) with one stored property per concrete requirement is filled at construction by calling each requirement on `self`. This gives zero heap allocation (value type), zero closure captures, and `Sendable` conformance at no extra cost. The trade-off is staleness on mutation — but optic families whose structure is immutable after construction are unaffected.

```swift
// Generated from @GADT(namespace: Chain.self, operations: ChainReducible.self, witness: .copyable)
public struct CopyableInduction<Root, Value>: Copyable, Sendable {
    public var depth: Int   // pre-computed from ChainReducible.depth; no closure
    public var match: Match
}
// Generated on each case struct (e.g. Chain.Leaf):
public extension Chain.Leaf {
    var copyableWitness: Chain.CopyableInduction<Root, Value> {
        .init(match: self.match, depth: self.depth)
    }
}
```

### D2 — Retroactive extensions for peel unification

`NonCopyableInductivePath` is a stable protocol used by the hand-written optic families. Modifying it or `@GADT` generation would require updating all existing conformers. Adding conformances retroactively (Approach C) is purely additive: no source breakage, no macro rewrite, no protocol change. The protocol requires only `componentKeyPaths: [String]` — the `_firstComponent`/`_dropFirstThen`/`_checkPrefix` primitives are on the `@GADT`-generated `Induction` protocol, not on `NonCopyableInductivePath`. Declaration order matters: `Leaf` must be declared before `Branch` because `Branch.componentKeyPaths` recurses into `tail.componentKeyPaths`, which only compiles once the base-case `Leaf` conformance is in scope.

```swift
// Leaf first — base case for Branch's recursion; conformance claim and body combined.
extension SomeFamily.Leaf: NonCopyableInductivePath {
    #if !EMBEDDED_SWIFT
    public var componentKeyPaths: [String] { [] }
    #endif
}

// Branch: conformance claim separate from property (SE-0390 restates ~Copyable suppression).
extension SomeFamily.Branch: NonCopyableInductivePath where Tail: ~Copyable {}

public extension SomeFamily.Branch where Tail: ~Copyable {
    #if !EMBEDDED_SWIFT
    // tail.componentKeyPaths compiles because SomeFamily.Leaf conforms (declared above).
    var componentKeyPaths: [String] { [name.nameString] + tail.componentKeyPaths }
    #endif
}
```

### D3 — Phase 0 gate to scope peel conformances

The `GADTExamples` `.borrowed` families (`BorrowedChain`, `BorrowedTree`) are compile fixtures; they lack `name: StaticString` fields and have trivial structure. Phase 0 reads the production source to determine whether any `.borrowed`-generated types in `Sources/` both carry named fields and lack `NonCopyableInductivePath` conformance. If none qualify, Phase 4 is recorded as a no-op and the plan still delivers Feature 1 unchanged. The gate prevents adding phantom conformances that provide no peel benefit.

---

## Architectural Notes

The `## Decision Log` above is the authoritative architectural notes section for this plan. D1 documents the snapshot-struct vs closure-vtable choice for `.copyable` and establishes the no-heap, no-closure invariant for `CopyableInduction`. D2 documents the retroactive-extension approach for peel unification — critically, `NonCopyableInductivePath` requires only `componentKeyPaths: [String]`; the `_firstComponent`/`_dropFirstThen`/`_checkPrefix` primitives are generated by `@GADT` onto the `Induction` protocol for Copyable families and are NOT part of `NonCopyableInductivePath`. D3 documents the Phase 0 gate that scopes the peel unification work. See the design spec at `docs/specs/2026-08-02-gadt-macro-completion-copyable-witness-peel-unification-design.md` for the full rationale.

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

Confirm the tree is clean and determine which (if any) `.borrowed`-generated families in `Sources/` lack `NonCopyableInductivePath` conformance and carry `name: StaticString` per-case fields.

- **Consumes:** `Sources/` (existing `.borrowed` GADT families)
- **Produces:** Gate decision annotation in this plan file — qualifying `.borrowed` families list (consumed by Phase 4 Interfaces)

Prior plan's final phase checklist complete `[x]` (wt/slot1 clean tree).

1. Run `git status` — confirm working tree is clean; commit any orphaned files with a phase-0 message naming this plan's label.
2. Grep `Sources/` for `@GADT` usages with `witness: .borrowed`; list the resulting families.
3. For each family, check whether its case structs already conform to `NonCopyableInductivePath`.
4. For each family, check whether its case structs carry a `name: StaticString` per-case field.
5. Record the gate decision: which families (if any) qualify for Phase 4 retroactive conformances.
6. If no families qualify, note "Phase 4: no-op — no qualifying `.borrowed` families found" in this plan file.

- [x] Working tree clean after any housekeeping commit
- [x] Gate decision recorded: qualifying `.borrowed` families listed (may be empty)
- [x] No annotated release tag created in this phase

---

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

Scaffold the `CopyableWitnessAssembly` struct in `GADTWitnessGeneration.swift` and add a failing MacroTesting snapshot test for a minimal `.copyable` expansion.

- **Consumes:** `GADTWitnessAssembly` (existing parallel struct to model after); `GADTGeneration` (operations requirements list)
- **Produces:** `CopyableWitnessAssembly` struct skeleton in `GADTWitnessGeneration.swift`; `Tests/InductiveMacroTests/GADTMacroExpansionTests+CopyableWitness.swift` (failing snapshot baseline)

Phase 0 checklist all `[x]`.

1. Open `Sources/OpticsMacros/GADTWitnessGeneration.swift`. Add a `CopyableWitnessAssembly` struct below `GADTWitnessAssembly` with the same general shape but no vtable or pointer logic:

   ```swift
   struct CopyableWitnessAssembly {
       let generation: GADTGeneration
       // Returns String source text (caller converts to DeclSyntax via "\(raw: …)")
       var copyableInductionStruct: String { fatalError("not yet implemented") }
       var copyableWitnessProperty: String { fatalError("not yet implemented") }
   }
   ```

2. Create `Tests/InductiveMacroTests/GADTMacroExpansionTests+CopyableWitness.swift` (the `InductiveMacroTests` target — same location as `GADTMacroExpansionTests+Witness.swift`). Add a snapshot test exercising `@GADT(namespace: Chain.self, witness: .copyable)` on a single-recursive shape. Run it to record the current (error) expansion as the baseline.

3. Run `XcodeRefreshCodeIssuesInFile` on changed files to confirm no type errors.

- [x] `CopyableWitnessAssembly` struct scaffold present in `GADTWitnessGeneration.swift`
- [x] `GADTMacroExpansionTests+CopyableWitness.swift` created with failing snapshot baseline
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

Replace the `copyableWitnessNotYetImplemented` stub with a full `.copyable` code path that generates `CopyableInduction<Root, Value>` and `var copyableWitness`; snapshot tests pass.

- **Consumes:** `CopyableWitnessAssembly` skeleton (Phase 1); `GADTDiagnostic.copyableWitnessNotYetImplemented` (to remove); `GADTGeneration` (operations requirements list)
- **Produces:** `copyablePeerDeclarations(for:)` in `GADTMacro.swift`; complete `CopyableWitnessAssembly` implementation; `GADTDiagnostic.copyableWitnessNotYetImplemented` removed

Phase 1 checklist all `[x]`.

1. In `GADTWitnessGeneration.swift`, implement `CopyableWitnessAssembly.copyableInductionStruct`:
   - Extract the list of concrete-typed `operations:` protocol requirements (exclude return types that are `some P`, secondary associated types, or function arity > 0).
   - Generate `public struct CopyableInduction<Root, Value>: Copyable, Sendable` with one `public var` per qualifying requirement plus `public var match: Match`.
   - Generate a memberwise `init`.
   - Emit a diagnostic (warning, not error) for each excluded requirement, naming the exclusion reason.

2. Implement `CopyableWitnessAssembly.makeCopyableWitnessProperty()`:
   - Generate `public var copyableWitness: Namespace.CopyableInduction<Root, Value>` on each case struct.
   - Body calls `.init(match: self.match, req1: self.req1, …)` for each stored property.

3. In `GADTMacro.swift`, add `copyablePeerDeclarations(for:)` and wire the `.copyable` switch arm:

   ```swift
   case .copyable:
       return copyablePeerDeclarations(for: generation)
   ```

4. Remove `GADTDiagnostic.copyableWitnessNotYetImplemented` and its `MessageID`. Verify no `switch` or match site references it.

5. Add a snapshot fixture for `@GADT(witness: .copyable, settable: "x")` and verify the warning path (OQ2).

6. Re-record MacroTesting snapshots; confirm they show the expected `CopyableInduction` source.

- [x] `copyablePeerDeclarations(for:)` implemented and wired in `GADTMacro.swift`
- [x] `CopyableWitnessAssembly` fully implemented (no `fatalError` stubs remain)
- [x] `GADTDiagnostic.copyableWitnessNotYetImplemented` removed; zero unused-symbol warnings
- [x] Warning emitted for `settable:` + `.copyable` combination (not a hard error)
- [x] MacroTesting snapshots re-recorded and passing
- [x] Verified by — `GADTMacroExpansionTests+CopyableWitness` snapshot suite green
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

Add `CopyableWitnessExample.swift` to `GADTExamples`, wire it in `main.swift`, and confirm `BuildProject` is clean with the end-to-end `.copyable` path exercised.

- **Consumes:** `GADTExamples.swift` (`Chain` family); `CopyableInduction` and `copyableWitness` (Phase 2)
- **Produces:** `Sources/GADTExamples/CopyableWitnessExample.swift`; `runCopyableWitnessExample()` called from `main.swift`

Phase 2 checklist all `[x]`.

1. Create `Sources/GADTExamples/CopyableWitnessExample.swift`. Apply `@GADT(namespace: CopyableChain.self, operations: ChainReducible.self, witness: .copyable)` to a new `CopyableChain` signature (or annotate an existing family if the protocol allows it without conflict).

2. Demonstrate storing a `CopyableInduction` witness across a call boundary. `@GADT` generates case structs named after the `Signature` cases (`Leaf`, `Branch`, etc.); pick whichever case the new `CopyableChain.Signature` enum defines:

   ```swift
   // Assume CopyableChain.Signature has cases `leaf` and `branch(head:tail:)`.
   // @GADT generates CopyableChain.Branch<Root, Value> for the `branch` case.
   let node = CopyableChain.Branch<Void, Int>(head: 1, tail: .leaf)
   let witness = node.copyableWitness  // stored as a plain let — motivating use case
   print(witness.depth)
   ```

3. Add `public func runCopyableWitnessExample()` and call it from `main.swift`.

4. Run `XcodeRefreshCodeIssuesInFile` on changed files; then `BuildProject`.

- [x] `CopyableWitnessExample.swift` created; compiles cleanly
- [x] `runCopyableWitnessExample()` wired in `main.swift`
- [x] `CopyableInduction` witness stored as a plain `let` across a call boundary
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

Add `NonCopyableInductivePath` conformance extensions to each qualifying `.borrowed` family identified in Phase 0, or record this phase as a no-op if none qualify.

- **Consumes:** Phase 0 gate decision (qualifying `.borrowed` families list); `NonCopyableInductivePath` protocol
- **Produces:** Extension source files (or no new files if no-op); `NonCopyableGADTExample.swift` augmented (if applicable)

Phase 3 checklist all `[x]`.

1. Read the Phase 0 gate decision. If no families qualify, mark all implementation checklist items `[~]` (not applicable), commit a one-line note, and proceed to Phase 5.

2. For each qualifying family, create `Sources/<Target>/<Family>+NonCopyableInductivePath.swift`. `NonCopyableInductivePath` requires only `componentKeyPaths: [String]` — the `_firstComponent`/`_dropFirstThen`/`_checkPrefix` primitives belong to the `@GADT`-generated `Induction` protocol, not this protocol. Declare `Leaf` before `Branch` in each file: `Branch.componentKeyPaths` recurses into `tail.componentKeyPaths`, which requires the `Leaf` conformance to already be in scope.

   ```swift
   // Leaf first — base case for Branch's recursion.
   extension SomeFamily.Leaf: NonCopyableInductivePath {
       #if !EMBEDDED_SWIFT
       public var componentKeyPaths: [String] { [] }
       #endif
   }

   // Branch conformance claim (SE-0390: restate ~Copyable suppression).
   extension SomeFamily.Branch: NonCopyableInductivePath where Tail: ~Copyable {}

   public extension SomeFamily.Branch where Tail: ~Copyable {
       #if !EMBEDDED_SWIFT
       // tail.componentKeyPaths compiles because SomeFamily.Leaf conforms (declared above).
       var componentKeyPaths: [String] { [name.nameString] + tail.componentKeyPaths }
       #endif
   }
   ```

3. In `NonCopyableGADTExample.swift` (or a new example file), add a `componentNames(of:)` call on the newly conforming family to prove peel-walk end-to-end.

4. Run `XcodeRefreshCodeIssuesInFile` on changed files; then `BuildProject`.

- [x] Gate decision from Phase 0 applied (no-op documented or conformances added)
- [x] All qualifying `.borrowed` case structs conform to `NonCopyableInductivePath`
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings after conformance extensions added
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

Confirm all peel law tests pass for new conformances and the snapshot suite is fully green.

- **Consumes:** Retroactive conformances (Phase 4)
- **Produces:** Passing `RunAllTests`; snapshot suite green

Phase 4 checklist all `[x]`.

1. Run `RunAllTests` via Xcode MCP (`mcp__xcode-tools__RunAllTests`); fix any failures.
2. No `/law-verify` target covers `NonCopyableInductivePath` peel-conformance laws — the skill accepts `lens`, `prism`, and `algebra` targets only. Regression for new conformances is covered by `RunAllTests` (Step 1). Document this gap explicitly: "peel-conformance laws not covered by `law-verify`."
3. Run `XcodeRefreshCodeIssuesInFile` on any files touched by test fixes.

- [x] `RunAllTests` — all tests pass
- [x] No applicable `/law-verify` target for peel-conformance laws — documented above
- [x] Verified by — `GADTMacroExpansionTests+CopyableWitness` snapshot suite green
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

Finalise the public API surface, update documentation, and record the CHANGELOG entry.

Phase 5 checklist all `[x]`.

1. Audit `Sources/` — add `public` to any `CopyableInduction` type or member that belongs in the public API.
2. Add DocC documentation comments on all new public symbols: `CopyableInduction`, `copyableWitness`, and any new `NonCopyableInductivePath` extension conformances.
3. Update `GeneralizedAlgebraicDataTypes.md`:
   - `.copyable` witness section: note that `.copyable` is now implemented.
   - §6.6 (`Components` type): mark still open (not changed by this plan).
   - Approach C peel unification section: update with Phase 4 outcome.
4. Create or update any skills introduced by this plan; invoke `skill-creator` for each.
5. Fix any `Vision.md` or `VisionSupplement.md` inconsistencies introduced by this plan.
6. Run `/context-review`; resolve all Must-fix items before proceeding.
   - `CLAUDE.md` must remain a map (≤ 100 lines, no duplicated skill procedures).
   - All skill `description:` fields must be WHEN-only, third person, ≤ 500 chars.
7. Remove any stale skill references from `CLAUDE.md`.
8. Add CHANGELOG entries for all phases completed in this plan.
9. Update the Evolution series progress table in `CHANGELOG.md` if applicable.

- [x] All new public symbols have DocC comments
- [x] `GeneralizedAlgebraicDataTypes.md` updated for `.copyable` status and Phase 4 outcome
- [x] `Vision.md` reflects current API (no stale type or namespace names)
- [x] `VisionSupplement.md` inconsistencies fixed (if any introduced by this plan)
- [x] Evolution table in `CHANGELOG.md` updated if applicable (GADT macro capability change)
- [x] `Evolution.md` N/A confirmed: feature-addition patch — no new prohibited constructs, no removed constructs
- [x] New skills created if applicable (invoked `skill-creator`); `CLAUDE.md` updated if needed
- [x] `/context-review` run; all Must-fix items resolved
- [x] Stale skill references removed from `CLAUDE.md`
- [x] CHANGELOG entries added for all phases
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

---

## Phase `phase-7` — [x]

> **Depends on:** phase-6

Create the plan-final commit on the feature branch. The annotated release tag is not created here — it is computed at land from the header `Release:` kind and origin's max tag.

Phase 6 checklist all `[x]`.

1. `git status` — confirm working tree is clean (or only intentional final files).
2. Stage any files not yet committed.
3. Commit with message naming the plan label (date-slug), not an invented version:

   ```text
   Plan 2026-08-02-gadt-macro-completion-copyable-witness-borrowed-peel-unification · Phase 7 — Commit & Tag

   Implements @GADT(witness: .copyable): generates CopyableInduction<Root,Value> snapshot struct
   and var copyableWitness on each case struct; removes copyableWitnessNotYetImplemented diagnostic.
   Retroactive NonCopyableInductivePath conformances added to qualifying .borrowed families (or
   documented as no-op per Phase 0 gate).
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on the feature branch. The land path / `plan-tag-on-merge` stamps the version on the master merge commit and fills `> **Landed:** X.Y.Z` in the plan header.

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---
