# Plan 3.7 — Non-Copyable Variants of the Three Shipping `@GADT` Families

> **Release:** patch
> **Landed:** 0.3.7
> **Version target:** assigned at land (release: patch)
> **Depends on:** `0.3.1`

---

## Overview

Plan 3.1 made the `@GADT(witness: .borrowed)` generation chain genuinely non-copyable, but
deliberately confined that work to the `.borrowed` path and left the three shipping
`witness: .none` families — `InductiveKeyPath`, `InductiveWritableKeyPath`, and
`InductiveCasePath` — as `Copyable & Escapable`. Plan 3.7 discharges that deferral **additively**:
it introduces a **non-copyable sibling family** for each of the three optics, built by applying
the Plan 3.1 ownership machinery (case structs `~Copyable`; the transient read/write witness
`~Copyable & ~Escapable`) to each shipping family's existing `Signature`. The Copyable shipping
families are **untouched** — no conversion, no breaking change — so a caller who needs the
value-algebra (`~=`, prefix operators, `Hashable`, `Equatable`, storage in `Set`/`Dictionary`)
keeps using them, while a caller who wants a long inductive chain that is never copied wholesale
opts into the non-copyable sibling. Each sibling additionally carries **borrowing-receiver forms**
of `~=` / prefix-comparison over its `componentKeyPaths`, so path inspection survives the loss of
`Copyable` value semantics where it can be expressed without a copy.

Because the mechanism (a new non-copyable `@GADT` witness mode versus hand-authored sibling
namespaces) carries generator-threading risk, it is settled by a **Phase 0 risk-gate spike** that
mirrors Plan 3.1's D3 gate: try the witness-mode route first, fall back to hand-authored sibling
namespaces if the generator resists, and record the decision before Phase 1.

### Delivered vs. deferred

| | Plan 3.1 end state | Plan 3.7 end state |
|---|---|---|
| Lenses (read-only) | `InductiveKeyPath.{Leaf,Branch}` `Copyable & Escapable` | **Unchanged**, plus a non-copyable read-only sibling family |
| Prisms | `InductiveCasePath.{Leaf,Branch}` `Copyable & Escapable` | **Unchanged**, plus a non-copyable prism sibling family |
| Writable lenses | `InductiveWritableKeyPath.{Leaf,Branch}` `Copyable & Escapable` | **Unchanged**, plus a non-copyable writable sibling family |
| `.borrowed` families | Non-copyable (case `~Copyable`; witness `~Copyable & ~Escapable`) | **Unchanged** — reused as the generation blueprint |
| Path algebra on non-copyable optics | none | Shared `NonCopyableInductivePath` bound + borrowing-receiver `~=` / prefix-comparison over `componentKeyPaths` |
| Traversals | deferred | deferred (Plan 4) |

### Unchanged behaviors

- The three shipping families — `InductiveKeyPath.{Leaf,Branch}`,
  `InductiveWritableKeyPath.{Leaf,Branch}`, `InductiveCasePath.{Leaf,Branch}` — keep their
  current `Copyable & Escapable` shape, their `@unchecked Sendable, Hashable, Equatable`
  conformances, and their by-value call sites, **byte-for-byte**.
- The path algebra operators on the shipping families (`~=`, `>=~`, `<=~`, `>~`, `<~`, `>=`,
  `<=`, `>`, `<`) and `componentKeyPaths` behave identically.
- `#inductive`, `#inductiveWritable`, `#keypath`, `@Lens`, `@Prism`, `@GADT`, and
  `@BorrowedWitness` expansions are unchanged for every existing spelling. The non-copyable
  variant is reached only through a **new** opt-in (a macro argument or a new spelling settled in
  Phase 0/1); no existing invocation changes behavior.
- The `.none`, `.borrowed`, and `.copyable` (stub) `@GADT` witness paths are unchanged; the
  spike, if it takes the witness-mode route, **adds** a mode rather than altering an existing one.
- The shared bases widened in Plan 3.1 (`InductiveElement`, `BorrowedWitnessProviding`,
  `MutableBorrowedWitnessProviding`, all `~Copyable & ~Escapable`) and the D3 split-base fallback
  (`Inductive.child: any (InductiveElement & Copyable)`) are reused as-is, not re-widened.

---

## Non-Goals

- **In-place conversion** of the shipping families to non-copyable — explicitly rejected (D1); the
  shipping families keep their value-algebra. Any future flip of the defaults is a separate plan.
- **Traversal / affine-traversal** non-copyable variants — Plan 4/5 material; only the three
  shipped optics get siblings here.
- **`Hashable`/`Equatable`/`Set`/`Dictionary` storage** for the non-copyable variants — a
  `~Copyable` type cannot satisfy those protocols; the variants carry only borrowing comparison
  (D2), never hashing or collection membership.
- **Re-widening the shared bases** or reworking the D3 split-base erasure — reused unchanged.
- **Any `Package.swift` dependency change** — this plan requires none.
- **Full `.copyable` witness-mode design** (still a `notYetImplemented` stub per Plan 2.14 D2).
- Reworking `Getter`/`Setter`/`Lens` homing (Plan 3 OQ1) or the algebra-generalization mechanism
  (Plan 3 OQ2).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Borrowing-receiver `~=` / prefix operators do not typecheck ergonomically on a `~Copyable` operand (operator functions expect owned/Copyable operands) | Med | **Phase 4 is gated.** If a `static func ~=` over `borrowing` operands is rejected or ambiguous, downgrade to a named `borrowingMatches(_:)` / `isBorrowingSubpath(of:)` method surface, record it (Open Question OQ1), and ship — do not block the plan on operator sugar. |
| Witness-mode generator threading resists extending `.none` generation to emit `~Copyable` case structs (the shipping families' `@unchecked Sendable/Hashable/Equatable` splices assume Copyable) | Med | **Phase 0 risk-gate spike** (blocking). On resistance, adopt the hand-authored **sibling-namespace** fallback that reuses the Plan 3.1 `~Copyable & ~Escapable` bases directly. Decision recorded before Phase 1 (mirrors Plan 3.1 D3). |
| Non-copyable existential erasure for the sibling's `Inductive.child` re-triggers the failure Plan 3.1 hit at its Phase 0 gate | Med | Reuse the Plan 3.1 **D3 split-base fallback**: the non-copyable sibling refines its own `~Copyable & ~Escapable` base and does **not** participate in the Copyable erased-carrier walk. No new existential shape is introduced. |
| `withUnsafePointer(to: self)` fails to pin a `borrowing self` on a `~Copyable` sibling (the Plan 2.14 OQ1 failure) | Med | Reuse the `~Copyable`-generalized `withUnsafePointer(to: borrowing:)` overload already proven in Plan 3.1; keep the pin in the base default over a `borrowing self` receiver. Consult `swift-ownership-expert`. |
| Snapshot churn from a third generated variant masks a real regression | Low | Re-snapshot deliberately per phase; diff the generated text and confirm every `~Copyable`/`~Escapable`/`@_lifetime` token is intentional before accepting. |
| Adding a sibling family silently perturbs a shipping-family conformance | Low | Every family-adding phase ends with a full `BuildProject` of all targets; the shipping families must build with zero warnings, and a `law-verify` run on the shipping families must stay green. |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated.
- `-warnings-as-errors` on all targets — warnings are build failures.
- No `Combine` — `async`/`await` only.
- No force unwraps.
- No `@escaping` closures outside macro targets (see `coding-standards`).
- Suppressing `Copyable`/`Escapable` uses `~Copyable`/`~Escapable`, and lifetime dependencies use
  `@_lifetime(...)`; these are the only sanctioned constructs for ownership work
  (`swift-ownership-expert`).
- **Additive only:** no `.none`-family type, conformance, or call-site may change shape. The
  non-copyable variants are new symbols reached through a new opt-in.
- Governing ownership rule (inherited from Plan 3.1 D2/D6): **`~Copyable` lives on the case type**
  (so a long chain is never copied wholesale) while **`~Escapable` lives only on the transient
  witness**, never on the case type (case structs stay `~Copyable` & Escapable so they remain
  constructible and returnable).
- Naming: generated types keep their dotted form (`Namespace.Leaf`, `Namespace.Branch`,
  `Namespace.Induction`, `Namespace.Visitor`, `Namespace.Match`); flat names remain banned.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Mechanism risk-gate spike | One-file compile check of the witness-mode route; recorded GO/NO-GO decision (witness-mode vs. sibling-namespace) and the variant's public spelling |
| 1 | Non-copyable `InductiveKeyPath` variant | Read-only lens sibling family (`~Copyable` case structs), zero-copy `get` via `withBorrowedWitness`, and the shared `NonCopyableInductivePath` bound |
| 2 | Non-copyable `InductiveCasePath` variant | Prism sibling family; `preview`/`review` via the borrowed read witness |
| 3 | Non-copyable `InductiveWritableKeyPath` variant | Writable lens sibling family; `set`/`modify` via `MutableBorrowedInduction` |
| 4 | Borrowing path algebra *(gated)* | Borrowing-receiver `~=` / prefix-comparison over `componentKeyPaths` for the variants, or the `borrowingMatches`/`isBorrowingSubpath` method fallback |
| 5 | Examples & law verification | Non-copyable demo in `GADTExamples`; `law-verify` + `vision-consistency-review` on the variants |
| 6 | Exports, Docs, CHANGELOG | Public API surface, DocC, `Vision.md`/`Evolution.md` updates, CHANGELOG "Added" |
| 7 | Commit & Tag | Land-time patch tag |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Additive sibling families, not in-place conversion | Plan 3.1's non-goal was worded as "converting" the shipping families; converting would forfeit their value-algebra | (a) in-place conversion (breaking); (b) additive parallel variants; (c) variant now, convert later | (b) — add non-copyable siblings; the Copyable families are untouched |
| D2 | Variants carry borrowing comparison in addition to zero-copy access | A `~Copyable` path cannot be `Hashable`/`Equatable` or stored in collections, but path *inspection* is the library's point | (a) zero-copy access only; (b) borrowing comparison too | (b) — add borrowing-receiver `~=`/prefix comparison where feasible; gated by Phase 4 |
| D3 | Release kind = patch | A minor bump would land `0.4.0`, the version the Vision reserves for Plan 4 (Traversal) | (a) patch → `0.3.5`; (b) minor → `0.4.0` | (a) — keep `0.4.0` free; the work is purely additive |
| D4 | Mechanism chosen by a Phase 0 risk-gate spike | Extending `.none` generation to non-copyable output carries generator-threading risk | (a) witness-mode; (b) hand-authored namespaces; (c) spike-then-decide | (c) — witness-mode preferred, namespace fallback, decision recorded before Phase 1 |
| D5 | **GO — witness-mode, via the existing `witness: .borrowed` mode over a fresh `~Copyable & ~Escapable` operations marker** (refines D4) | The Phase 0 probe compiled the shipping `InductiveKeyPath.Signature` field shape in `.borrowed` witness mode and read a `~Copyable` chain through `withBorrowedWitness` (gated as used) | (a) add a new `.noncopyable` generator mode; (b) reuse the existing `.borrowed` mode (already emits `~Copyable` case structs + borrowed read/write witnesses) over a non-copyable operations marker; (c) hand-authored sibling namespaces | (b) — no new generator mode needed; each sibling reuses `.borrowed` over a fresh non-copyable `operations:` marker (the shipping `KeyPathOperations` refines `Hashable/Equatable/Sendable` and so requires Copyable — it cannot be reused). Public opt-in spelling: **distinct `NonCopyable*` sibling namespaces** (OQ2) |

### D1 — Additive sibling families, not in-place conversion

The shipping families' entire reason to be `Copyable` is the **value-algebra**: `~=`, the prefix
and comparison operators, `Hashable`, `Equatable`, and storage in `Set`/`Dictionary` all require
owned, copyable values. Converting them in place (Plan 3.1's literal non-goal wording) would be a
pre-1.0 breaking change that deletes that surface. Instead, 3.7 keeps each Copyable family exactly
as shipped and introduces a **parallel non-copyable sibling** built from the *same* `Signature`.
The two live side by side; the caller selects value-algebra (Copyable) or zero-copy chains
(non-copyable) at the point of use.

```swift
// Unchanged — the shipping Copyable family, full value-algebra:
let a = #inductive(\Person.address.city)          // InductiveKeyPath.* : Copyable, Hashable
let b = #inductive(\Person.address.street)
if a ~= b { /* value-level path comparison */ }

// New — the non-copyable sibling, never copied wholesale (opt-in spelling settled by the mechanism spike):
let p = #inductive(\Person.address.city, noncopyable: true)   // ~Copyable case chain
let city = p.withBorrowedWitness { $0.get(person) }           // zero-copy read
```

### D2 — Variants carry borrowing comparison in addition to zero-copy access

Losing `Copyable` costs `Hashable`/`Equatable`/collection storage, but the library's defining
capability is **path inspection** (`~=`, prefix ordering, `classify`) over the cut-eliminated
`componentKeyPaths` normal form — which is a `[String]` computed by *borrowing* the path, not by
owning it. So the variants expose borrowing-receiver comparison over `componentKeyPaths` even
though they cannot hash. Where a `static func ~=` over `borrowing` operands proves un-ergonomic,
Phase 4 substitutes an explicit method surface (`borrowingMatches(_:)`,
`isBorrowingSubpath(of:)`).

```swift
let p = #inductive(\Person.address.city, noncopyable: true)
let q = #inductive(\Person.address, noncopyable: true)
// borrowing prefix check — no copy of either chain:
if q.isBorrowingSubpath(of: p) { /* q is a prefix of p */ }
```

### D3 — Release kind = patch

Under land-time semantic versioning (Plan 3.2), the concrete version is `max(origin tag) + bump`.
The current max tag is `0.3.4`; a `patch` bump lands `0.3.5`, whereas a `minor` bump would consume
`0.4.0` — the version the Vision's roadmap reserves for **Plan 4 (InductiveTraversal)**. Because
3.7 is purely additive (no new optic tier, no breaking change), `patch` is both semantically
honest and preserves the roadmap's plan-label→version alignment.

### D4 — Mechanism chosen by a Phase 0 risk-gate spike

The Plan 3.1 generators (`GADTWitnessGeneration.swift`, `BorrowedWitnessGeneration.swift`) already
emit `~Copyable` case structs and the `~Copyable & ~Escapable` read/write witnesses for the
`.borrowed` path, confining the unsafe pointer surface. The open question is whether the `.none`
generation path can be threaded to emit those same non-copyable case structs for a *shipping
family's* `Signature` without disturbing its `@unchecked Sendable/Hashable/Equatable` splices.
Phase 0 answers this with a one-file compile check before any family work begins. If the
witness-mode route compiles, Phases 1–3 add a mode; if it resists, they hand-author sibling
namespace enums that refine the Plan 3.1 `~Copyable & ~Escapable` bases directly. Either way the
public spelling of the opt-in is fixed in Phase 0 and held across Phases 1–4.

```swift
// Spike sketch — does the .none generator accept a non-copyable emission flag?
@GADT(namespace: NonCopyableProbe.self, operations: KeyPathOperations.self, ownership: .noncopyable)
enum Signature<Root, Next, Value> {
    case leaf(step: KeyPath<Root, Value>, name: String)
    case branch(step: KeyPath<Root, Next>, name: String, tail: Inductive<Next, Value>)
}
// GO  → witness-mode route (add `ownership:`/`noncopyable:` to the generator).
// NO-GO → sibling-namespace route (hand-author NonCopyable* enums).
```

### D5 — Phase 0 outcome: GO (witness-mode), reusing `.borrowed` over a non-copyable operations marker

The Phase 0 probe (`Sources/GADTExamples/NonCopyableProbe.swift`, deleted after the check) resolved
D4 to **GO — witness-mode**, but refined *how*. The literal D4 sketch (`@GADT(..., ownership:
.noncopyable)`) is not probeable as written: `GADTWitnessMode`
(`Sources/InductiveCasePathSyntax/GADTSyntax.swift`) is exactly `{ none, borrowed, copyable }`, and
the macro declarations (`Sources/InductiveKeyPath/Macros.swift`) accept only
`witness:`/`operations:`/`settable:` — there is no `ownership:`/`noncopyable:` argument, and adding
one is unnecessary. The `.borrowed` mode **already emits** the exact artifact Plan 3.7 wants:
`~Copyable` case structs plus the `~Copyable & ~Escapable` borrowed read/write witnesses (proven in
`BorrowedGADTExample.swift`). The only open question was whether that machinery threads through a
*shipping family's* `Signature`. The probe confirmed it does: it generated the shipping
`InductiveKeyPath.Signature<Root, Next, Value>` field shape (`KeyPath<Root, Value>` leaf,
`KeyPath<Root, Next>` branch) in `.borrowed` mode and read a built `~Copyable` chain through
`withBorrowedWitness` (gated *as used*, per the 2026-07-27 learning), building clean with
`-warnings-as-errors` across `GADTExamples` and the full package.

**Fixed decisions carried into Phases 1–4:**

- **Mechanism:** witness-mode, realized by applying the existing `witness: .borrowed` generator to
  each shipping family's `Signature`. No new generator mode, no new macro argument.
- **Operations marker:** each non-copyable sibling needs a *fresh* `~Copyable & ~Escapable`
  operations marker (e.g. `NonCopyableKeyPathAccessing`). The shipping `KeyPathOperations` refines
  `ComponentPathReflecting, Sendable, Hashable, Equatable` — all Copyable-requiring — so it **cannot**
  be reused for a `~Copyable` sibling. This is the single concrete cost the witness-mode route pays,
  and it is small: a per-family marker protocol, not a generator change.
- **Public opt-in spelling (OQ2 resolved):** distinct **`NonCopyable*` sibling namespaces** (e.g.
  `NonCopyableInductiveKeyPath`, `NonCopyableInductiveCasePath`, `NonCopyableInductiveWritableKeyPath`),
  each a caseless namespace enum holding its `@GADT(..., witness: .borrowed)` `Signature`. A
  `noncopyable:` argument on `#inductive`/`@Lens` is **not** adopted: the freestanding `#inductive`
  macros are declared to return `any …Element` existentials that require Copyable/Hashable, so a
  `~Copyable` result cannot flow through them (the same type-directed-re-expansion constraint that
  forced `#inductiveWritable` to be a distinct name — 2026-07-26 learning). The variants are reached
  by naming the sibling namespace's `Leaf`/`Branch` directly, exactly as the `.borrowed` fixtures do.

---

## Phase 0 — Mechanism risk-gate spike

### Goal

Decide, with a one-file compile check, whether the non-copyable variants are produced by extending
the `@GADT` generator (witness-mode) or by hand-authored sibling namespaces, and fix the public
opt-in spelling — recording the decision before any family work.

### Interfaces

- **Consumes:** the Plan 3.1 machinery — `GADTWitnessGeneration.GADTWitnessAssembly`,
  `BorrowedWitnessGeneration` (`makeVTableDecl`, `makeBorrowedDecl`, `makeMutableVTableDecl`,
  `makeMutableBorrowedDecl`, `makeWithMutableBorrowedWitnessExtension`), and the widened bases
  `InductiveElement`, `BorrowedWitnessProviding`, `MutableBorrowedWitnessProviding`.
- **Produces:** a recorded GO/NO-GO decision (witness-mode vs. sibling-namespace), the fixed
  public spelling of the opt-in, and — on GO — the generator flag name; on NO-GO — the sibling
  namespace naming scheme. No shipped API yet.

### Prerequisites

Plan 3.1 Phase 7 (Commit & Tag, `0.3.1`) complete `[x]`.

### Steps

1. Run the worktree pre-flight (`enforce-worktree-branch.sh --preflight --rebase`).
2. Author a single throwaway probe file exercising the witness-mode route on one shipping
   family's `Signature` (read-only `InductiveKeyPath` is the cheapest probe): add a non-copyable
   emission flag to the `@GADT` invocation and confirm the generated `~Copyable` case structs plus
   `withBorrowedWitness` compile against the existing bases.

   ```swift
   // Probe: does the generator accept a non-copyable emission flag for a .none-family Signature?
   @GADT(namespace: NonCopyableProbe.self, operations: KeyPathOperations.self, ownership: .noncopyable)
   enum Signature<Root, Next, Value> {
       case leaf(step: KeyPath<Root, Value>, name: String)
       case branch(step: KeyPath<Root, Next>, name: String, tail: Inductive<Next, Value>)
   }
   ```

3. If the probe compiles (GO): record the generator flag spelling (`ownership: .noncopyable` or
   `noncopyable: true`) and the macro-level opt-in (`@Lens(noncopyable:)` / `#inductive(_,
   noncopyable:)`). If it fails (NO-GO): confirm the sibling-namespace fallback compiles — a
   hand-authored `NonCopyable*` enum refining the Plan 3.1 `~Copyable & ~Escapable` bases — and
   record the namespace naming scheme.
4. Delete the probe file. Record the decision, chosen spelling, and rationale in the Decision Log
   (append D5 if the outcome refines D4) and in `.claude/learnings.md` if a reusable lesson surfaced.
5. Consult `swift-ownership-expert` on any `withUnsafePointer(to: borrowing:)` / `@_lifetime`
   detail the probe surfaced.

### Checklist

- [x] Probe compiled or failed cleanly; result recorded (GO = witness-mode, NO-GO = namespace)
- [x] Public opt-in spelling fixed and recorded for Phases 1–4
- [x] Probe file deleted; no throwaway code left in the tree
- [x] Decision recorded in the Decision Log
- [x] `XcodeRefreshCodeIssuesInFile` clean on the probe before deletion
- [x] Working tree clean after probe removal

---

## Phase 1 — Non-copyable `InductiveKeyPath` variant

### Goal

Deliver the non-copyable read-only lens sibling family — `~Copyable` `Leaf`/`Branch`/`Induction`
with a zero-copy `get` via `withBorrowedWitness`.

### Interfaces

- **Consumes:** the Phase 0 mechanism decision and spelling; `KeyPathOperations`;
  `BorrowedWitnessProviding`; the shipping `InductiveKeyPath.Signature`.
- **Produces:** the non-copyable read-only sibling family (dotted-form `Leaf`/`Branch`/`Induction`/
  `Visitor`/`Match` under the recorded namespace) and its `get(_:)` via the borrowed read witness;
  **and the shared borrowing-comparison protocol `NonCopyableInductivePath`** — a
  `~Copyable & ~Escapable` bound exposing `componentKeyPaths: [String]` through a borrowing getter,
  to which the read-only variant conforms. This is the common bound Phase 4's heterogeneous
  borrowing `~=` quantifies over; Phases 2–3 conform their variants to it as well.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Apply the Phase 0 mechanism to the `InductiveKeyPath.Signature`: generate (witness-mode) or
   hand-author (namespace) the `~Copyable` case structs and `~Copyable & ~Escapable` read witness,
   reusing the Plan 3.1 blueprint. `~Escapable` never lands on a case struct (D6/governing rule).
2. Wire the read path: `withBorrowedWitness { $0.get(root) }` returns the focused `Value` without
   copying the chain.
3. Add the value-semantics residue the variant *can* carry (`Sendable` where it holds for a
   `~Copyable` type); do **not** add `Hashable`/`Equatable` (Non-Goal).
4. Define the shared borrowing-comparison protocol and conform the read-only variant to it:

   ```swift
   // The common bound Phase 4's heterogeneous borrowing `~=` quantifies over.
   protocol NonCopyableInductivePath: ~Copyable & ~Escapable {
       var componentKeyPaths: [String] { borrowing get }
   }
   ```

   It exposes only the `[String]` cut-eliminated normal form via a borrowing getter, so it never
   copies the chain and does **not** re-enter the Copyable erased-carrier walk the D3 split-base
   fallback avoids (line 84). The per-family `~Copyable & ~Escapable` base is unchanged; this
   protocol is an additional, comparison-only refinement.
5. Record every suppressed conformance and new symbol destined for `Evolution.md`/CHANGELOG in
   Phase 6.
6. Re-snapshot the macro expansion (if witness-mode) via `RunAllTests` with `MACRO_TESTING_RECORD`;
   diff each `~Copyable`/`~Escapable` token and confirm it is intentional.

### Checklist

- [x] Non-copyable read-only sibling family exists in dotted form; `get` works via the read witness
- [x] `NonCopyableInductivePath` protocol defined (`~Copyable & ~Escapable`, `componentKeyPaths` borrowing-getter requirement); read-only variant conforms
- [x] Shipping `InductiveKeyPath` family byte-for-byte unchanged (diff clean)
- [x] No `Hashable`/`Equatable`/collection-storage conformance on the variant
- [x] Verified by — a `RunCodeSnippet`/example that builds a `~Copyable` chain and reads a value without copying
- [x] Snapshots re-recorded deliberately; generated tokens reviewed
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 2 — Non-copyable `InductiveCasePath` variant

### Goal

Deliver the non-copyable prism sibling family — `preview`/`review` via the borrowed read witness,
`~Copyable` case chain.

### Interfaces

- **Consumes:** Phase 1's proven pattern; `CasePathOperations`; `BorrowedWitnessProviding`; the
  shipping `InductiveCasePath.Signature`.
- **Produces:** the non-copyable prism sibling family and its `preview`/`review` surface via the
  borrowed read witness; the prism variant conforms to `NonCopyableInductivePath` (Phase 1).

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Apply the Phase 0/1 pattern to `InductiveCasePath.Signature`, emitting the `~Copyable` prism
   sibling.
2. Wire `preview` (partial extraction, `Root → Value?`) and `review` (embed) through the borrowed
   read witness; keep the Kleisli(Maybe) partiality semantics identical to the shipping prism.
3. Confirm prism composition typing rules from prior plans hold for the variant where composition
   is in scope (no widening surprises).
4. Conform the prism variant to `NonCopyableInductivePath` (Phase 1) — the `componentKeyPaths`
   borrowing getter is already present; no new stored state.
5. Re-snapshot and diff as in Phase 1.

### Checklist

- [x] Non-copyable prism sibling exists in dotted form
- [x] Prism variant conforms to `NonCopyableInductivePath`
- [x] Shipping `InductiveCasePath` family byte-for-byte unchanged (diff clean)
- [x] No `Hashable`/`Equatable`/collection-storage conformance on the variant
- [x] Verified by — a `law-verify` prism-law case (`preview`∘`review`, `review`∘`preview`) on the variant
- [x] Snapshots re-recorded deliberately; generated tokens reviewed
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 3 — Non-copyable `InductiveWritableKeyPath` variant

### Goal

Deliver the non-copyable writable lens sibling family — `set`/`modify` through a
`~Copyable & ~Escapable` `MutableBorrowedInduction` obtained inside `withMutableBorrowedWitness`.

### Interfaces

- **Consumes:** Phases 1–2; `WritableKeyPathOperations`; `MutableBorrowedWitnessProviding`; the
  Plan 3.1 mutable-witness generators; the shipping `InductiveWritableKeyPath.Signature`.
- **Produces:** the non-copyable writable lens sibling family with a zero-copy write path; the
  writable variant conforms to `NonCopyableInductivePath` (Phase 1).

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Apply the Phase 0/1 pattern to `InductiveWritableKeyPath.Signature`, emitting the `~Copyable`
   writable sibling.
2. Wire the write path: `withMutableBorrowedWitness(&root) { $0.set(to:) / $0.modify(_:) }` mutates
   through the `~Copyable & ~Escapable` `MutableBorrowedInduction` (SE-0519 `MutableRef`
   semantics). Reuse `makeMutableVTableDecl`/`makeMutableBorrowedDecl`/
   `makeWithMutableBorrowedWitnessExtension` — do not hand-write the unsafe surface.
3. Confirm `set`/`modify` take `inout Root` on the mutable witness path (not on a borrowed
   witness), matching the Plan 3 rationale that a shared read witness cannot hold `inout Root`.
4. Conform the writable variant to `NonCopyableInductivePath` (Phase 1) — completing the shared
   bound across all three variants so Phase 4's heterogeneous borrowing `~=` is total over them.
5. Re-snapshot and diff as in Phase 1.

### Checklist

- [x] Non-copyable writable sibling exists in dotted form
- [x] Writable variant conforms to `NonCopyableInductivePath` (all three variants now share the bound)
- [x] Shipping `InductiveWritableKeyPath` family byte-for-byte unchanged (diff clean)
- [x] Unsafe surface confined to the reused Plan 3.1 generators (no new hand-written pointer code)
- [x] Verified by — a `law-verify` lens-law case (get∘set, set∘get, set∘set) on the variant
- [x] Snapshots re-recorded deliberately; generated tokens reviewed
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — Borrowing path algebra *(gated)*

### Goal

Give the three non-copyable variants borrowing-receiver path comparison over `componentKeyPaths`
(`~=` / prefix ordering), or the named-method fallback if the operator forms do not typecheck
ergonomically.

### Interfaces

- **Consumes:** the three variant families (Phases 1–3), the shared `NonCopyableInductivePath`
  bound they all conform to (defined Phase 1), and their `componentKeyPaths` normal form.
- **Produces:** borrowing-receiver `~=` and prefix/subpath comparison for the variants — or, on the
  gate failing, the methods `borrowingMatches(_:)` / `isBorrowingSubpath(of:)` /
  `isBorrowingSuperpath(of:)`.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Attempt `static func ~=` and the prefix operators over `borrowing` operands, computing over the
   cut-eliminated `componentKeyPaths` `[String]` without copying either chain.

   ```swift
   // Attempt: borrowing-receiver equality over componentKeyPaths. `Self` and the RHS both conform
   // to `NonCopyableInductivePath` (Phase 1), so the comparison is total across the three variants.
   static func ~= (lhs: borrowing Self, rhs: borrowing some NonCopyableInductivePath) -> Bool {
       lhs.componentKeyPaths == rhs.componentKeyPaths
   }
   ```

2. **Gate:** if the operator forms are rejected or ambiguous, do not fight the type-checker —
   provide the equivalent named methods (`borrowingMatches(_:)`, `isBorrowingSubpath(of:)`,
   `isBorrowingSuperpath(of:)`) with identical semantics, and record the downgrade in Open
   Questions OQ1.
3. Ensure the borrowing comparison agrees with the shipping families' `~=` on the same paths (same
   `componentKeyPaths` ⇒ same verdict).

### Checklist

- [x] Borrowing `~=`/prefix operators deliver on the variants, OR the named-method fallback is in place and OQ1 recorded
- [x] No copy of either operand occurs during comparison
- [x] Verified by — a test asserting `borrowingMatches`/`~=` parity against the shipping-family `~=` on identical paths
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 5 — Examples & law verification

### Goal

Add a non-copyable demo to `GADTExamples` and verify the optic laws hold on all three variants.

### Interfaces

- **Consumes:** the three variant families and the Phase 4 algebra.
- **Produces:** a `GADTExamples` demonstration of the non-copyable variants and a green law suite.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Add a non-copyable example alongside `BorrowedGADTExample.swift` in `Sources/GADTExamples`
   showing a `~Copyable` chain for each optic, its zero-copy access, and borrowing comparison.
2. Run `law-verify` on the read-only (getter laws), prism (prism laws), and writable (lens laws)
   variants.
3. Run `vision-consistency-review` on the new families to confirm they match the canonical optic
   design and the "same GADT, new ownership" framing.
4. Confirm the shipping families' law suite is still green (regression contract).

### Checklist

- [x] `GADTExamples` demonstrates all three non-copyable variants (zero-copy access + borrowing comparison)
- [x] `law-verify` green on all three variants (getter/prism/lens laws)
- [x] `vision-consistency-review` passes on the new families
- [x] Shipping-family law suite still green
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 6 — Exports, Docs, CHANGELOG

### Goal

Finalise the public API surface, update documentation, and record the additive change in
`Vision.md`, `Evolution.md`, and the CHANGELOG.

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Audit `Sources/` — add `public` to any variant type/member that belongs in the public API.
2. Add/update DocC comments on all new public symbols, documenting the zero-copy contract and the
   absence of `Hashable`/`Equatable`.
3. Update `Vision.md`: extend the roadmap/optic table to note that each of the three shipped optics
   now has a non-copyable variant (additive; the Copyable families remain the default). Confirm no
   stale type or namespace names. Check the other CLAUDE.md overview-table reference docs
   (`VisionSupplement.md`, `GeneralizedAlgebraicDataTypes.md`) and update them if they describe the
   optic families' ownership; mark N/A if unaffected.
4. Add an `Evolution.md` entry recording the new non-copyable variants as **additive** (no
   construct becomes prohibited; the shipping families are unchanged).
5. Run `/context-review`; resolve all Must-fix items (CLAUDE.md stays ≤ 100 lines; skill
   descriptions WHEN-only, third person, ≤ 500 chars).
6. Remove any stale skill references from CLAUDE.md.
7. Add a CHANGELOG "Added" entry per phase and update the Evolution series progress table.

### Checklist

- [x] All new public symbols have DocC comments (zero-copy contract + no-Hashable noted)
- [x] `Vision.md` reflects the non-copyable variants (no stale names)
- [x] CLAUDE.md overview-table reference docs (`VisionSupplement.md`, `GeneralizedAlgebraicDataTypes.md`) reflect the non-copyable variants, or are confirmed unaffected (N/A)
- [x] `Evolution.md` records the additive change
- [x] No new skills introduced (skill-creator N/A); CLAUDE.md unchanged except stale-reference pruning
- [x] `/context-review` run; all Must-fix items resolved
- [x] Stale skill references removed from CLAUDE.md
- [x] CHANGELOG "Added" entries for all phases; Evolution table updated
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 7 — Commit & Tag

### Goal

Create the release commit and the land-time patch tag (computed from origin's max tag + patch).

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree is clean.
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan 3.7 · Phase 7 — Commit & Tag

   Add non-copyable sibling families for the three shipping optics
   (InductiveKeyPath, InductiveWritableKeyPath, InductiveCasePath):
   ~Copyable case chains with zero-copy borrowed read/write witnesses and
   borrowing path comparison. The Copyable shipping families are unchanged.

   Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>
   ```

4. Land via `gh-pr-merge`/`land-branch`; the concrete patch version is computed at land from the
   declared `Release: patch` header against origin's current max tag (Plan 3.2). Do **not**
   hand-tag a `0.N.0` on the worktree branch.

### Checklist

- [x] Working tree clean
- [x] Commit created with correct message format
- [ ] PR landed on master via `gh-pr-merge`; patch tag applied on the master merge commit
- [ ] `plans/INDEX.md` row updated to the concrete version by `plan-archive complete`

---

## Open Questions

- **OQ1 — Borrowing operator ergonomics.** Whether `~=` / prefix operators typecheck over
  `borrowing` operands on a `~Copyable` optic, or whether the variants must expose named methods
  (`borrowingMatches(_:)`, `isBorrowingSubpath(of:)`) instead — **resolved in Phase 4: operator forms
  hold.** `static func ~=` / `>=~` / `<=~` / `>~` / `<~` over `lhs: borrowing Self` and a
  `borrowing some NonCopyableInductivePath & ~Copyable & ~Escapable` RHS typecheck and build clean
  under `-warnings-as-errors`; the named methods (`borrowingMatches(_:)` /
  `isBorrowingSubpath(of:)` / `isBorrowingSuperpath(of:)`) ship alongside as the semantic core the
  operators forward to, so no downgrade was needed.
- **OQ2 — Public opt-in spelling.** The exact user-facing spelling of the non-copyable opt-in
  (`@Lens(noncopyable:)` / `#inductive(_, noncopyable:)` / distinct `NonCopyable*` namespaces)
  depends on the Phase 0 mechanism outcome — fixed in Phase 0 and held across Phases 1–4.
- **OQ3 — Future default flip.** Whether a still-later plan should make the non-copyable variant
  the default (and demote the Copyable family to an opt-in) is out of scope here; 3.7 only adds the
  siblings.

---

## Implementation History

- `24c9b8d` Plan 3.7 — register reviewed plan (plan-review passed)
- `560b30e` plans/INDEX.md: fix malformed Plan 3.7 row after rebase resolution
