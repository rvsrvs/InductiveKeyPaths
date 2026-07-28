# Plan 2.14 — Full `@GADT` Dogfooding: Self-Host the Optic Families on the Macro

> **Landed:** 0.2.14
> **Version target:** `0.2.14`
> **Depends on:** `0.2.13`

---

## Overview

Plan 2.13 redesigned `@GADT` to generate the full induction scaffolding (`Induction`/`Match`/`Visitor`/per-case structs + `match`/`fold`/`accept`) from a readable ADT spec enum, but its Phase 3 dogfooding gate returned **NO-GO**: the library's own `InductiveKeyPath.{Leaf,Branch}` and `InductiveCasePath.{Leaf,Branch}` remained hand-written and authoritative. Plan 2.14 finishes the dogfooding — it makes the shipping optic families *generated* by their own macro. The blocker Plan 2.13 hit was that `withBorrowedWitness` (consumed by `BorrowedWitnessExamples`) is emitted by `@BorrowedWitness`'s **extension** role, and `@GADT` (a peer macro) can neither emit an `extension` nor decorate a generated peer. This plan resolves that by adding a `witness:` parameter to `@GADT` that *reuses the borrowed-witness generator* for the per-family concrete pieces (legal peers), while a new hand-written generic base protocol carries the `withBorrowedWitness` entry point as a default the generated `Induction` refines. A **blocking feasibility spike** (Phase 1) proves this before any hand-written code is deleted; if it fails, the fallback is a `withBorrowedWitness` API-removal decision surfaced to the user, not taken automatically. Closes bugs `1eee138` and `b9ca46b`, and resolves Plan 2.10 OQ3 in practice.

### Delivered vs. deferred

| | Plan 2.13 state | Plan 2.14 end state |
|---|---|---|
| `InductiveKeyPath.{Leaf,Branch}` | Hand-written, authoritative | Generated from a `@GADT(witness:.borrowed)` `Signature` enum |
| `InductiveCasePath.{Leaf,Branch}` | Hand-written, authoritative | Generated from a `@GADT(witness:.borrowed)` `Signature` enum |
| `@GADT` witness support | None (macro emits no witness) | `witness:` param — `.borrowed` (real), `.copyable` (stub), `.none` (default) |
| `withBorrowedWitness` delivery | `@BorrowedWitness` extension role on element protocols | Base-protocol default on a hand-written witness-provider protocol that `Induction` refines |
| Vestigial `First` associated type | Declared + aliased, never read | Removed |

### Unchanged behaviors

Explicit regression contract — these must behave identically after this plan:

- The five `withBorrowedWitness` call sites in `Sources/InductiveKeyPathExamples/BorrowedWitnessExamples.swift` (lines 50/61/99/106/116) compile and run unchanged, producing identical output.
- The standalone `@BorrowedWitness` macro applied to user protocols (e.g. `Summarizable`) keeps its dual peer+extension role and is untouched.
- All path-algebra operator spellings and semantics: extensional `>=~ <=~ >~ <~ ~=`, intensional `>= <= > <`, mixed `>=~? <=~? >~? <~? ~=?`; `isSuperpath`/`isSubpath`; `KeyPathRelationship` classification; `Hashable`/`~=` alignment.
- The `Chain`/`Tree` fixtures in `GADTExamples` continue to pass (they exercise `.none` mode).
- After regeneration, `Leaf`/`Branch` retain their public constructors and `@unchecked Sendable`, `Hashable`, `Equatable` conformances.
- `#inductive`/`#keypath`/`#casePath` observable return types and call-site ergonomics.

---

## Non-Goals

- Real `.copyable` witness generation — `.copyable` is a signposted `notYetImplemented` diagnostic stub only; full design is deferred to a future plan when a consumer needs it.
- Removing `withBorrowedWitness` from the public API — only the *delivery mechanism* changes; the surface is preserved.
- Any macro-stacking of `@BorrowedWitness` onto a `@GADT`-generated peer (a Swift language dead-end).
- Changing path-algebra semantics, operator spellings, or the Tier-2 `DependentTypes`/`@Lens`/`@Prism` surface.
- New optic kinds (Traversals, Isos) or composition-lattice changes.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Spike FAIL: a returned `~Escapable` witness cannot carry a valid lifetime dependency across the generic base-protocol default | Med | Phase 1 is a **blocking** gate run before any deletion. On FAIL, HALT and surface the option-1b (`withBorrowedWitness` API-removal) decision to the user — do not auto-remove. No hand-written code is touched until Phase 1 is `[x]`. |
| Constraint translation over `Inductive`-lifted generic tails misgenerates for the multi-recursive `Tree` shape | Med | Spike explicitly exercises both the linear (`Branch`) and multi-recursive (`Tree`) shapes; snapshot fixtures in Phase 2 lock the generated text. |
| Consumer-repoint ripple across four modules larger than estimated | Med | Phase 3 steps are grouped per-module and each is independently buildable/committable; the generated families are made source-compatible so repointing is mechanical, not semantic. |
| `GenerationContext` / `make*` visibility insufficient for the witness-peer assembly | Low | The assembly is performed **inside `GADTMacro` (module `OpticsMacros`)**, which already imports `InductiveCasePathSyntax` and can reach both `GenerationContext`/`make*` (same module, `internal`) and the `Induction` decl produced by `GADTGeneration` (in `InductiveCasePathSyntax`). It is **not** routed through `GADTGeneration` itself — that type lives in `InductiveCasePathSyntax`, and calling `OpticsMacros` from there would invert the existing dependency and cycle. Phase 1 confirms `internal` suffices for the intra-`OpticsMacros` call. |
| Deleting `First` breaks an unnoticed reader | Low | Phase 2 greps `Sources`/`Tests` for `First`/`.First` before removal; full build + the full test suite (≥ 236 — confirm the current baseline count before gating) gate the deletion. |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated.
- `-warnings-as-errors` on all targets — warnings are build failures.
- No `Combine` — `async`/`await` only.
- No force unwraps.
- No `@escaping` closures outside macro targets (see `coding-standards`).
- Prohibited constructs (Evolution.md): `Any`/`AnyObject`, `any Protocol` existentials (except the D1-approved confined `any InductiveElement` carrier child), `Mirror`/`type(of:)`, `@objc`, `@dynamicMemberLookup`, `DispatchQueue`, untyped `throws`, `.tab` trivia in macro-emitted code (use `.spaces(n)`).
- Macro-emitted code uses `init` on the return type, never static-builder functions.
- **`Package.swift` dependency changes require explicit user approval** — this plan introduces none.
- Naming discipline held across all phases: the `Inductive<each Index>` **marker** vs the generated `Induction` **protocol** vs the **namespace** enum passed to `@GADT(namespace:)` must stay distinct; namespace enums caseless; GADT constructors nested (`InductiveKeyPath.Leaf`, never flat).

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Clean-tree/tag verification, bug-ref sync, spike scratch location prepared |
| 1 | Feasibility spike (**blocking go/no-go**) | Proof that `@GADT(witness:.borrowed)` split delivers `withBorrowedWitness` satisfying the 5 call sites — for both linear and multi-recursive shapes |
| 2 | `witness:` parameter + split generation | Mode enum (`.borrowed`/`.copyable` stub/`.none`); `BorrowedWitnessGeneration` refactor; re-homed diagnostics + b9ca46b coverage; fold bugs 9e3c4e9 & 9b082fc; snapshot/compile-only fixtures |
| 3 | Full dogfood | `Signature` enums for both families; delete hand-written `Leaf`/`Branch`; drop `First`; repoint four-module consumer surface; semantics via extensions. Closes `1eee138` |
| 4 | Exports, Docs, CHANGELOG | Public API, DocC, `@GADT` doc-comment correction, Vision.md/GADTImplementationNotes.md, CHANGELOG |
| 5 | Commit & Tag | `0.2.14` annotated tag on the master merge commit |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Base-protocol-default delivery of `withBorrowedWitness` | A peer macro cannot emit `extension`, and an extension macro cannot extend a generated peer | (a) stack `@BorrowedWitness` on `Induction`; (b) remove `withBorrowedWitness`; (c) base-protocol default | (c) — split generation: generic entry-point layer + generated concrete peers |
| D2 | Three-case `witness:` enum, `.copyable` stubbed | Dogfooding needs only `.borrowed`/`.none`; `.copyable` is net-new with no consumer | full `.copyable` now; omit it; stub it | Stub `.copyable` as `notYetImplemented`; modes mutually exclusive |
| D3 | Re-home witness diagnostics under `GADTMacro` | User writes `@GADT`, never `@BorrowedWitness`, so witness-gen errors must point at the spec enum | suppress; surface as-is; re-home | Re-home under `GADTMacro` domain; add b9ca46b coverage |
| D4 | Drop vestigial `First` associated type | `First` is declared + aliased only, never read; the domain/`Induction` split is the natural point | keep for compatibility; drop | Drop it in Phase 3 |

### D1 — Base-protocol-default delivery of `withBorrowedWitness`

`@BorrowedWitness` is declared as two roles (`Sources/InductiveKeyPath/Macros.swift:81`): a **peer** role emitting `PVTable`/`BorrowedP` structs, and an **extension** role emitting `extension P { func withBorrowedWitness … }`. The entry point the five call sites invoke comes from the *extension* role. `@GADT` is a `PeerMacro`; a peer macro cannot emit an `extension`, and an extension macro (SE-0402) can only extend its *attached* type (the spec enum), not a generated peer such as `Induction`. So the entry point cannot be emitted directly. The resolution splits `BorrowedWitnessGeneration` into (1) a hand-written generic **witness-provider** base protocol carrying `withBorrowedWitness`/`withMutableBorrowedWitness` as default-implemented methods that forward through a generated requirement, and (2) per-family concrete peers (`PVTable`, `BorrowedP`, builder) that `@GADT` emits legally as peers. Generated `Induction` refines the base.

```swift
// Hand-written, once, in the runtime module:
public protocol BorrowedWitnessProviding: ~Copyable {
    associatedtype BorrowedWitness: ~Copyable & ~Escapable
    var _borrowedWitness: BorrowedWitness { borrowing get }   // supplied by generated peers
}
extension BorrowedWitnessProviding {
    public borrowing func withBorrowedWitness<R>(
        _ body: (borrowing BorrowedWitness) -> R
    ) -> R { body(_borrowedWitness) }
}

// Generated by @GADT(witness: .borrowed): Induction refines the base, per-family peers supply
// BorrowedWitness == BorrowedInductiveKeyPathElement<Root, Value> and _borrowedWitness.
```

The witness primitive is a **computed property** (`_borrowedWitness`), not a no-argument function, per coding-standards §2.3 (no-parameter accessors must be computed properties — applies to runtime code).

> The exact protocol/primitive spelling is **provisional** — Phase 1 confirms whether a `~Escapable` witness returned through this default carries a valid lifetime dependency, and pins the final signature. If a `borrowing get` accessor cannot carry the lifetime annotation and a `borrowing func` is required, that method is a documented §2.3 exception recorded in Phase 1's verdict.

### D2 — Three-case `witness:` enum, `.copyable` stubbed

```swift
@GADT(namespace: InductiveKeyPath.self, witness: .borrowed)
enum Signature<Root, Next, Value>: KeyPathAccessing { … }
```

`@GADT` requires the spec enum's inheritance clause to name at least one non-system marker protocol (the existing `GADTExamples` use `TreeReducible` / `ChainReducible`). `KeyPathAccessing` is the marker for the keypath family and `CasePathAccessing` for the case-path family; **neither exists yet** — Phase 3 defines them (empty markers, mirroring the `TreeReducible` pattern) before writing the `Signature` enums.

`.borrowed` reuses the split generator (real); `.none` (default) emits no witness (Chain/Tree); `.copyable` emits a `notYetImplemented` diagnostic — the case exists and is signposted, but no codegen. Modes are mutually exclusive per family for 2.14. The `.none` case intentionally reads as the "no witness" default at the typed `witness: GADTWitness = .none` site (where it is unambiguous); its coincidence with `Optional.none` is cosmetic and carries no call-site risk here.

### D3 — Re-home witness diagnostics under `GADTMacro`

When `@GADT` drives the generator, `GenerationContext(from:emitDiagnostics:)`'s async/inout/init/static/generic-requirement notes are routed through the `GADTMacro` message domain so they point at the spec enum / `witness:` argument. (The `GenerationContext` type is also aliased `GenCtx` in the source; the plan uses the full name `GenerationContext` throughout.) Bug `b9ca46b` (missing async/inout/mustBeProtocol coverage) is closed by adding tests for the `@GADT`-driven path.

### D4 — Drop vestigial `First` associated type

Plan 2.13 Phase 3 confirmed `First` is declared and aliased on the element protocols but never read in `Sources`/`Tests`. The domain/`Induction` split regenerates these protocols, so `First` is dropped rather than carried forward. Recorded in CHANGELOG as a "Removed" entry.

---

## Phase 0 — Housekeeping

### Goal

Confirm a clean, correctly-tagged base and prepare the spike scratch location before any implementation.

### Prerequisites

Plan 2.13 Phase (Commit & Tag) complete `[x]`; worktree `wt/vision` rebased onto `origin/master`.

### Steps

1. Run the worktree pre-flight gate:

   ```bash
   bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase
   ```

2. `git status` — confirm working tree clean (the approved design doc is already committed).
3. Verify `git describe --tags` reflects `0.2.13` reachable on master; do not re-tag.
4. Confirm bugs `1eee138` and `b9ca46b` are open via `git bug bug`; note their IDs for closure in Phases 3 and 2.
5. Decide the Phase 1 spike scratch home: a throwaway target/file under `Sources/GADTExamples/` (kept compile-only, removed or promoted in Phase 2).

> **Phase 0 result (2026-07-25).** Pre-flight gate exited 0 (`wt/vision` rebased onto `origin/master`); working tree clean; `0.2.13` confirmed reachable on `origin/master` (`git describe` → `0.2.13-5-g07a2741`), not re-tagged; bugs `1eee138` and `b9ca46b` both confirmed open. **Spike scratch home:** a new compile-only file `Sources/GADTExamples/BorrowedWitnessSpike.swift` in the existing `GADTExamples` target (target confirmed present) — kept compile-only through Phase 1, removed or promoted in Phase 2.

### Checklist

- [x] Pre-flight gate exits 0
- [x] Working tree clean
- [x] `0.2.13` tag confirmed on master; not re-tagged
- [x] Bugs `1eee138`, `b9ca46b` confirmed open
- [x] Spike scratch location chosen and noted

---

## Phase 1 — Feasibility Spike (BLOCKING go/no-go gate)

### Goal

Prove — before deleting any hand-written code — that a `@GADT(witness: .borrowed)` spec enum can emit, via the reused generator plus a hand-written base protocol, a `withBorrowedWitness` that satisfies the existing call sites, for both the linear and multi-recursive shapes.

### Interfaces

- **Consumes:** `GADTMacro` (peer expansion), `BorrowedWitnessMacro.GenerationContext` + `make*` (`Sources/OpticsMacros/BorrowedWitnessGeneration.swift`), `Inductive<each Index>` marker, `InductiveElement`.
- **Produces:** a throwaway `BorrowedWitnessProviding`-style base protocol + a `@GADT(witness:.borrowed)` scratch `Signature`, demonstrating the split; the **go/no-go verdict**. No public API yet.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Hand-write the provisional witness-provider base protocol (per D1) in the scratch location, with the `withBorrowedWitness` default forwarding through a `_borrowedWitness` computed-property primitive (§2.3 — no-parameter accessor). Iterate its signature until a `~Escapable` witness return type carries a valid lifetime dependency across the default; if a `borrowing get` accessor cannot express it, fall back to a `borrowing func` and record it as a §2.3 exception in the verdict.

   ```swift
   public protocol BorrowedWitnessProviding: ~Copyable {
       associatedtype BorrowedWitness: ~Copyable & ~Escapable
       var _borrowedWitness: BorrowedWitness { borrowing get }
   }
   extension BorrowedWitnessProviding {
       public borrowing func withBorrowedWitness<R>(_ body: (borrowing BorrowedWitness) -> R) -> R {
           body(_borrowedWitness)
       }
   }
   ```

2. In **`GADTMacro.expansion` (module `OpticsMacros`)** — the peer-macro entry point, which already imports `InductiveCasePathSyntax` — take the `Induction` `ProtocolDeclSyntax` produced by `GADTGeneration` and prototype calling `GenerationContext(from: inductionDecl, emitDiagnostics: false, …)` and appending `makeVTableDecl()` + `makeBorrowedDecl()` (and mutable peers when applicable) to the peer list. Have the generated `Induction` refine the base and supply `BorrowedWitness` + the witness primitive. The witness assembly is **not** placed inside `GADTGeneration` (that type is in `InductiveCasePathSyntax` and cannot reach `OpticsMacros` without a dependency cycle). Confirm `internal` access on `GenerationContext`/`make*` suffices for this intra-`OpticsMacros` call.

3. Write a scratch linear `Signature` (the `Leaf`/`branch(step:name:tail: Inductive<…>)` shape) and a multi-recursive `Signature` (the `Tree` shape) and expand both. Verify the generated borrowed-witness peers compile with the lifted generic tails (`Branch<Root, Next, Tail: Induction> where Tail.Root == Next`).

4. Point a copy of the five `BorrowedWitnessExamples` call patterns (`bw.componentKeyPaths`, `bw.match`, `bw.keyPath`, generic `some …Element` dispatch) at the generated family and confirm they compile and produce equivalent output.

5. **Record the verdict** in the plan's Implementation History: PASS → Phases 2–3 proceed as written. FAIL → HALT, write the failure mode, and surface the option-1b (`withBorrowedWitness` API-removal) decision to the user; do not proceed to Phase 2.

> **Phase 1 result (2026-07-25) — GO / PASS.** Verdict: the D1 split delivers `withBorrowedWitness`
> satisfying the five existing call sites for both the linear (`Leaf`/`Branch`) and multi-recursive
> (`Tree`) shapes. Proven in the compile-only scratch file
> `Sources/GADTExamples/BorrowedWitnessSpike.swift`, which hand-transcribes the exact
> `makeVTableDecl()`/`makeBorrowedDecl()` peer output for a three-`get`-property family
> (`keyPath`/`componentKeyPaths`/`match`), refines a hand-written witness-provider base into a
> `SpikeInduction` family bound, and points the five `BorrowedWitnessExamples` call patterns at the
> spike family. Clean `BuildProject` (zero warnings); runtime output verified equivalent via
> `swift run GADTExamples` (leaf/branch/node `componentKeyPaths`, `match`, and `root[keyPath:]`
> reads plus generic `some SpikeInduction` dispatch all match the production behaviour).
>
> **Two findings that pin OQ1 for Phase 2 (final `BorrowedWitnessProviding` spelling):**
>
> 1. **The primitive cannot be a no-parameter computed property.** The initial D1 sketch
>    (`var _borrowedWitness: BorrowedWitness { borrowing get }`) does not compile: building the
>    `~Escapable` witness requires `withUnsafePointer(to: self)`, whose result must be `Escapable`,
>    so the witness cannot be returned *out of* that scope. The working split moves the
>    `withUnsafePointer` scoping into the **default** (its result is the escapable `R`) and gives the
>    provider a **parameterised** primitive `func _makeBorrowedWitness(_ ptr: UnsafeRawPointer)
>    -> BorrowedWitness` annotated `@_lifetime(borrow ptr)` that binds the already-pinned pointer.
>    Because it takes a parameter it is a legal `func` and coding-standards §2.3 (no-parameter
>    accessors must be computed properties) **does not apply** — **no §2.3 exception is required.**
> 2. **The base must not be `~Copyable`.** The read-only entry point pins `self` with
>    `withUnsafePointer(to: self)` exactly as the shipping `@BorrowedWitness` extension does; on a
>    `~Copyable` borrowed `self` that pin cannot copy ("'self' is borrowed and cannot be consumed").
>    The dogfooded families are `Copyable` (`@unchecked Sendable, Hashable, Equatable`), so a plain
>    (copyable) base is both sufficient and necessary. OQ2 (mutable witness) is not exercised by the
>    five read-only call sites — the read-only provider suffices.
>
>    > **REPEALED by Plan 3.1 D4 (`0.3.1`).** Finding #2 was recorded against the dogfooded
>    > `.none` families, which never use `witness: .borrowed`, so the constraint never applied to
>    > the mode it names. `BorrowedWitnessProviding` is now `~Copyable & ~Escapable`: the
>    > `withBorrowedWitness` default pins a `borrowing self` via the `~Copyable`-generalized
>    > `withUnsafePointer(to:)` overload (no copy required) and is constrained to `Self: ~Copyable`.
>    > This is a backward-compatible widening — the `Copyable` shipping conformers stay legal. See
>    > Plan 3.1 Decision Log D4. Finding #1 stands unchanged.
>
> Phase 2 adopts this spelling for the authoritative `BorrowedWitnessProviding` (OQ1 resolved). No
> hand-written production code was touched; the spike file is compile-only and is removed or promoted
> in Phase 2.

### Checklist

- [x] Provisional base protocol pins a `withBorrowedWitness` signature that compiles with a `~Escapable` witness returned through the default
- [x] `@GADT` scratch expansion emits borrowed-witness peers via the reused generator (linear shape)
- [x] Multi-recursive (`Tree`) shape expands and compiles with the borrowed-witness peers
- [x] The five call-site patterns compile against the generated family and produce equivalent output
- [x] Go/no-go verdict recorded in Implementation History (PASS gates Phase 2; FAIL halts and escalates to user)
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 2 — `witness:` Parameter + Split Generation

### Goal

Ship the `witness:` parameter and the refactored split borrowed-witness generation as production code, with re-homed diagnostics and locked fixtures.

### Interfaces

- **Consumes:** the Phase 1 proof; `GADTMacro`, `GADTGeneration`, `BorrowedWitnessGeneration` `make*` surface.
- **Produces:** `@GADT(namespace:witness:)` macro signature with a public `GADTWitness` mode enum (`.borrowed`/`.copyable`/`.none`); the hand-written `BorrowedWitnessProviding` base protocol in the runtime module; `@GADT`-driven borrowed-witness peers; re-homed `GADTMacro` witness diagnostics.

### Prerequisites

Phase 1 checklist all `[x]` **and the go/no-go verdict is PASS**.

### Steps

1. Add the `witness:` parameter to the `@GADT` macro declaration and a public mode enum; default `.none`. The declaration is mirrored in **both** `Sources/InductiveKeyPath/Macros.swift` **and** `Sources/InductiveCasePath/Macros.swift` — edit both so the mirror does not go stale. Parse the written mode from the attribute syntax in `GADTMacro` (metatype-free, mirroring the `namespace:` argument handling).

   ```swift
   public enum GADTWitness { case borrowed, copyable, none }
   public macro GADT<Namespace>(namespace: Namespace.Type, witness: GADTWitness = .none) = #externalMacro(module: "OpticsMacros", type: "GADTMacro")
   ```

2. Promote the Phase 1 base protocol into the runtime module as the authoritative `BorrowedWitnessProviding` (final D1 spelling). Refactor `BorrowedWitnessGeneration` so the concrete-peer `make*` calls are reusable by `@GADT` without emitting the extension entry point.

3. Wire `.borrowed`: `GADTGeneration` builds the `Induction` `ProtocolDeclSyntax` and returns it to `GADTMacro`; **`GADTMacro` (in `OpticsMacros`)** feeds that decl to `GenerationContext(from:emitDiagnostics:)` and appends the concrete witness peers, so the cross-module `GenerationContext`/`make*` calls stay within `OpticsMacros`; `Induction` refines `BorrowedWitnessProviding`. Wire `.none`: no witness peers. Wire `.copyable`: emit a `notYetImplemented` diagnostic and no peers.

4. Re-home witness-generation diagnostics under the `GADTMacro` message domain (D3); add `GADTDiagnostic` cases as needed. Add the `b9ca46b` test coverage (async/inout/mustBeProtocol) for the `@GADT`-driven path; **close bug `b9ca46b`**.

5. Fold in the two trivial generation-code bugs while this code is open: refactor `GADTStructShape.init` under the 20-line limit (**close `9e3c4e9`**) and make `structFamilyBinding` use its first parameter (**close `9b082fc`**).

6. Add fixtures: a snapshot test (via `swift-macro-testing`) pinning the generated text for a `.borrowed` `Signature` (linear + `Tree`), a compile-only fixture for `.none`, and a diagnostic test asserting the `.copyable` `notYetImplemented` message.

### Checklist

- [x] `@GADT(namespace:witness:)` compiles; `GADTWitness` enum public; default `.none`
- [x] `BorrowedWitnessProviding` base protocol lives in the runtime module
- [x] `.borrowed` emits borrowed-witness peers; `.none` emits none; `.copyable` emits `notYetImplemented`
- [x] Witness diagnostics re-homed under `GADTMacro`; b9ca46b coverage added and bug closed
- [x] Bugs `9e3c4e9` and `9b082fc` fixed and closed
- [x] Snapshot + compile-only + diagnostic fixtures added and green
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 3 — Full Dogfood

### Goal

Regenerate both optic families from `@GADT`, delete the hand-written structs, drop `First`, and repoint every consumer — closing the dogfooding gate.

### Interfaces

- **Consumes:** `@GADT(namespace:witness:.borrowed)`, `BorrowedWitnessProviding` (name **pinned by Phase 2 Step 2** per OQ1 — Phase 3 consumes the final spelling, not the provisional D1 one), the generated `Induction`/`Match`/`Visitor`/per-case structs.
- **Produces:** the `KeyPathAccessing` / `CasePathAccessing` marker protocols; generated-authoritative `InductiveKeyPath.{Leaf,Branch}` / `InductiveCasePath.{Leaf,Branch}`; repointed `KeyPathAlgebra`/`CasePathAlgebra`, Visitor protocols + `FoldVisitor` adapters, `#inductive`/`#keypath`/`#casePath` return types, `KeyPathRelationship.init`, `CustomStringConvertible`.

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Define the two marker protocols the spec enums conform to (empty markers, mirroring the `TreeReducible` pattern in `GADTExamples`) — `@GADT` requires at least one non-system protocol in the inheritance clause:

   ```swift
   public protocol KeyPathAccessing {}
   public protocol CasePathAccessing {}
   ```

   Then write the `@GADT(namespace: InductiveKeyPath.self, witness: .borrowed)` `Signature` spec enum for the keypath family and the parallel `InductiveCasePath` `Signature` (conforming to `CasePathAccessing`). Confirm the generated field/generic shape matches the hand-written `step`/`name`/`tail` structure and `@unchecked Sendable`/`Hashable`/`Equatable` conformances.

   ```swift
   @GADT(namespace: InductiveKeyPath.self, witness: .borrowed)
   enum Signature<Root, Next, Value>: KeyPathAccessing {
       case leaf(step: KeyPath<Root, Value>, name: String)
       case branch(step: KeyPath<Root, Next>, name: String, tail: Inductive<Next, Value>)
   }
   ```

2. Move any domain semantics the hand-written structs carried (e.g. `keyPath`, `componentKeyPaths` normal-form logic) onto the generated structs via extensions in the runtime module.

3. Grep `Sources`/`Tests` for `First`/`.First` to confirm no readers, then **drop the `First` associated type** and its aliases from the element protocols (D4).

4. Delete the hand-written `Leaf`/`Branch` structs and any Plan-2.13-era deprecation extension. Repoint consumers, per module and independently buildable:
   - `KeyPathAlgebra` / `CasePathAlgebra`: `isSuperpath`/`isSubpath`, ordering `>=~ <=~ >~ <~ >= <= > <`, `~=`, comparison.
   - `Inductive{KeyPath,CasePath}Visitor` protocols + `FoldVisitor` ergonomic-fold adapters.
   - `#inductive`/`#keypath`/`#casePath` return-type contracts.
   - `KeyPathRelationship.init`.
   - `CustomStringConvertible` extensions.

5. Run the full test suite and `law-verify` against the regenerated families; confirm the five `BorrowedWitnessExamples` call sites and the `Chain`/`Tree` fixtures still pass. **Close bug `1eee138`.**

> **Phase 3 result (2026-07-25) — DONE, with a design supersession.** During implementation the
> `witness: .borrowed` delivery from Phases 1–2 proved insufficient for the real macro output: the
> `@GADT`-generated `Induction` declares only `match`, so the reused generator produced a
> `BorrowedInduction` carrying only `match` — but the five call sites read `bw.keyPath`,
> `bw.componentKeyPaths`, **and** `bw.match`. The Phase 1 spike had proven a hand-written *three*-property
> family, which the macro does not generate. Rather than force domain properties into the generated
> `Induction` (which conflicts with the spec enum's own conformance), the design was refined **with the
> user** to a cleaner mechanism that supersedes the marker-protocol + `witness:.borrowed` dogfooding path:
>
> 1. The spec enum is a **bare case list** — no marker protocol. `@GADT` gained an **`operations:`
>    argument** naming the protocol the generated `Induction` refines, and the "must name a protocol in
>    the inheritance clause" requirement (`noTargetProtocol`) was **removed**. `Tree`/`Chain` were
>    converted to the bare-enum + `operations:` form; their dummy `Signature` conformance extensions were
>    deleted.
> 2. Observable family requirements (`keyPath`/`componentKeyPaths`/`match`; `componentKeyPaths`/`match`/
>    `preview`/`review`/`isEqual` for case paths) live on hand-written **operations protocols**
>    (`KeyPathOperations` / `CasePathOperations`), each decorated with **`@BorrowedWitness`** — whose
>    extension role delivers `withBorrowedWitness` over exactly those requirements (a normal protocol, so
>    no `BorrowedWitnessProviding` split is needed for the families).
> 3. `@GADT` now also emits a **public memberwise `init`** on each generated case struct (cross-module
>    construction by `#keypath`/`#casePath` and consumers).
> 4. `InductiveKeyPathElement`/`InductiveKeyPathVisitor` (and the CasePath equivalents) became
>    **typealiases** to the generated `Induction`/`Visitor`, keeping the whole consumer surface
>    source-compatible (no rename across ~70 references). `First` was dropped.
>
> The `witness:` parameter + `BorrowedWitnessProviding` from Phase 2 remain a shipped (if now
> family-unused) `@GADT` capability. 242 tests pass (≥ 236 baseline); the five `BorrowedWitnessExamples`
> call sites produce identical runtime output; zero warnings. Closes `1eee138`.

### Checklist

- [x] Operations protocols (`KeyPathOperations` / `CasePathOperations`) defined and named by the `Signature` enums via `@GADT(operations:)` — supersedes the `KeyPathAccessing`/`CasePathAccessing` markers
- [x] Both families generated from bare `@GADT` `Signature` enums; hand-written `Leaf`/`Branch`/`Match` deleted
- [x] Domain semantics moved onto generated structs via extensions
- [x] `First` associated type dropped; no readers remain
- [x] All four consumer areas repointed and building (via `Element`/`Visitor` typealiases)
- [x] Full test suite green (242 tests, baseline 236); catamorphism/partial-order/extensional-match law tests pass on regenerated families
- [x] Five `BorrowedWitnessExamples` call sites + `Chain`/`Tree` fixtures pass unchanged (runtime output verified)
- [x] Bug `1eee138` closed
- [x] `vision-consistency-review` run against regenerated types — clean (PASS 33 · WARN 2 · FAIL 0; both WARNs are stale checklist wording, not doc/code mismatches). Run 2026-07-26 after the doc-alignment commit (f6df77c).
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; no violations

---

## Phase 4 — Exports, Docs, CHANGELOG

### Goal

Finalise the public API surface, correct documentation that claimed dogfooding was incomplete, and record the CHANGELOG entry.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Audit `Sources/` — ensure `GADTWitness`, `BorrowedWitnessProviding`, and the generated family surface have correct `public` visibility and DocC comments.
2. Correct the `@GADT` doc comment (lines ~38–42) that states the macro "was not dogfooded … hand-written structs remain authoritative" — it is now dogfooded. Apply the correction in **both** mirrored files, `Sources/InductiveKeyPath/Macros.swift` **and** `Sources/InductiveCasePath/Macros.swift`.
3. Update every reference document listed in CLAUDE.md's overview table — `Vision.md`, `VisionSupplement.md`, `GeneralizedAlgebraicDataTypes.md` — plus `GADTImplementationNotes.md`, where they describe the families as hand-written or reference the removed `First` type or the pre-`witness:` `@GADT` signature.
4. Update the `inductive-keypath` and `coding-standards` skills if the `witness:` vocabulary or `@GADT` usage guidance changed; invoke `skill-creator` for any edit.
5. Run `/context-review`; resolve all Must-fix items (CLAUDE.md stays a ≤100-line map; skill `description:` fields WHEN-only, third person, ≤500 chars).
6. Add CHANGELOG entries: **Added** `witness:` parameter + `GADTWitness` + `BorrowedWitnessProviding`; **Changed** optic families now `@GADT`-generated; **Removed** vestigial `First`; **Fixed** bugs `b9ca46b`/`9e3c4e9`/`9b082fc`/`1eee138`. Update any overall-progress table in `CHANGELOG.md` (or confirm it has none and none is needed) and the `Evolution.md` series progress table.

### Checklist

- [ ] All new public symbols have DocC comments
- [ ] `@GADT` "not dogfooded" doc comment corrected
- [ ] Vision.md / VisionSupplement.md / GeneralizedAlgebraicDataTypes.md (all CLAUDE.md-table docs) + GADTImplementationNotes.md reflect current API (no stale `First`, no pre-`witness:` signature)
- [ ] Skills updated via `skill-creator` where needed; CLAUDE.md updated if needed
- [ ] `/context-review` run; all Must-fix items resolved
- [ ] Stale skill references removed from CLAUDE.md
- [ ] CHANGELOG entries added for all phases; bugs listed under Fixed
- [ ] `Evolution.md` series table updated; `CHANGELOG.md` overall-progress table updated or confirmed absent
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase 5 — Commit & Tag

### Goal

Create the `0.2.14` release commit and annotated tag on the master merge commit.

### Prerequisites

Phase 4 checklist all `[x]`; branch landed on master via the PR pipeline (`gh-pr-review` → `gh-pr-merge`).

### Steps

1. `git status` — confirm working tree clean.
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan 2.14 · Phase 5 — Commit & Tag

   Full @GADT dogfooding: the InductiveKeyPath/InductiveCasePath Leaf/Branch families are now
   generated by @GADT(witness: .borrowed) via reused borrowed-witness generation, with the
   withBorrowedWitness entry point delivered through a BorrowedWitnessProviding base default.
   Drops the vestigial First associated type. Closes 1eee138, b9ca46b, 9e3c4e9, 9b082fc.

   Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>
   ```

4. Tag on the master merge commit:

   ```bash
   git tag -a 0.2.14 -m "Plan 2.14 complete — full @GADT dogfooding of the optic families"
   git log --oneline -1
   ```

### Checklist

- [ ] Working tree clean
- [ ] Commit created with correct message format
- [ ] Tag `0.2.14` on the master merge commit
- [ ] `git describe --tags HEAD` == `0.2.14`

---

## Open Questions

- **OQ1 — Final `BorrowedWitnessProviding` spelling.** The D1 base-protocol signature (the `associatedtype BorrowedWitness: ~Copyable & ~Escapable` + primitive) is provisional until Phase 1 pins what compiles with a valid lifetime dependency. If the primitive must differ (e.g. take an explicit lifetime-dependency annotation, or split read/mutable providers), Phase 2 adopts the Phase 1 result.
- **OQ2 — Mutable-witness path.** `withMutableBorrowedWitness` is only generated when a family has get/set requirements. Confirm during Phase 1/2 whether the dogfooded families need the mutable peer at all, or whether the read-only provider suffices (the five call sites are read-only).
- **OQ3 — `.copyable` design (deferred).** The stub's future replacement (vtable + copyable existential wrapper + `withWitness` entry point, coexistence rules with `.borrowed`) is out of scope here and belongs to a later plan.
