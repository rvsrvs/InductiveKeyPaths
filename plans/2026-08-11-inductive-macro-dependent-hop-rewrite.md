# `#inductive` Macro — Type-Checker-Driven Hop Resolution

> **Release:** patch
> **Landed:** 0.4.22
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

`#inductive(\Blog.owner.profile.bio)` currently fails because the expression builder
generates unqualified hop names (`OwnerHop.self`, `ProfileHop.self`) that are not in scope
at the call site, and relative key-path steps (`\.profile`) that lack type context. This plan
rewrites the `#inductive` and `#inductiveWritable` macro expansions to use a
`DependentHop`-protocol-based IIFE closure pattern: the macro emits local helper structs
(`_H0`, `_H1`, …) that let the Swift type checker thread intermediate types through associated
types (`_H0.Value`, `_H1.Value`) without the macro knowing those types at expansion time. Hop
IDs reference module-scope tokens (`Blog.OwnerHop.self`, `_H0.Value.ProfileHop.self`) for
stable cross-path identity. No new public optic types are introduced; only macro expansion
quality and usability improve.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| `#inductive` (KeyPath) | Broken — unqualified hop names, relative steps fail | Fixed — IIFE closure, `_` wildcard chaining, qualified hop IDs |
| `#inductiveWritable` | Same breakage as `#inductive` | Fixed — same IIFE pattern with `DependentWritableHop` |
| `#inductive` (CasePath) | Not supported via freestanding macro | Deferred — requires `appending()` API |
| `#inductiveTraversal` | No `hopID` in `Signature`; macro out of scope | Deferred — requires `InductiveTraversal.Signature` change |
| Macro expansion tests | Expected strings match broken expansion | Re-recorded to match IIFE form |

### Unchanged behaviors

- `PathHopID = ObjectIdentifier` — identity semantics unchanged
- All module-scope hop token enums (`Blog.OwnerHop`, `Author.ProfileHop`, etc.) unchanged
- `hopIDExpr(hopTypeName:)` public helper retained — still used by `@Lens`/`@Prism` attached macros
- Cross-family `isSuperpath`/`isSubpath` between `InductiveKeyPath` and `InductiveCasePath` unchanged
- `SelfHop` identity paths (`#inductive(\Blog.self)`) unchanged
- All `InductiveCasePath`, `InductiveTraversal`, and `NonCopyable*` types unchanged

---

## Non-Goals

- CasePath `appending()` API and multi-hop `#inductive` for case paths — deferred
- `InductiveTraversal.Signature` `hopID` addition — deferred (breaks all existing construction sites)
- `@Lens`/`@Prism` generating hop token enums automatically — tracked separately
- Runtime reflection as alternative identity mechanism — violates zero-heap guarantee

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `ClosureExprSyntax` with `StructDeclSyntax` items rejected by macro plugin sandbox | Low | Verified in `DependentTypeExperiment.swift` local-type IIFE; zero diagnostics |
| `hopTypeNames()` is called by `@Lens`/`@Prism` attached macro peer-generation path | Med | Phase 2 Step 3 explicitly audits all callers before rename/removal |
| MacroTesting snapshot re-record produces unexpected expansion shape | Low | `record: true` mode captures expansion; review diff before accepting |
| `nonisolated(unsafe)` in generated expansion triggers SwiftLint `no_nonisolated_unsafe` rule | Med | Rule requires plan justification; document in Phase 1 that the pattern is plan-approved for macro-internal IIFE structs that are never stored beyond the expression |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated
- `-warnings-as-errors` on all targets — warnings are build failures
- No `Combine` — `async`/`await` only
- No force unwraps
- No `@escaping` closures outside macro targets (see `coding-standards`)
- `DependentHop` and `DependentWritableHop` are `public` — expansion site is a different module
- `nonisolated(unsafe) static let value` in IIFE struct bodies is plan-approved; do not suppress with `// swiftlint:disable` — instead add a top-of-file plan-justification comment in `DependentHop.swift`
- No `Package.swift` dependency changes in this plan

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | IIFE closure wraps all hop structs | Local struct names must not collide across `#inductive` call sites | (a) Module-scope named structs — redeclaration if two calls share a prefix; (b) IIFE closure — each expansion has its own scope | IIFE closure: zero-collision, no module-scope pollution |
| D2 | `_` wildcard for `KeyPath<Root, _>` annotation | Swift cannot infer `Root` and `Value` from a bare keypath literal via two-step inference | (a) Explicit full type `KeyPath<Blog, Author>` — requires macro to know `Author`; (b) `_` wildcard for `Value` — compiler infers `Value` given explicit `Root` | `_` wildcard: macro needs only `Root` from syntax |
| D3 | `_H{i-1}.Value.XxxHop.self` for intermediate hop IDs | Module-scope hop tokens must be used for shared path identity; macro cannot name `Author.ProfileHop` without type info | (a) `ObjectIdentifier(_H{i}.value)` — KeyPath instance is expansion-local, not shared; (b) `_H{i-1}.Value.ProfileHop.self` — type checker resolves to `Author.ProfileHop.self`, same `ObjectIdentifier` everywhere | Associated-type chain: stable, shared, macro-derivable |
| D4 | `hopTypeNames()` renamed, not removed | Callers inside `@Lens`/`@Prism` peer-generation path may still need it | (a) Delete — breaks attached macro path; (b) Keep name — naming no longer matches usage; (c) Rename to `attachedMacroHopTypeNames()` — intent clear, freestanding path uses new IIFE builder | Rename to `attachedMacroHopTypeNames()` after caller audit |

### D1 — IIFE closure for hop struct locality

Each `#inductive` expansion emits an immediately-invoked closure containing local struct
type declarations. Local types in Swift function/closure bodies are permitted since SE-0348
(Swift 5.9). The closure returns the constructed GADT value. Two `#inductive` calls in the
same file both emit `_H0`, `_H1`, etc. without collision because each lives in its own
closure scope.

```swift
// Expansion of #inductive(\Blog.owner.profile.bio):
{
    struct _H0: DependentHop, @unchecked Sendable {
        nonisolated(unsafe) static let value: KeyPath<Blog, _> = \Blog.owner
    }
    struct _H1: DependentHop, @unchecked Sendable {
        nonisolated(unsafe) static let value: KeyPath<_H0.Value, _> = \_H0.Value.profile
    }
    struct _H2: DependentHop, @unchecked Sendable {
        nonisolated(unsafe) static let value: KeyPath<_H1.Value, _> = \_H1.Value.bio
    }
    return InductiveKeyPath.Branch(
        step: _H0.value,
        hopID: PathHopID(Blog.OwnerHop.self),
        tail: InductiveKeyPath.Branch(
            step: _H1.value,
            hopID: PathHopID(_H0.Value.ProfileHop.self),
            tail: InductiveKeyPath.Leaf(
                step: _H2.value,
                hopID: PathHopID(_H1.Value.BioHop.self)
            )
        )
    )
}()
```

### D2 — `_` wildcard anchors `Root`, lets compiler infer `Value`

Without the explicit `KeyPath<Blog, _>` annotation, Swift cannot perform two-step inference
(first infer the property type from the keypath literal, then match `Root` and `Value` against
the protocol requirement). With `_` as a wildcard for `Value`, `Root` is anchored explicitly
and `Value` is inferred by the type checker from the keypath literal. This was verified
experimentally: `static let value = \Blog.owner` (bare) fails with "does not conform to
`DependentHop`"; `static let value: KeyPath<Blog, _> = \Blog.owner` succeeds.

### D3 — Associated-type chain for hop ID without naming intermediate types

`_H0.Value.ProfileHop.self` — the type checker resolves `_H0.Value` to `Author` (the inferred
`Value` of `_H0`), then finds the nested type `Author.ProfileHop`. The resulting `ObjectIdentifier`
is identical to `ObjectIdentifier(Author.ProfileHop.self)` — same type, same pointer. Any two
paths constructed via `#inductive` that share the `owner.profile` prefix will compare equal on
`ProfileHop`'s hop ID, preserving `HopSequence.isPrefixOf` correctness across expansions.

### D4 — `hopTypeNames()` renamed to `attachedMacroHopTypeNames()`

The function currently exists to tell attached macro expansions (`@Lens`, `@Prism`) which hop
token names to generate as peer declarations alongside the optic members. That use case is
valid and unchanged — the attached macro needs the names to emit `enum XxxHop {}` inside the
extension. The freestanding `#inductive` path now uses the IIFE builder instead, so the
function name `hopTypeNames` would misleadingly imply it's still central to freestanding
expansion. Renaming makes the split clear.

---

## Architectural Notes

`DependentHop` is a macro-expansion implementation detail, not a user-facing protocol. Its
`public` visibility is required only because the expansion site is a different module from
`TypeFamilies`. The structs `_H0`…`_H{N-1}` are closure-local and never escape the
expression; they carry no runtime overhead beyond the static `let` initializers.

The hop ID derivation rules are:

| Hop position | Step expression | Hop ID expression |
|---|---|---|
| i = 0 | `\{Root}.{prop}` (absolute) | `PathHopID({Root}.{Cap(prop)}Hop.self)` |
| i > 0 | `\_H{i-1}.Value.{prop}` (relative via assoc. type) | `PathHopID(_H{i-1}.Value.{Cap(prop)}Hop.self)` |

The `@unchecked Sendable` conformance on IIFE structs is safe because: (a) the structs are
closure-local and never stored; (b) `nonisolated(unsafe) static let` is the only way to store
a `KeyPath` (a class) in a static property under Swift 6 strict concurrency without a global
actor; (c) `KeyPath` instances are immutable after construction. These three facts were
verified in `DependentTypeExperiment.swift`.

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| `#inductive` expansion uses qualified hop IDs | 2 | Rewrite IIFE builder; update `InductiveMacro.swift` | `KeyPathExpansionTests.swift` snapshot matches IIFE form |
| Intermediate types resolved without naming them | 1, 2 | Add `DependentHop`; emit `_H{i-1}.Value.XxxHop.self` | `runSharedIdentityExperiment()` in `DependentTypeExperiment.swift` |
| `#inductiveWritable` works the same way | 3 | Apply IIFE to writable path | Writable snapshot tests; cross-family `isSuperpath` test |
| Cross-path hop ID equality preserved | 2, 3 | Use module-scope tokens for IDs | `HopSequenceLawTests.swift` still passes |
| No regression in existing optic algebra | all | Nothing touches `InductiveCasePath`, `InductiveTraversal`, `NonCopyable*` | `BuildProject` green; all existing tests pass |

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



---

## Phase `phase-4` — [x]

> **Depends on:** phase-3



---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

Finalise the public API surface, add `#inductive`-based examples to `BasicExamples.swift`,
update documentation, and record the CHANGELOG entry.

Phase 4 checklist all `[x]`.

> Judge: exempt — documentation and export phase.

1. Audit `Sources/TypeFamilies/DependentHop.swift` — `DependentHop` and `DependentWritableHop`
   are already `public`; confirm DocC comments are complete and accurate.

2. Add a `/// - Note: macro-internal protocol` DocC note to both protocols making clear they
   are not user-facing.

3. Add `#inductive`-based path constructions to
   `Sources/InductiveKeyPathExamples/BasicExamples.swift`, showing the IIFE expansion
   alongside the equivalent manual construction.

   Note: avoid calling `.components.isPrefixOf(…)` directly on a value of type
   `any InductiveKeyPathElement<…>` — accessing an associated-type member on an existential is
   a Swift 6 compile error. Cross-path structural equality is covered by `HopSequenceLawTests`.

4. Check `Vision.md` — confirm no stale references to the old unqualified hop name generation.
   Update if needed.

5. Annotate `docs/specs/2026-08-10-inductive-macro-dependent-hop-design.md` as implemented:
   add a `> **Status:** Implemented — plan 2026-08-11-inductive-macro-dependent-hop-rewrite`
   header line or append an implementation note at the end of the spec document.

6. Run `/context-review`; resolve all Must-fix items.

7. Remove any stale skill references from CLAUDE.md.

8. Add CHANGELOG entries for Phases 0–4. If `CHANGELOG.md` contains an Evolution series
   progress table tracking macro feature completeness, update the `#inductive` row to reflect
   IIFE-based `#inductive` / `#inductiveWritable` as implemented.

9. Run `XcodeRefreshCodeIssuesInFile` on `BasicExamples.swift` — confirm zero diagnostics.

10. Run `BuildProject` — zero errors, zero warnings.

11. Run `swiftformat .`; stage reformatted files.

12. Run `swiftlint` — zero violations.

13. Run `code-review` skill (low effort).

14. Stage and commit with message `Plan 2026-08-11-inductive-macro-dependent-hop-rewrite · Phase 5 — Exports, Docs, CHANGELOG`.

- [x] `DependentHop` and `DependentWritableHop` have complete DocC comments including `- Note: macro-internal`
- [x] `BasicExamples.swift` updated with `#inductive`-based examples (no existential `.components` access)
- [x] `Vision.md` free of stale references to unqualified hop name generation
- [x] `docs/specs/2026-08-10-inductive-macro-dependent-hop-design.md` annotated as implemented
- [x] New skills created (invoked `skill-creator`) if any; CLAUDE.md updated if needed
- [x] `/context-review` run; all Must-fix items resolved
- [x] Stale skill references removed from CLAUDE.md
- [x] CHANGELOG entries added for all phases (0–4)
- [x] Evolution table updated if applicable
- [x] `XcodeRefreshCodeIssuesInFile` clean on `BasicExamples.swift`
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

Create the plan-final commit on the feature branch.

Phase 5 checklist all `[x]`.

> Judge: exempt — commit-and-tag phase has no testable unit.

1. `git status` — confirm working tree is clean (or only intentional final files).
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan 2026-08-11-inductive-macro-dependent-hop-rewrite · Phase 6 — Commit & Tag

   Rewrites #inductive and #inductiveWritable macro expansions to use a
   DependentHop-protocol IIFE closure pattern. Macro-emitted local structs
   (_H0, _H1, …) let the Swift type checker resolve intermediate types via
   associated-type chaining (_H0.Value.ProfileHop.self → Author.ProfileHop.self)
   without the macro knowing those types at expansion time. Hop IDs are now
   qualified module-scope tokens, making cross-path HopSequence comparison correct.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on this branch.

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`
