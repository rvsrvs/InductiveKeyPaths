# GADT Macro Decomposition

> **Release:** patch
> **Landed:** 0.4.9
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

The `@GADT`, `@Lens`, and `@Prism` macros currently expand through a monolithic code path
spread across `Sources/OpticsMacros/` and `Sources/InductiveCasePathSyntax/`. This plan
decomposes that expansion into a named, independently-testable pass pipeline hosted in a new
internal `GADTMacroPasses` target. Each pass has typed inputs and outputs, enabling per-pass
unit tests and making the expansion logic auditable without triggering a full macro build.
Alongside the restructure, the plan resolves two open design constraints: the conditional
extension limitation on foreign types (bug 046f4a59) and the cross-family `isEqual`
inconsistency between Lens and CasePath families (bug a2b3229c).

### Delivered vs. deferred

| | Prior plan end state (0.4.4) | This plan end state |
|---|---|---|
| Lenses | `@Lens` macro generates GADT structs via monolithic expansion in `OpticsMacros` | `@Lens` generation extracted into composable passes in `GADTMacroPasses`; per-pass unit tests |
| Prisms | `@Prism` macro with zero-heap `PrismExtract` static witnesses; monolithic expansion; 046f4a59 open | `@Prism` generation extracted into passes; 046f4a59 formally resolved (strategy chosen in Phase 1) |
| Traversals | deferred | deferred (unchanged) |
| Mixed algebra | `isEqual` cross-family inconsistency open (a2b3229c) | `isEqual` unified via shared pass/extension; symmetry + reflexivity laws verified |

### Unchanged behaviors

- All existing `@GADT`, `@Lens`, `@Prism`, `#inductive`, `#inductiveWritable`, `#keypath` expansion outputs remain source-identical to their pre-plan snapshots.
- `InductiveKeyPath`, `InductiveCasePath`, `InductiveWritableKeyPath` struct constructors and elimination forms remain zero-heap (stack-only).
- Path algebra operators (`~=`, `>=~`, `<=~`, `>~`, `<~`, `isSuperpath(of:)`, `isSubpath(of:)`) are unchanged.
- `EmbeddedGADTSmoke` target builds cleanly after every phase.
- Non-copyable (`NonCopyableInductiveKeyPath`, `NonCopyableInductiveCasePath`) and `BorrowedWitness` behaviour is unchanged; these families are refactored only if their generation already shares code paths with the copyable families.

---

## Non-Goals

- No new public API surface: `GADTMacroPasses` is an internal target invisible to library users.
- No changes to `@Traversal` or `@AffineTraversal` macros (deferred to Plan 4d/5).
- No external `Package.swift` dependency additions — only an internal target is added.
- No changes to path algebra (`~=`, `isSuperpath`, etc.) semantics.
- No migration of test helper types or `GADTExamples` beyond what the pass refactor requires.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Protocol-based pass API introduces dynamic dispatch or compile-time overhead in macro plugin | Med | Benchmark macro expansion time before and after Phase 2; fall back to typed-closure pipeline if overhead exceeds 10 % |
| Snapshot re-records accumulate across phases and stall progress | Med | Re-record MacroTesting snapshots in the same phase commit where the change occurs — never defer to a later phase |
| New `GADTMacroPasses` target breaks `EmbeddedGADTSmoke` due to module visibility | Low | Verify `EmbeddedGADTSmoke` builds after Phase 1 target addition; `GADTMacroPasses` must not appear in embedded product dependencies |
| `isEqual` unification silently breaks existing test assertions | Low | Run full test suite after Phase 4; diff snapshot outputs; law-verify symmetry + reflexivity |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated
- `-warnings-as-errors` on all targets — warnings are build failures
- No `Combine` — `async`/`await` only
- No force unwraps
- No `@escaping` closures outside macro targets (see `coding-standards`)
- `GADTMacroPasses` is an **internal** target only — no `public` surface added to `Package.swift`'s library product
- Pass pipeline must preserve the zero-heap invariant: generated GADT constructors and elimination forms must remain stack-only
- Snapshot re-records must occur in the same phase commit as the triggering change

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Pass API shape | Macro expansion must be decomposed into independent, testable units | Protocol conformance (swappable implementations) vs. typed-function / closure pipeline (simpler, no vtable) | **Open — settled in Phase 1** (see below) |
| D2 | Conditional extension resolution (046f4a59) | `MemberMacro` cannot emit conditional extensions on foreign types; `InductiveCasePath` conformances need conditional `preview`/`review` | Static `PrismExtract` witness protocol (already in place), peer macro emitting a top-level extension, explicit non-conditional conformance stubs | **Open — settled in Phase 3** (see below) |
| D3 | Non-copyable pass sharing | `NonCopyableInductiveKeyPath`/`NonCopyableInductiveCasePath` share generation logic with copyable families | Separate extracted passes per family vs. single generic pass parameterised by copyability | Non-copyable families reuse copyable passes where structurally identical; separate passes only where `~Copyable` constraints diverge |

### D1 — Pass API shape

The central design question is whether each pass should be expressed as a protocol conformance
— enabling alternative implementations, easier mocking, and compositional chaining via
`some PassProtocol` — or as a plain typed function (or closure) — simpler, no vtable,
transparent to the compiler, and sufficient if the pipeline is always linear.

Protocol conformances pay an abstraction tax (existential boxing, indirect calls) that is
acceptable in a test target but undesirable inside a macro plugin that runs at compile time
for every annotated type. The closure approach avoids this but gives up swappability.

A hybrid is possible: a protocol with a single `func run(_ input: Input) -> Output` requirement
backed by a concrete `struct` wrapping a closure. This preserves testability without introducing
dynamic dispatch in the plugin's hot path.

Phase 1 settles this by prototyping one pass (e.g. struct-shape validation) under each
approach and measuring wall-clock expansion time on the `GADTExamples` target before choosing.

```swift
// Candidate A — protocol-based
protocol GADTPass {
    associatedtype Input
    associatedtype Output
    func run(_ input: Input) throws -> Output
}

// Candidate B — typed closure (no vtable)
struct GADTPass<Input, Output> {
    let run: (Input) throws -> Output
}
```

### D2 — Conditional extension resolution (046f4a59)

`MemberMacro` cannot emit a `extension InductiveCasePath.Leaf: Prism where ...` conditional
conformance because the type is declared in a different module. The current workaround is the
`PrismExtract` static witness protocol — an associated type carrying `preview`/`review` as
static functions — which avoids the extension entirely.

Phase 3 evaluates whether this workaround is sufficient for the full pass-extracted model or
whether a peer macro (emitting a peer top-level extension alongside the annotated type) would
give a cleaner API. The existing `PrismExtract` path is the safe fallback if the peer macro
approach reveals new Swift limitations.

```swift
// Current workaround (PrismExtract static witness)
protocol PrismExtract {
    associatedtype Root
    associatedtype Value
    static func extract(_ root: Root) -> Value?
    static func embed(_ value: Value) -> Root
}

// Peer macro alternative (emits adjacent extension in same module)
@Prism          // MemberMacro: generates Leaf/Branch structs
@PrismConform   // PeerMacro: emits conditional conformance extension
enum MyEnum { case foo(Int) }
```

### D3 — Non-copyable pass sharing

The non-copyable GADT families (`NonCopyableInductiveKeyPath`, `NonCopyableInductiveCasePath`)
are generated by code paths that partially overlap with the copyable families. Where the
struct shape generation is identical (namespace, Leaf/Branch structure, hop tokens), non-copyable
families will be served by the same extracted pass parameterised by a `CopyabilityMode` enum.
Where `~Copyable` constraints require divergent code (borrow witness generation, `peel`
mechanics), a separate pass is introduced. This avoids both duplication and forced unification
of structurally different logic.

```swift
enum CopyabilityMode { case copyable, nonCopyable }

// Shared struct-shape pass — parameterised
struct GADTStructShapePass: GADTPass {
    let mode: CopyabilityMode
    func run(_ input: GADTStructShapeInput) throws -> GADTStructShapeOutput { ... }
}
```

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Pass pipeline architecture documented and target created | 1 | Architecture doc; `GADTMacroPasses` target; D1 settled | `EmbeddedGADTSmoke` builds; `BuildProject` zero warnings |
| `@Lens` + key-path macros extraction | 2 | Extract Lens/KeyPath passes; per-pass unit tests | MacroTesting snapshots identical; per-pass tests green; `EmbeddedGADTSmoke` |
| `@Prism` extraction + 046f4a59 | 3 | Extract Prism passes; D2 settled and implemented | MacroTesting snapshots identical; `EmbeddedGADTSmoke` |
| Cross-family `isEqual` unification (a2b3229c) | 4 | Shared `isEqual` pass or extension; law-verify | `law-verify` symmetry + reflexivity; full test suite green |
| Docs and CHANGELOG | 5 | `GeneralizedAlgebraicDataTypes.md`; spec annotation; CHANGELOG | `/context-review` clean |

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

Extract `@Prism` generation into passes and formally resolve the conditional-extension
constraint from bug 046f4a59 — choosing between static `PrismExtract` witnesses, a peer
macro, or explicit conformance stubs (D2).

1. Review `PrismExtract` static witnesses and the conditional-extension constraint (046f4a59)
2. Settle D2: record the chosen strategy in the Decision Log
3. Extract Prism generation logic into named passes in `GADTMacroPasses/PrismPasses.swift`
4. Write `Tests/GADTMacroPassesTests/PrismPassTests.swift` with per-pass output assertions
5. Re-run the MacroTesting snapshot suite
6. Verify `EmbeddedGADTSmoke` builds; close bug 046f4a59
7. Run the full phase gate

- [x] D2 settled, recorded in Decision Log and architecture spec
- [x] Prism passes extracted into `GADTMacroPasses`; `OpticsMacros` delegates to them
- [x] Per-pass unit tests in `Tests/GADTMacroPassesTests/PrismPassTests.swift` — all green
- [x] MacroTesting snapshots pass
- [x] Bug 046f4a59 closed in git-bug
- [x] `EmbeddedGADTSmoke` builds with zero errors and zero warnings

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

Unify the `isEqual(to:)` implementations across `InductiveKeyPath` (Lens) and
`InductiveCasePath` (Prism) families so that both satisfy symmetry and reflexivity; close
bug a2b3229c.

1. Audit the current `isEqual(to:)` implementations
2. Decide: shared `IsEqualPass` or protocol-extension helper
3. Implement the chosen approach with symmetry + reflexivity for same-type case
4. Add law-verify cases: reflexivity and symmetry for all GADT leaf and branch nodes
5. Run the full test suite; close bug a2b3229c
6. Verify `EmbeddedGADTSmoke` builds
7. Run the full phase gate

- [x] `isEqual(to:)` unified: symmetry + reflexivity hold for `InductiveKeyPath` and `InductiveCasePath`
- [x] law-verify cases for reflexivity and symmetry added and green
- [x] Bug a2b3229c closed in git-bug
- [x] Full test suite green (no regressions)
- [x] `EmbeddedGADTSmoke` builds with zero errors and zero warnings

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

Finalise documentation — update `GeneralizedAlgebraicDataTypes.md` to reflect the
pass-pipeline architecture, annotate the 2026-08-02 spec doc, and add CHANGELOG entries for
all phases.

1. Audit `Sources/GADTMacroPasses/` for accidental `public` exports; fix any found.
2. Update `GeneralizedAlgebraicDataTypes.md` with pass-pipeline description.
3. Add post-landing annotation to `docs/specs/2026-08-02-gadt-macro-completion-copyable-witness-peel-unification-design.md`.
4. Add DocC comments to internal `GADTMacroPasses` types.
5. Run `/context-review`; resolve all Must-fix items.
6. Remove stale skill references from CLAUDE.md introduced by this plan.
7. Add CHANGELOG entries for all phases (0-4).
8. Update Evolution series progress table if applicable.

- [x] `GeneralizedAlgebraicDataTypes.md` updated to reflect pass-pipeline architecture
- [x] `docs/specs/2026-08-02` spec annotated with post-landing note
- [x] `GADTMacroPasses` has no accidental `public` exports
- [x] DocC comments on new internal `GADTMacroPasses` types
- [x] `/context-review` run; all Must-fix items resolved
- [x] Stale skill references removed from CLAUDE.md
- [x] CHANGELOG entries added for all phases (0-4)
- [x] Evolution table updated if applicable
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

Create the plan-final commit on `wt/slot1`. The annotated release tag is assigned at land.

1. `git status` — confirm the working tree is clean.
2. Stage any files not yet committed.
3. Commit with message naming the plan label and release kind.
4. Do NOT run `git tag -a` on this branch.

- [x] Working tree clean after final commit
- [x] Commit message names plan label (`2026-08-08-gadt-macro-decomposition`) and release kind (`patch`)
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`
