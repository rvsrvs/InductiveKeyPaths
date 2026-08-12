# Keyed Hop Identity and Metatype Factories

> **Release:** patch
> **Landed:** _assigned at land_
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

The 2026-08-11 predecessor plan (`2026-08-11-inductive-macro-dependent-hop-rewrite`, landed
0.4.22) introduced `DependentHop`/`DependentWritableHop` and the IIFE macro spine but left
`hopID: PathHopID` unresolved for the closure-local `_H0…_H{N-1}` structs — the spine still
spelled out `step:`/`hopID:` inline at every node, and 6+ hop expansions crashed the
`assertMacro` test harness (bug `1a36a0a`) because the type-checker had to resolve the full
`_H0.Value → … → _H{N-1}.Value` associated-type chain inside a single deeply-nested expression.
This plan closes that gap: it formalizes and lands work already implemented and committed on
`wt/slot1` (commits `cc011def`, `a9caa4c9`, `9f5caea1`, `7d746c4d`) that derives `hopID`
automatically from Swift's per-property key-path interning and replaces the inline `step:`/
`hopID:` spine with metatype-only `leaf(_:)`/`branch(_:tail:)` factory calls, eliminating both
the boilerplate and the crash as a side effect. It also makes one refinement beyond the
already-committed code: `hopID` moves out of the `DependentHop`/`DependentWritableHop`
protocol requirement list entirely and becomes a non-overridable extension property (D1) —
every conformer's derivation is identical, so a requirement-plus-default only offered an unused
override hook that could silently break the interning invariant. Finally, since the point of
this and the preceding several plans is to keep the example targets demonstrating idiomatic
`#inductive`/`#inductiveWritable` usage, this plan wires the simplified factory form into the
example files that still construct paths manually with `step:`/`hopID:` and token types.

| | Prior plan end state | This plan end state |
|---|---|---|
| Lenses | `#inductive` IIFE spine spells `step:`/`hopID:` inline per hop; no `hopID` default; 8 example files still construct paths manually with token types | `leaf(_:)`/`branch(_:tail:)` metatype factories; `hopID` auto-derived from `PathHopID(value)` as a non-requirement extension property — no generated token types for `InductiveKeyPath`; example files wired to the factory/macro form |
| Prisms | `InductiveCasePath` requires `@Lens`/`@Prism`-generated `XxxHop` token types for `hopID` | unchanged — `CasePath` is not a `KeyPath` subtype, so no interning mechanism exists; token generation remains required (out of scope for this plan) |
| Traversals | deferred | deferred — `InductiveTraversal` `hopID` addition is a separate plan requiring `@GADT` regeneration |
| Mixed algebra | no verified relationship between `DependentHop` and `DependentWritableHop` hop identity | cross-family equality formalized (§1 of the spec) and verified by an explicit test in Phase 3: for the same property, `PathHopID` from its `DependentWritableHop`'s `.value` equals `PathHopID` from its `DependentHop`'s `.value` |

- `@Lens`-attached macro expansion continues to emit the flat `Leaf`/`Branch` spine using
  `PathHopID(XxxHop.self)` against generated token types — `InductiveKeyPathExprBuildInput`
  defaults `isFreestanding` to `false`, and `LensAttachedMacro` does not opt in.
- `InductiveCasePath` token-type generation via `@Prism`/`@Traversal` is unchanged — no
  key-path interning mechanism applies to `CasePath<Root, Value>`.
- `@GADT`-generated `Leaf`/`Branch` memberwise constructors (`step:hopID:` / `step:hopID:tail:`)
  are unchanged and remain the underlying primitive the new factories delegate to.
- Existing `InductiveKeyPath`/`InductiveWritableKeyPath` public API (`components`, `~=`,
  order operators, `isSuperpath(of:)`/`isSubpath(of:)`) is unchanged.

---

- `InductiveCasePath` token-free identity — blocked on a non-key-path interning mechanism; no
  such mechanism exists for `CasePath`.
- `InductiveTraversal` `hopID` addition — separate plan; requires `@GADT` regeneration.
- `@GADT`-generated factory overloads — `@GADT` has no knowledge of `DependentHop`; the
  `leaf(_:)`/`branch(_:tail:)` overloads remain hand-written extensions, a deliberate
  separation of concerns documented in spec §3.
- Re-deriving or migrating the `@Lens` attached-macro token-type spine — it is explicitly
  retained, not touched by this plan.
- Rewriting `InductiveCasePathExamples/*`, `GADTExamples/*`, or `BorrowedWitnessExamples.swift`
  to use the new factories — those demonstrate a different macro/primitive (`@Prism`, raw
  `@GADT` construction, `@BorrowedWitness`), not `#inductive`/`#inductiveWritable` usage.

---

| Risk | Likelihood | Mitigation |
|---|---|---|
| CHANGELOG prose (Phase 4, not yet written) drifts from actual committed behavior since it is written after the fact from the spec rather than test-first | Med | Verify each phase's described behavior against the actual diff (`git show <sha>`) before writing CHANGELOG prose; do not transcribe the spec's prose uncritically |
| Cross-family `PathHopID` equality (spec §1) is asserted but was not empirically tested before this plan | Med | Phase 3 adds a dedicated test asserting `PathHopID(readonly hop) == PathHopID(writable hop)` for the same property; a failure here is a real finding, not something to route around |
| Phases 1–3 verify pre-existing commits rather than writing new code — verification could become superficial (file-existence check only) instead of confirming the phase gate (build/lint/test green) | Med | Each phase's checklist runs the full standard phase gate (`BuildProject`, `swiftformat`, `swiftlint`, `code-review`) against the already-committed files, not just a diff review |
| Bug `1a36a0a` is still `[open]` in git-bug despite the fix already being committed (commit message and spec both claim it closed) | Low | Phase 3 explicitly closes `1a36a0a` via `git bug` only after re-confirming the previously-disabled tests pass |
| Removing `hopID` from the protocol requirement list (D1 refinement) is a source-breaking change if any conformer outside the macro-internal `_H{n}` structs explicitly implements `static var hopID` | Low | Grep the whole tree for `var hopID` implementations before editing; `DependentHop`/`DependentWritableHop` are documented macro-internals with no known external conformers |
| Phase 4's mechanical conversion of 8 example files to the factory/macro form risks silent behavior drift (changed printed output, dropped edge-case coverage) since example executables are part of pre-commit validation but not otherwise asserted against | Med | Run `InductiveKeyPathExamples` and `KeyPathAlgebraExamples` before and after each file's conversion; diff printed output for structural equivalence (same paths, same relationships demonstrated), not byte-for-byte text |

---

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated.
- `-warnings-as-errors` on all targets — warnings are build failures.
- No `Combine` — `async`/`await` only.
- No force unwraps.
- No `@escaping` closures outside macro targets (see `coding-standards`).
- `DependentHop`/`DependentWritableHop` are macro-expansion internals — public only because
  `#inductive`/`#inductiveWritable` expand into the caller's module; they are not user-facing
  and must not be documented as a public API surface for hand-written conformance.
- Lowercase `leaf`/`branch` naming is mandatory for these factories — Swift prohibits a
  `static func` sharing a name with a nested type (`Leaf`/`Branch`) in the same namespace.
- The correctness of `hopID` identity rests on Swift's key-path interning guarantee (same
  property → same heap object → same `ObjectIdentifier`), a runtime behavior, not something
  the type system enforces — treat any observed violation as a toolchain regression, not a
  library bug to work around.
- `hopID` must never become a protocol requirement on `DependentHop`/`DependentWritableHop` —
  keep it a non-overridable extension computed property so every conformer shares the identical
  `PathHopID(value)` derivation with no per-conformer customization hook.

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Derive `hopID` from key-path interning instead of a generated token type, and keep it out of the protocol requirement list | The predecessor plan left `hopID` unresolved for `_H{n}` structs; token types (`XxxHop` enums) were the only precedent. A protocol requirement with a default extension implementation can still be overridden per-conformer — every real conformer needs the identical `PathHopID(value)` derivation, so that override hook is an unused foot-gun, not a feature | (a) generate a per-property `XxxHop` enum like `@Lens`/`@Prism`; (b) add `hopID` as a protocol _requirement_ with an extension default computed from `PathHopID(value)` (the originally committed form, `cc011def`); (c) declare only `value` as the requirement and expose `hopID` purely as a non-requirement extension property, never satisfiable/overridable by a conformer | (c) — zero generated code, works immediately for any `KeyPath`-backed hop, no `@Lens` dependency, and no conformer can supply a `hopID` that breaks the interning invariant |
| D2 | Lowercase `leaf(_:)`/`branch(_:tail:)` factory names | `@GADT` generates nested `Leaf`/`Branch` structs inside the same namespace (`InductiveKeyPath`); a `static func` with the same name is an "invalid redeclaration" | (a) rename the generated nested types; (b) name the factories lowercase, following Swift's method-naming convention (methods camelCase, types PascalCase) | (b) — avoids touching `@GADT` codegen, matches existing convention |
| D3 | Keep freestanding and attached macro spines on separate code paths (`isFreestanding: Bool`) | `InductiveKeyPathExprBuildPass` is shared between `#inductive`/`#inductiveWritable` (freestanding) and `@Lens` (attached); only the freestanding path can use metatype factories, since attached-macro call sites still need token types in scope for other reasons (spec §6) | (a) unify both paths on the factory form; (b) add an `isFreestanding` flag defaulting to `false`, opted into only by the freestanding macros | (b) — attached-macro token-type spine is unaffected, freestanding spine gets the simplification |
| D4 | Exclude `InductiveCasePath` from this plan's identity simplification | `CasePath<Root, Value>` is not a `KeyPath` subtype — Swift's key-path interning table has no equivalent for case paths | (a) invent a parallel interning mechanism for case paths; (b) leave `InductiveCasePath` on the existing token-type path, out of scope | (b) — no such mechanism exists yet; revisit only if one is designed |

Swift interns key path literals globally per property: evaluating `\Company.division` at two
independent call sites returns the same heap object, so `ObjectIdentifier` (and therefore
`PathHopID`, which wraps it) is a stable, per-property-unique token with no generated code.
Because `WritableKeyPath<Root, Value>` is a subclass of `KeyPath<Root, Value>`, the same
interned object backs both families for the same property, giving cross-family `hopID`
equality for free.

The originally committed form (`cc011def`) declared `hopID` as a protocol _requirement_ with
an extension default. That is strictly weaker than it needs to be: a requirement can be
satisfied by a conformer's own implementation, which would silently break the interning
invariant with no compiler signal, for a customization point nobody has a legitimate reason to
use — every `DependentHop`/`DependentWritableHop` conformer wants the identical derivation.
This plan removes `hopID` from the requirement list; the protocol declares only `value`, and
`hopID` lives solely as a non-requirement extension member, making the derivation fixed by
construction rather than by convention:

```swift
public protocol DependentHop<Root, Value> {
    associatedtype Root
    associatedtype Value
    static var value: KeyPath<Root, Value> { get }
}

extension DependentHop {
    public static var hopID: PathHopID { PathHopID(value) }
}
```

The identical shape applies to `DependentWritableHop` over `WritableKeyPath`. Call sites that
reference `H.hopID` for a generic `H: DependentHop` (e.g. the `leaf(_:)`/`branch(_:tail:)`
factories in D2) are unaffected — a non-requirement extension member on a protocol is still
resolvable through a generic constraint on that protocol; only the "can a conformer override
this" property changes.

```swift
extension InductiveKeyPath {
    public static func leaf<H: DependentHop>(
        _ hop: H.Type
    ) -> InductiveKeyPath.Leaf<H.Root, H.Value> {
        Leaf(step: H.value, hopID: H.hopID)
    }
}
```

```swift
// Freestanding (#inductive, #inductiveWritable): isFreestanding: true
InductiveKeyPath.branch(_H0.self, tail: InductiveKeyPath.leaf(_H1.self))

// Attached (@Lens): isFreestanding: false (default) — unchanged
InductiveKeyPath.Branch(step: _H0.value, hopID: PathHopID(_H0.Value.XxxHop.self), tail: ...)
```

```swift
// InductiveCasePath: no KeyPath to intern — token type generation remains required
struct DivisionCase: DependentHop { /* N/A — CasePath has no interning analogue */ }
```

---

The entire correctness argument for token-free `hopID` rests on one runtime guarantee outside
Swift's type system: key-path literal interning is per-property-stable across call sites and
module boundaries. This plan does not add a compile-time proof of that guarantee — it is
documented (spec §1) and spot-checked by a test (Phase 3), not statically enforced. Any future
Swift toolchain change to interning semantics would silently break `hopID` equality without a
type error; this is an accepted, documented risk (see Risks & Mitigations), not something this
plan's design can close by construction.

---

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Stable per-property hop identity without generated tokens | 1 | `hopID` extension-only default on `DependentHop`/`DependentWritableHop` (not a requirement, D1) | Phase 3 cross-family `PathHopID` equality test |
| Zero-token factory construction from macro metatypes | 1 | `leaf(_:)`/`branch(_:tail:)` overloads on `InductiveKeyPath`/`InductiveWritableKeyPath` | Phase 3 `assertMacro` snapshot suite |
| Freestanding macro spine avoids deep associated-type resolution crash | 2 | `isFreestanding` routing; `hopSelfRef(index:)` helper replaces `hopStep`/`hopIDRef` | Phase 3 `sixComponents_triggersRecursiveTail` / `sevenComponents_deepLeaf` |
| Attached `@Lens` macro spine unaffected | 2 | `InductiveKeyPathExprBuildInput.isFreestanding` defaults `false` | Existing `@Lens` snapshot suite (regression check, Phase 3) |
| Bug `1a36a0a` closed | 3 | Re-enable previously-`.disabled()` tests; confirm green; close via `git bug` | `Tests/InductiveMacroTests/MacroExpansionTests.swift` |
| Examples demonstrate idiomatic `#inductive`/`#inductiveWritable` usage, not manual token construction | 4 | Convert 8 example files to `leaf(_:)`/`branch(_:tail:)` + macro calls; keep a labeled before/after contrast in `BasicExamples.swift` only | `InductiveKeyPathExamples` / `KeyPathAlgebraExamples` executable runs (README § Example Executables) |
| Feature recorded in CHANGELOG | 5 | New CHANGELOG entry | Manual review against `git show` diffs |
| Plan landed on master | 6 | PR via `gh-pr-create`; `gh-pr-review` gate; maintainer merge; patch tag | `gh-pr-review` skill |

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-0 | [ ] not-started |
| phase-1 | [ ] not-started |
| phase-2 | [ ] not-started |
| phase-3 | [ ] not-started |
| phase-4 | [ ] not-started |
| phase-5 | [ ] not-started |
| phase-6 | [ ] not-started |

---

## Phase `phase-0` — [ ]

> **Depends on:** _none (root)_

Confirm the worktree is clean and establish a build/test baseline before treating the
already-committed work as Phase 1.

None — first plan phase on this branch for this feature.

> Judge: exempt — housekeeping phase has no testable unit.

1. Run `git status` — confirm no uncommitted or untracked files remain from prior work
   (worktree was clean at plan-create time).
2. Run `BuildProject` once to establish a green baseline before attributing any phase's
   checklist to already-committed commits.
3. Confirm `git bug bug status 1a36a0a` currently reports `open` (it does, at plan-create
   time) — Phase 3 is responsible for closing it, not this phase.

- [ ] Working tree clean (no commit needed — already clean)
- [ ] `BuildProject` baseline green (zero errors, zero warnings)
- [ ] No annotated release tag created in this phase (tags are assigned at land)

---

## Phase `phase-1` — [ ]

> **Depends on:** phase-0

Give `DependentHop`/`DependentWritableHop` a `hopID: PathHopID` derivation from key-path
interning, expose it as a non-requirement extension property (not a protocol requirement, per
D1), and add `leaf(_:)`/`branch(_:tail:)` factory overloads on `InductiveKeyPath`/
`InductiveWritableKeyPath` that consume it.

- **Consumes:** `DependentHop<Root, Value>`, `DependentWritableHop<Root, Value>` (from the
  predecessor plan, `Sources/TypeFamilies/DependentHop.swift`); `PathHopID`;
  `InductiveKeyPath.Leaf`/`Branch`, `InductiveWritableKeyPath.Leaf`/`Branch` (`@GADT`-generated).
- **Produces:** `DependentHop.hopID` / `DependentWritableHop.hopID` — non-requirement extension
  property (the protocol declares only `value`); `InductiveKeyPath.leaf(_:)` /
  `.branch(_:tail:)`; `InductiveWritableKeyPath.leaf(_:)` / `.branch(_:tail:)`.

Phase 0 checklist all `[x]`.

> Judge: exempt — predicates are tested by Phase 3's `MacroExpansionTests.swift` assertMacro
> suite and the new cross-family `PathHopID` equality test.

The `leaf(_:)`/`branch(_:tail:)` factories are already committed at `cc011def` and need only
re-verification. The `hopID` shape needs an actual edit: the committed form declared it as a
protocol requirement (D1's rejected option (b)); this phase changes it to option (c).

1. Edit `Sources/TypeFamilies/DependentHop.swift` — remove `static var hopID: PathHopID { get }`
   from the `DependentHop` protocol's requirement list, leaving only `value`. Keep the extension
   default unchanged:

   ```swift
   public protocol DependentHop<Root, Value> {
       associatedtype Root
       associatedtype Value
       static var value: KeyPath<Root, Value> { get }
   }

   public extension DependentHop {
       static var hopID: PathHopID { PathHopID(value) }
   }
   ```

   Apply the identical change to `DependentWritableHop` over `WritableKeyPath`.

2. Grep the tree for any conformer that declares its own `static var hopID` (expected: none,
   since these protocols are macro-internal) before removing the requirement, per the Risks
   table — confirm the change is non-breaking.

3. Confirm `Sources/InductiveKeyPath/InductiveKeyPath.swift` and
   `Sources/InductiveKeyPath/InductiveWritableKeyPath.swift` declare the `leaf(_:)` /
   `branch(_:tail:)` overloads exactly as committed (generic over `H: DependentHop` /
   `H: DependentWritableHop`, delegating to the `@GADT`-generated `Leaf`/`Branch`
   initializers) — `H.hopID` resolves through the non-requirement extension member unchanged.

4. Re-run the standard phase gate against `DependentHop.swift`, `InductiveKeyPath.swift`,
   `InductiveWritableKeyPath.swift`, plus `Tests/InductiveMacroTests/MacroExpansionTests.swift`.

- [ ] `hopID` removed from the `DependentHop`/`DependentWritableHop` requirement list; only
      `value` remains a requirement
- [ ] `hopID` extension default present, unchanged derivation (`PathHopID(value)`)
- [ ] No conformer outside the macro-internal `_H{n}` structs implements its own `hopID`
- [ ] `InductiveKeyPath.leaf(_:)` / `.branch(_:tail:)` present and match spec §3
- [ ] `InductiveWritableKeyPath.leaf(_:)` / `.branch(_:tail:)` present, parallel shape
- [ ] Verified by — Phase 3's `assertMacro` snapshot suite and cross-family `PathHopID` test
- [ ] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [ ] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-2` — [ ]

> **Depends on:** phase-1

Route the freestanding macro spine (`#inductive`, `#inductiveWritable`) through the metatype
factories while leaving the attached `@Lens` macro's token-type spine untouched.

- **Consumes:** `InductiveKeyPath.leaf(_:)`/`branch(_:tail:)`, `InductiveWritableKeyPath.leaf(_:)`/
  `branch(_:tail:)` (Phase 1); `InductiveKeyPathExprBuildPass`; `HopTypeDeclarationPass`.
- **Produces:** `InductiveKeyPathExprBuildInput.isFreestanding: Bool` (default `false`);
  `hopSelfRef(index:)` helper in `ExprSyntax+InductiveKeyPath.swift`; freestanding IIFE spine
  emitting `_H{i}.self` metatype references instead of `step:`/`hopID:` labels.

Phase 1 checklist all `[x]`.

> Judge: exempt — predicates are tested by Phase 3's `assertMacro` snapshot suite (both the
> re-enabled 6-/7-hop tests and the existing `@Lens` regression snapshots).

This work is already committed at `a9caa4c9`. This phase re-verifies it against the current
gate rather than re-implementing it.

1. Confirm `InductiveKeyPathExprBuildInput` carries `isFreestanding: Bool` defaulting to
   `false`, and that `InductiveMacro`/`InductiveWritableMacro` (in `Sources/OpticsMacros/`)
   pass `isFreestanding: true` while `LensAttachedMacro` does not.
2. Confirm `ExprSyntax(inductiveIIFESpine:)` in
   `Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift` uses `hopSelfRef(index:)`
   to emit `_H{i}.self` and that the former `hopStep`/`hopIDRef` helpers are removed.
3. Confirm the rename in `Sources/GADTMacroPasses/HopTypeDeclarationPass.swift` referenced by
   the spec's §6 implementation notes is present and consistent with the freestanding/attached
   split.
4. Confirm `Sources/InductiveKeyPathExamples/BasicExamples.swift` was updated to the new
   factory-call form where it demonstrates `#inductive`/`#inductiveWritable` usage.
5. Re-run the standard phase gate against all files touched by `a9caa4c9`.

- [ ] `isFreestanding` flag present on `InductiveKeyPathExprBuildInput`, default `false`
- [ ] `InductiveMacro`/`InductiveWritableMacro` pass `isFreestanding: true`; `LensAttachedMacro` does not
- [ ] `hopSelfRef(index:)` present; `hopStep`/`hopIDRef` helpers removed
- [ ] `HopTypeDeclarationPass` rename consistent with spec §6
- [ ] `BasicExamples.swift` demonstrates the factory-call form, not the inline `step:`/`hopID:` form
- [ ] Verified by — Phase 3's `assertMacro` snapshot suite (freestanding + attached regression)
- [ ] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [ ] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-3` — [ ]

> **Depends on:** phase-2

Confirm the 6-/7-hop `assertMacro` crash (bug `1a36a0a`) stays fixed, add the missing
cross-family `PathHopID` equality test the spec claims but does not verify, and close the bug.

- **Consumes:** `DependentHop`/`DependentWritableHop` (Phase 1); freestanding macro spine
  (Phase 2); `Tests/InductiveMacroTests/MacroExpansionTests.swift`.
- **Produces:** re-enabled `sixComponents_triggersRecursiveTail()` / `sevenComponents_deepLeaf()`;
  a new test asserting `PathHopID(readonly hop) == PathHopID(writable hop)` for the same
  property; bug `1a36a0a` closed in git-bug.

Phase 2 checklist all `[x]`.

- `sixComponents_triggersRecursiveTail()` / `sevenComponents_deepLeaf()` in
  `Tests/InductiveMacroTests/MacroExpansionTests.swift` — assert the 6-/7-hop `#inductive`
  expansion snapshot-matches and does not crash `assertMacro`.
- `crossFamilyHopIDEquality()` — a new test asserting `PathHopID` built from a
  `DependentWritableHop`'s `.value` equals `PathHopID` built from a `DependentHop`
  conformer's `.value` for the same property.

> These must fail (RED) before the implementation steps begin and pass (GREEN) after. The
> 6-/7-hop tests are RED in the sense of being `.disabled()` pre-fix; the cross-family test is
> RED in the sense of not existing yet.

1. Confirm `9f5caea1` re-enabled `sixComponents_triggersRecursiveTail()` and
   `sevenComponents_deepLeaf()` (removed their `.disabled()` modifiers) and that both pass
   against the Phase 1/2 code.
2. Add a new test in `Tests/InductiveMacroTests/` (or `Tests/InductiveKeyPathTests/` if a more
   direct unit-test target fits better than a macro-expansion snapshot) asserting:

   ```swift
   struct Foo { var bar: Bar }
   struct Bar {}
   struct ReadonlyHop: DependentHop {
       nonisolated(unsafe) static let value: KeyPath<Foo, Bar> = \Foo.bar
   }
   struct WritableHop: DependentWritableHop {
       nonisolated(unsafe) static let value: WritableKeyPath<Foo, Bar> = \Foo.bar
   }

   @Test func crossFamilyHopIDEquality() {
       // Given the same stored property accessed via both KeyPath and WritableKeyPath
       // forms, PathHopID must be equal (the interning argument).
       #expect(ReadonlyHop.hopID == WritableHop.hopID)
   }
   ```

3. Run the full `InductiveMacroTests` and any affected suite; confirm green.
4. Close bug `1a36a0a`: `git bug bug status close 1a36a0a` (or the project's standard closing
   command) once the tests above are confirmed green — do not close before verifying.

- [ ] `sixComponents_triggersRecursiveTail()` / `sevenComponents_deepLeaf()` re-enabled and green
- [ ] New cross-family `PathHopID` equality test added and green
- [ ] Bug `1a36a0a` status is `closed` in git-bug (confirmed via `git bug bug status 1a36a0a`)
- [ ] Verified by — `Tests/InductiveMacroTests/MacroExpansionTests.swift` full run
- [ ] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [ ] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-4` — [ ]

> **Depends on:** phase-3

Convert the example files that still construct `InductiveKeyPath`/`InductiveWritableKeyPath`
paths manually with `step:`/`hopID:` and token types over to `leaf(_:)`/`branch(_:tail:)` and
`#inductive`/`#inductiveWritable` macro calls — the recurring point of this and the preceding
several plans is that the examples demonstrate the idiomatic macro API, not construction
boilerplate the macro exists to eliminate.

- **Consumes:** `InductiveKeyPath.leaf(_:)`/`branch(_:tail:)`, `InductiveWritableKeyPath.leaf(_:)`/
  `branch(_:tail:)` (Phase 1); `#inductive`/`#inductiveWritable` freestanding macro spine
  (Phase 2).
- **Produces:** updated `Sources/InductiveKeyPathExamples/{BasicExamples,ExtensionalMatchExamples,
  DeepChainExamples,ObserverPatternExamples,PartialOrderExamples,TypeConstrainedFunctionExamples}.swift`
  and `Sources/KeyPathAlgebraExamples/{KeyPathAlgebraExamples,OpticAlgebraExamples}.swift`.

Phase 3 checklist all `[x]`.

> Judge: predicates are mechanically verified by this phase's own checklist below — the
> `InductiveKeyPathExamples` / `KeyPathAlgebraExamples` executables (README § Example
> Executables) must exit 0 per steps 4 and the two "executable exits 0" checklist items; no
> exemption is claimed since this phase carries its own testable predicates.

1. In each of the 7 files other than `BasicExamples.swift` (`ExtensionalMatchExamples.swift`,
   `DeepChainExamples.swift`, `ObserverPatternExamples.swift`, `PartialOrderExamples.swift`,
   `TypeConstrainedFunctionExamples.swift`, `KeyPathAlgebraExamples.swift`,
   `OpticAlgebraExamples.swift`), replace manual `Leaf(step:hopID:)`/`Branch(step:hopID:tail:)`
   construction with the equivalent `#inductive`/`#inductiveWritable` macro call (preferred,
   when the example is demonstrating call-site usage) or the `leaf(_:)`/`branch(_:tail:)`
   factory form (when the example needs the intermediate `_H{n}`-style metatype explicitly).
   Delete the manual-construction code once the macro/factory form covers the same
   demonstration — do not leave both forms side by side in these 7 files.
2. In `BasicExamples.swift`, keep exactly one labeled manual-construction block as an
   explicit "the old way" contrast against the macro form immediately below it (per plan
   confirmation) — trim any additional manual-construction repetition beyond that one
   contrast pair.
3. Confirm no file in `Sources/InductiveCasePathExamples/`, `Sources/GADTExamples/`, or
   `Sources/InductiveKeyPathExamples/BorrowedWitnessExamples.swift` was touched — out of scope
   (Non-Goals).
4. Run `InductiveKeyPathExamples` and `KeyPathAlgebraExamples` before starting and after each
   file's conversion; confirm each still exits 0 and demonstrates the same paths/relationships
   (structural equivalence — exact printed text may change since it now shows the macro form).

- [ ] All 7 non-`BasicExamples.swift` files converted to `leaf(_:)`/`branch(_:tail:)` or
      `#inductive`/`#inductiveWritable`; no manual `step:`/`hopID:` construction remains in them
- [ ] `BasicExamples.swift` retains exactly one labeled before/after contrast pair; no other
      manual-construction repetition
- [ ] `InductiveCasePathExamples/*`, `GADTExamples/*`, `BorrowedWitnessExamples.swift` untouched
- [ ] `InductiveKeyPathExamples` executable exits 0
- [ ] `KeyPathAlgebraExamples` executable exits 0
- [ ] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [ ] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-5` — [ ]

> **Depends on:** phase-4

Finalize the public API surface, confirm documentation consistency, and record the CHANGELOG
entry this feature is currently missing.

Phase 4 checklist all `[x]`.

> Judge: exempt — documentation and export phase.

1. Audit `Sources/TypeFamilies/DependentHop.swift`, `Sources/InductiveKeyPath/InductiveKeyPath.swift`,
   and `Sources/InductiveKeyPath/InductiveWritableKeyPath.swift` — confirm every new public
   symbol (`hopID`, `leaf(_:)`, `branch(_:tail:)`) has a DocC comment (they do, per the committed
   diffs) and that `DependentHop`/`DependentWritableHop` are documented as macro-internal, not
   user-facing.
2. Confirm `Vision.md` needs no update — this plan adds no new optic family or operator, only
   internal factory sugar for the existing `#inductive`/`#inductiveWritable` macros.
3. Confirm no new skills are needed — no skill in `.claude/skills/` claims ownership of
   `DependentHop` construction patterns that this plan would need to update.
4. Run `/context-review`; resolve all Must-fix items before proceeding (expected: none, since
   no skill `description:` or CLAUDE.md changed).
5. Add CHANGELOG entries for all phases (one entry per phase, including Phase 0), quoting the
   actual committed behavior per phase — Phase 0's build/test baseline confirmation; Phase 1's
   `hopID` non-requirement extension property and `leaf(_:)`/`branch(_:tail:)` factories;
   Phase 2's freestanding macro spine simplification; Phase 3's regression tests, cross-family
   equality test, and closure of bug `1a36a0a`; Phase 4's example-file conversions. Update the
   CHANGELOG "Evolution series — overall progress" table with a row for this plan.
6. Confirm no README `Reference Documents` change is needed — `docs/specs/` is a design-doc
   archive outside that curated 5-document list.

- [ ] All new public symbols (`hopID`, `leaf(_:)`, `branch(_:tail:)`) have DocC comments
- [ ] `DependentHop`/`DependentWritableHop` documented as macro-internal, not user-facing API
- [ ] `Vision.md` confirmed to need no change (no new optic family/operator introduced)
- [ ] No new skills created; none required
- [ ] `/context-review` run; all Must-fix items resolved
- [ ] No stale skill references to remove (none introduced)
- [ ] CHANGELOG entries added for all phases (one per phase, including Phase 0); overall-progress table row added for this plan
- [ ] No README Reference Documents change needed (confirmed, not silently skipped)
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-6` — [ ]

> **Depends on:** phase-5

Create the plan-final commit on the feature branch and open the merge-ready PR. The
**annotated release tag is not created here** — it is computed at land from the header
`Release:` kind (`patch`) and origin's max tag.

Phase 5 checklist all `[x]`.

> Judge: exempt — commit-and-tag phase has no testable unit.

1. `git status` — confirm working tree is clean (or only intentional final files: this plan
   file, the CHANGELOG entry, the new Phase 3 test, and the Phase 4 example-file conversions).
2. Stage any files not yet committed.
3. Commit with message naming the plan label:

   ```text
   Plan 2026-08-11-keyed-hop-identity-metatype-factories · Phase 6 — Commit & Tag

   Formalizes and lands the key-path-interned hopID default (non-requirement extension
   property) and leaf/branch metatype factory overloads for DependentHop/DependentWritableHop,
   closing bug 1a36a0a and wiring the example targets to the idiomatic macro/factory form.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on the feature branch. Open the PR via `gh-pr-create`, pass
   the `gh-pr-review` gate (CI + code-review), and let the maintainer merge; the land path /
   `plan-tag-on-merge` stamps the version on the master merge commit and fills
   `> **Landed:** X.Y.Z` in this plan's header.

- [ ] Working tree clean after final commit
- [ ] Commit message names plan label and release kind
- [ ] No release annotated tag created on this branch
- [ ] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`
- [ ] PR opened via `gh-pr-create`; `gh-pr-review` gate passed
