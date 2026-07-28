# Plan (queued/unnumbered draft) — @BorrowedWitness Remaining Upgrades

> **Status:** DRAFT — queued, not yet scheduled. `PlanBorrowedWitnessUpgrades-DRAFT.md` is **not**
> a numbered plan; it claims no Dewey label and no version. The user assigns a `PlanN.md` label (via `/plan-create`)
> when scheduling it, at which point this draft's phases are transcribed into the numbered plan.
> **Release (proposed):** minor (assigned for real at land, per Plan 3.2 land-time versioning).
> **Origin:** reclassified from `BorrowedWitnessFeatures.md` (Plan 3.6, Phase 4, Decision D3).
> The original document was a roadmap-in-disguise — a coverage table, a per-feature upgrade plan,
> and an explicit implementation order — not a reference doc, so its open items live here as a
> queued plan instead.

---

## Overview

`@BorrowedWitness` (see the wiki-migrated `GADTImplementationNotes`, Plan 3.6 Phase 5, for
design rationale) reached near-complete Swift-protocol-feature coverage through Plan 2.10
(`0.2.10`) and Plan 3.1 (`0.3.1`). The former coverage/upgrade document
(`BorrowedWitnessFeatures.md`) recorded every protocol feature and whether the macro handled it.
By `0.3.1` all catalogued sections (§0.1–§10, features 1–11) are **implemented** except one item
deferred **by design**, plus a small number of *long-term* extensions the original document
explicitly marked "not planned here."

This queued draft captures only the genuinely-open items so they are not lost when the roadmap
document is retired. Everything already shipped is out of scope; this draft does **not**
re-implement or re-verify landed behavior.

### Shipped (out of scope — for context only)

Implemented and released; **not** revisited by this draft:

- §0.1–§0.2 `~Escapable` on `BorrowedP` / all witness structs — Plan 2.10.
- §0.3 `MutableBorrowedP` + `withMutableBorrowedWitness` (SE-0519) — Plan 2.10.
- §0.5 `BorrowedWitnessProviding` / `MutableBorrowedWitnessProviding` base `~Copyable & ~Escapable`;
  `borrowing self` / `&self` pin; `nonmutating set` setter slots — Plan 3.1 (`0.3.1`).
- §1 non-generic function requirements; §2 subscripts (get / get-set); §6 associatedtype
  constraints; §7 associatedtype defaults; §8 protocol `where` clause; §9 mutable-property note +
  full mutable borrowed witness; §10 `throws` on functions — Plan 2.10.
- Diagnostics: §3 `init` (error), §4 static var (note), §5 inheritance (note) — Plan 2.10.

### Open items (the scope of this draft)

| # | Item | Origin section | Current state |
|---|---|---|---|
| O1 | `async` function / property requirement support | §10 (`async`) | Deferred by design — the macro emits an **error** diagnostic because `withBorrowedWitness` is synchronous. Reopening this means an async entry-point variant, not just a slot type change. |
| O2 | Full `init`-requirement support via a metatype factory closure | §3 (long-term) | Only an error diagnostic ships today; full factory-closure forwarding was flagged "possible in a future revision but not planned." |
| O3 | Full static/class-requirement support via a `StaticVTable` companion | §4 (long-term) | Only a skip-note ships today; a parallel `StaticPropertyRequirement` list with `() -> T` slots was flagged as future work. |
| O4 | Type-checker-backed inheritance resolution (compiler plugin) | §5 (Option B) | Only a diagnostic-guidance note ships today; full resolution via a `CompilerPlugin` + `BuildToolPlugin` was flagged "architecturally different and not planned." |

---

## Non-Goals

- Does **not** revisit any shipped feature (§0.1–§0.2, §0.3, §0.5, §1, §2, §6–§9, §10-`throws`,
  and the §3/§4/§5 diagnostics) — all landed in `0.2.10` / `0.3.1`.
- Does **not** change the synchronous contract of `withBorrowedWitness`; O1 introduces a
  *separate* async entry point rather than making the existing one async.
- Does **not** commit to O2–O4 (`init` factory, full static support, compiler-plugin inheritance)
  without the user first confirming they are worth the added surface — each was explicitly "not
  planned" in the original document. They are recorded here so they are not lost, not scheduled.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| An async entry point (O1) forks the API and complicates the synchronous path | Med | Add `withAsyncBorrowedWitness` as an additive, opt-in peer; keep the synchronous path untouched; scope O1 as its own phase gated by an explicit user go-ahead. |
| O2–O4 add macro surface with little demand | Med | Keep each behind its own phase; do not implement until a concrete conformer needs it. |
| Rationale for these items is lost once `BorrowedWitnessFeatures.md` is a stub | Low | The full analysis is preserved: the roadmap prose is captured here, and `GADTImplementationNotes` (design rationale) is migrated to the wiki (Plan 3.6 Phase 5). |

---

## Phases at a Glance (proposed — renumber on scheduling)

| # | Title | Delivers |
|---|---|---|
| 1 | `async` requirement support (O1) | `withAsyncBorrowedWitness` entry point + async vtable slots; the synchronous path unchanged |
| 2 | `init`-requirement factory forwarding (O2) *(optional)* | Metatype factory-closure vtable slot; upgrades today's error diagnostic |
| 3 | Full static-requirement support (O3) *(optional)* | `StaticVTable` companion / `StaticPropertyRequirement` list with `() -> T` slots |
| 4 | Compiler-plugin inheritance resolution (O4) *(optional)* | Type-checker-backed collection of inherited protocol requirements |
| N-1 | Exports, Docs, CHANGELOG | Public API, DocC, `Vision.md` corrections, CHANGELOG |
| N | Commit & Tag | Land-time-computed release tag |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Async support is an additive entry point, not a mutation of the existing one | `withBorrowedWitness` is synchronous by design; callers depend on that | (a) make `withBorrowedWitness` async; (b) add `withAsyncBorrowedWitness` | Add a peer async entry point; leave the synchronous contract intact |

### D1 — Async support is additive

The original §10 recommendation flagged `async` requirements with an **error** because making
`withBorrowedWitness` itself `async` "would change the API contract." This draft keeps that
contract: O1 introduces a separate `withAsyncBorrowedWitness` entry point (and `async` vtable
slots reachable only through it), so existing synchronous call sites are byte-for-byte unaffected.

```swift
// Proposed additive async peer — the synchronous withBorrowedWitness is unchanged.
extension P {
    func withAsyncBorrowedWitness<R>(
        _ body: (borrowing BorrowedP<Root, Value>) async -> R
    ) async -> R { /* ... */ }
}
```

---

## Open Questions

- **OQ1 — Schedule O2–O4 at all?** Each was "not planned" in the source document. Confirm with the
  user whether any concrete conformer needs `init` factory forwarding, full static support, or
  compiler-plugin inheritance resolution before assigning a numbered plan.
- **OQ2 — Dewey label.** This draft is unnumbered. The user assigns the `PlanN.md` label when
  scheduling; the phases above are then renumbered into the numbered plan.
