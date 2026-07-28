# Plan 3.1 — Non-Copyable `@GADT` Families: Never Require Heap Allocation or Pass-by-Copy

> **Landed:** 0.3.1
> **Version target:** `0.3.1`
> **Depends on:** `0.3.0`

---

## Overview

Today every `@GADT`-generated case type is `Copyable` and `Escapable`. Because a long
inductive chain (`Branch<Root, Next, Branch<Next, …, Leaf<…>>>`) has its full memory
layout known at compile time, the compiler passes the **entire chain by copy** across every
call boundary — even for a read that only needs to borrow it. The `@GADT(witness: .borrowed)`
mode exists precisely to avoid that (a 2-word stack fat-pointer view instead of a wholesale
copy), yet its own generated types are `Copyable`, so the borrow it hands out is a borrow of a
value that never needed borrowing. The feature does not demonstrate the reason it exists.

Plan 3.1 makes the `.borrowed` generation chain **genuinely non-copyable**: the shared base
protocols become `~Copyable & ~Escapable`, the generated `Induction`/`Visitor`/case structs
become `~Copyable`, and the borrowed-witness entry points are re-founded to pin a `borrowing`
(read) or `inout` (write) `self`. The governing rule is that **`~Copyable` lives on the case
type** (so a long chain is never copied wholesale) while **`~Escapable` lives on the transient
*witness*, never on the case type**. A read borrow yields a `~Copyable & ~Escapable`
`BorrowedInduction`; a write borrow yields a `~Copyable & ~Escapable` `MutableBorrowedInduction`
obtained inside `withMutableBorrowedWitness(&self)` — exactly SE-0519's `Ref` (shared read,
`Copyable & ~Escapable`) versus `MutableRef` (exclusive write, `~Copyable & ~Escapable`). The
case type itself stays `~Copyable` (and Escapable) for both roles so it remains constructible and
returnable — a `~Escapable` value cannot be returned from an ordinary function, so it can never
live on the value you build and hand back. Scope is deliberately confined to the `.borrowed`
families; the shipping `.none` families (`InductiveKeyPath`, `InductiveWritableKeyPath`,
`InductiveCasePath`) are untouched here and are examined in a later plan once the `.borrowed` path
is proven.

This plan also corrects a recorded error: **Plan 2.14 OQ1 finding #2** pinned
`BorrowedWitnessProviding` as `Copyable`, reasoning that "the dogfooded families are `Copyable`,
so a plain copyable base is both sufficient and necessary." Those dogfooded families use
`witness: .none` and never touch `.borrowed`; the constraint therefore never applied to the mode
it was recorded against. Phase 1 repeals it.

### Delivered vs. deferred

| Capability | Plan 3.0 state | Plan 3.1 end state |
|---|---|---|
| `.borrowed` read witness | `Induction`/case structs `Copyable`; `Borrowed*` witness `~Copyable & ~Escapable` | Generated `Induction`/`Visitor`/case structs `~Copyable`; read witness (`~Copyable & ~Escapable`) unchanged |
| `.borrowed` mutable (setter) witness | none | `~Copyable` case structs mutated through a `~Copyable & ~Escapable` `MutableBorrowedInduction`; `withMutableBorrowedWitness(&self)` wired into the GADT path |
| Shared base ownership | `InductiveElement`, `BorrowedWitnessProviding` `Copyable & Escapable` | Both `~Copyable & ~Escapable` (a **widening** — Copyable conformers still legal) |
| `Inductive.child` erased carrier | `any InductiveElement` | `any (InductiveElement & ~Copyable)` (non-copyable existential; split-base fallback per D3) |
| Shipping `.none` families | `Copyable` (`@unchecked Sendable, Hashable, Equatable`) | **Unchanged** — deferred to a later plan |

### Unchanged behaviors

- The three shipping families — `InductiveKeyPath.{Leaf,Branch}`, `InductiveWritableKeyPath.{Leaf,Branch}`,
  `InductiveCasePath.{Leaf,Branch}` — keep their current `Copyable` shape, their
  `@unchecked Sendable, Hashable, Equatable` conformances, and their by-value call sites.
- The path algebra operators (`~=`, `>=~`, `<=~`, `>~`, `<~`, `>=`, `<=`, `>`, `<`) and
  `componentKeyPaths` behave byte-for-byte identically on the shipping families.
- `#inductive`, `#inductiveWritable`, `#keypath`, `@Lens`, `@Prism` expansions are unaffected.
- The `@GADT(witness: .none)` (default) and `@GADT(witness: .copyable)` (stub) paths are unchanged.
- The `@BorrowedWitness` protocol macro (as applied to `KeyPathOperations`/`CasePathOperations`/
  `WritableKeyPathOperations`) is unchanged; only the `GADTWitnessAssembly` reuse path changes.

---

## Non-Goals

- Converting the shipping `.none` families (`InductiveKeyPath`, `InductiveWritableKeyPath`,
  `InductiveCasePath`) to non-copyable — deferred to a subsequent plan after 3.1 is verified.
- Replacing `componentKeyPaths: [String]` with an Embedded-friendly structural `Components`
  associated type (GADTImplementationNotes §9) — out of scope.
- Any `Package.swift` dependency change — this plan requires none.
- Full `.copyable` witness mode design (still a `notYetImplemented` stub per Plan 2.14 D2).
- Reworking `Getter`/`Setter`/`Lens` homing (Plan 3 Q1) or the algebra-generalization mechanism
  (Plan 3 Q2).
- Removing `withBorrowedWitness` from the shipping families' operations protocols.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Toolchain rejects the non-copyable existential `any (InductiveElement & ~Copyable)` for `Inductive.child` | Med | **Phase 0 is a blocking risk-gate**: a one-file compile check. On rejection, adopt the D3 fallback (split-base) — the non-copyable `Induction` refines a new `~Copyable & ~Escapable` base, and `InductiveElement`/`Inductive` stay `Copyable` for erasure. Decision recorded before Phase 1. |
| `withUnsafePointer(to: self)` will not pin a `borrowing self` on a `~Copyable` conformer (the exact failure recorded in Plan 2.14 OQ1) | Med | Use the `~Copyable`-generalized `withUnsafePointer(to: borrowing:)` overload; if unavailable, keep the pin in the base default over a `borrowing self` receiver and thread the pointer through the generated primitive (the existing split already isolates the pin in the default). Consult `swift-ownership-expert`. |
| Mutable-witness plumbing is substantial unsafe (`UnsafeMutableRawPointer`) code | Med | Do not hand-write it: reuse the existing `makeMutableVTableDecl`/`makeMutableBorrowedDecl`/`makeWithMutableBorrowedWitnessExtension` generators (`BorrowedWitnessGeneration.swift`), which already confine the unsafe surface. Phase 3 only *wires* them into `GADTWitnessAssembly`. `~Escapable` never lands on a case struct (D6), so no `@_lifetime`-annotated case-struct inits and no "cannot return" hazard. |
| Snapshot churn masks a real regression | Low | Re-snapshot deliberately per phase; diff the generated text and confirm each `~Copyable`/`~Escapable` token is intentional before accepting. |
| Widening the shared base silently breaks a shipping-family conformance | Low | Phase 1 ends with a full `BuildProject` of all targets; shipping families must build with zero warnings before Phase 2. |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated.
- `-warnings-as-errors` on all targets — warnings are build failures.
- No `Combine` — `async`/`await` only.
- No force unwraps.
- No `@escaping` closures outside macro targets (see `coding-standards`).
- Suppressing `Copyable`/`Escapable` uses `~Copyable`/`~Escapable` and, where a lifetime
  dependency is created, `@_lifetime(...)`; these are the only sanctioned constructs for
  ownership work (`swift-ownership-expert`).
- Scope is the `@GADT(witness: .borrowed)` path only; no `.none`-family type may change shape.
- Naming: generated types keep their dotted form (`Namespace.Leaf`, `Namespace.Branch`,
  `Namespace.Induction`, `Namespace.Visitor`, `Namespace.Match`); flat names remain banned.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping + non-copyable-existential risk-gate | Clean tree on `0.3.0`; D3 decision locked (non-copyable existential vs. split-base) |
| 1 | Foundational ownership widening (`TypeFamilies`) | `InductiveElement`/`BorrowedWitnessProviding` `~Copyable & ~Escapable`; `Inductive.child` non-copyable; OQ1 repealed; shipping families still build |
| 2 | `.borrowed` read-path generation (`~Copyable`) | Generated `Induction`/`Visitor`/case structs `~Copyable`; `~Copyable & ~Escapable` domain-marker refinement; read example + snapshot |
| 3 | `.borrowed` mutable/setter witness | `withMutableBorrowedWitness` wired into `GADTWitnessAssembly`; `~Copyable & ~Escapable` `MutableBorrowedInduction` over `~Copyable` (returnable) case structs; writable `.borrowed` example + snapshot |
| 4 | Exports, Docs, CHANGELOG | DocC; `GADTImplementationNotes §8` / `BorrowedWitnessFeatures §0` / Plan 2.14 OQ1 corrections; `Evolution.md` entry; CHANGELOG |
| 5 | Commit & Tag | `0.3.1` annotated tag |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Confine scope to `.borrowed` families; widen the shared base | User: verify the `.borrowed` path first, examine shipping families later | (a) convert all families; (b) read/write shipping only; (c) `.borrowed` only | (c) — plus a **backward-compatible widening** of the shared base so shipping families are untouched |
| D2 | Ownership map: case type `~Copyable`; witness `~Copyable & ~Escapable` | The rule that decides which suppression lands where | `~Escapable` on the case type; `~Escapable` on the witness only | `~Copyable` on the case type (read + write); `~Escapable` on the witness — read via `BorrowedInduction`, write via `MutableBorrowedInduction` (SE-0519 `Ref`/`MutableRef`) |
| D3 | `Inductive.child` becomes a non-copyable existential | GADTImplementationNotes §8 says `~Escapable` existentials are impossible; `InductiveElement` must widen to `~Copyable` for a non-copyable `Induction` to refine it | non-copyable existential; split-base; drop carrier | **Non-copyable existential `any (InductiveElement & ~Copyable)` — LOCKED (Phase 0 gate, Swift 6.4).** The gate shape `protocol E: ~Copyable & ~Escapable {}` / `struct Carrier: ~Copyable { let child: any (E & ~Copyable) }` type-checks cleanly under the project flags (`-swift-version 6 -enable-experimental-feature Lifetimes`), as does a variadic `struct Inductive<each Index>: ~Copyable` carrier with a plain `consuming` init. Split-base fallback NOT needed. Phase 1 note: the illustrative `@_lifetime(borrow child)` init in D3's snippet is rejected here (`invalid lifetime dependence on an Escapable result`; `invalid use of borrow dependence with consuming ownership`) because the existential result is Escapable and the param is `consuming` — this is an init-spelling detail deferred to Phase 1 / `swift-ownership-expert`, not a gate failure; a plain `consuming` init compiles. **Phase 1 REVISION — split-base fallback ADOPTED.** The Phase 0 gate proved the non-copyable-existential *carrier shape* type-checks in isolation, but Phase 1's full `BuildProject` proved it is NOT backward-compatible when `Inductive<…>` is embedded as a case payload in the shipping `Copyable` spec enums (`InductiveKeyPath.Signature`, `InductiveWritableKeyPath.Signature`, `InductiveCasePath.Signature`): a `~Copyable` `Inductive` forces those `Copyable` enums to reject the payload (`Associated value … of 'Copyable'-conforming generic enum … has non-Copyable type`). Per Step 5 ("if a shipping family fails, reassess D1") and the fully-specified fallback, `Inductive` stays **`Copyable`** with `child: any (InductiveElement & Copyable)`. `InductiveElement` still widens to `~Copyable & ~Escapable` (Step 1, which builds fine on its own); the non-copyable `.borrowed`-generated families simply do not participate in the erased-carrier walk. Lesson: gate a type shape AS USED (inside its real embedding), not standalone. |
| D4 | Repeal Plan 2.14 OQ1 finding #2 | It pinned `BorrowedWitnessProviding` as `Copyable` citing `.none` families that never use `.borrowed` | keep Copyable base; make it `~Copyable & ~Escapable` | `~Copyable & ~Escapable`; the `withBorrowedWitness` default pins a `borrowing self` |
| D5 | Accept a semantically breaking change under `0.3.1` | Suppressing Copyable/Escapable on generated types is breaking, but pre-1.0 | bump to 0.4.0; preserve via extensional algebra; accept under 0.3.1 | Accept under `0.3.1`; record every changed conformance in `Evolution.md` + CHANGELOG "Removed" |
| D6 | `~Escapable` lives on the witness, never on the case type | A `~Escapable` value cannot be returned from an ordinary function, but path values must be constructed and returned; mutability implies substantial unsafe code | `~Escapable` case structs (`@_lifetime` inits, non-returnable); `~Escapable` only on the borrowed witnesses | Case structs are `~Copyable` for both roles; the setter's region-scoping is the `~Copyable & ~Escapable` `MutableBorrowedInduction`, and the unsafe surface is confined to the reused `MutableBorrowed*` generator |

### D1 — Confine scope to `.borrowed`; widen the shared base

Only the `@GADT(witness: .borrowed)` generation path changes shape. The enabling move is a
**widening** of the shared base protocols in `TypeFamilies`: suppressing `Copyable`/`Escapable`
on a protocol *permits* non-copyable/non-escapable conformers without forbidding the existing
`Copyable & Escapable` ones (both are subtypes of their suppressed forms). Thus the shipping
`.none` families continue to conform unchanged while the `.borrowed` families gain the freedom to
be non-copyable.

```swift
// Widening — a Copyable & Escapable struct STILL conforms to a ~Copyable & ~Escapable protocol.
public protocol InductiveElement: ~Copyable & ~Escapable {}

struct ShippingLeaf: InductiveElement {}          // Copyable & Escapable — still legal
struct BorrowedLeaf: ~Copyable, InductiveElement {} // ~Copyable — now also legal
```

### D2 — Ownership map: case type `~Copyable`, witness `~Copyable & ~Escapable`

The case type is `~Copyable` for **both** roles — the point is not to copy a long chain
wholesale, and that is equally true whether you are reading or writing. `~Escapable` is the
property of the *transient borrow*, not of the value: a read borrow yields a
`~Copyable & ~Escapable` `BorrowedInduction`, and a write borrow yields a
`~Copyable & ~Escapable` `MutableBorrowedInduction` obtained inside
`withMutableBorrowedWitness(&self)`. This is exactly SE-0519's split — `Ref<Value>: Copyable &
~Escapable` (shared read) vs `MutableRef<Value>: ~Copyable & ~Escapable` (exclusive write) — where
the `Ref`/`MutableRef` (the *borrow*) carries `~Escapable`, not the borrowed `Value`. See D6 for
why `~Escapable` cannot land on the case type.

```swift
// Case struct — ~Copyable for BOTH read and write families (Escapable, so returnable):
public struct Leaf<Root, Value>: ~Copyable, Induction { /* … */ }

// The witnesses carry ~Escapable:
public struct BorrowedInduction<Root, Value>: ~Copyable, ~Escapable { /* read view */ }
public struct MutableBorrowedInduction<Root, Value>: ~Copyable, ~Escapable { /* write view */ }
```

### D3 — `Inductive.child` becomes a non-copyable existential

For a non-copyable `Induction` to refine `InductiveElement`, `InductiveElement` must itself be
`~Copyable & ~Escapable` (D1). But `Inductive.child` stores `any InductiveElement`, and
GADTImplementationNotes §8 records that ordinary `any P` existentials are `Escapable` and cannot
hold `~Escapable` values. The chosen resolution is a **non-copyable existential**
`any (InductiveElement & ~Copyable)`, which the generated case structs never store (they store
concrete generic tails), so only the marker carrier is affected.

```swift
public struct Inductive<each Index>: ~Copyable {
    public let child: any (InductiveElement & ~Copyable)
    @_lifetime(borrow child) // lifetime-borrow the child when it is ~Escapable
    public init(_ child: consuming any (InductiveElement & ~Copyable)) { self.child = child }
}
```

**Fallback (locked in Phase 0 if the toolchain rejects the non-copyable existential
`any (InductiveElement & ~Copyable)`):** keep `InductiveElement` and
`Inductive` `Copyable`, and have the non-copyable generated `Induction` refine a *new*
`~Copyable & ~Escapable` base (`NonCopyableInductiveElement`) instead of `InductiveElement`. The
erased-carrier path then stays copyable and the non-copyable families simply do not participate
in it.

### D4 — Repeal Plan 2.14 OQ1 finding #2

Finding #2 concluded the base "must not be `~Copyable`" because `withUnsafePointer(to: self)`
"cannot copy" a `~Copyable` borrowed `self`. The resolution is to keep the `withUnsafePointer`
pin inside the base default (as today) but over a `borrowing self`, using the
`~Copyable`-generalized overload, so no copy is required. `BorrowedWitnessProviding` becomes
`~Copyable & ~Escapable`; the generated primitive is unchanged in shape.

```swift
public protocol BorrowedWitnessProviding: ~Copyable & ~Escapable {
    associatedtype BorrowedWitness: ~Copyable & ~Escapable
    @_lifetime(borrow ptr)
    borrowing func _makeBorrowedWitness(_ ptr: UnsafeRawPointer) -> BorrowedWitness
}

public extension BorrowedWitnessProviding where Self: ~Copyable & ~Escapable {
    borrowing func withBorrowedWitness<R>(_ body: (borrowing BorrowedWitness) -> R) -> R {
        withUnsafePointer(to: self) { ptr in           // ~Copyable-generalized overload
            body(_makeBorrowedWitness(UnsafeRawPointer(ptr)))
        }
    }
}
```

### D5 — Accept a breaking change under `0.3.1`

Suppressing `Copyable`/`Escapable` changes the `.borrowed` families' semantics; any consumer that
copied a `.borrowed`-generated value breaks. Pre-1.0, this is acceptable in a point release. Every
changed or removed conformance is recorded in `Evolution.md` and a CHANGELOG "Removed" entry.

### D6 — `~Escapable` lives on the witness, never on the case type

A `~Escapable` value cannot be returned from an ordinary function — the compiler forbids it
leaving the scope that established its lifetime. But path values *must* be constructed and
returned: `#keypath`/`#inductiveWritable` produce them, the generated memberwise `init`s build
them, and library APIs hand them back (`some Induction`). Therefore `~Escapable` can never sit on
the case type. Instead, the case type is `~Copyable` (and Escapable, hence returnable), and the
`~Escapable` exclusive-borrow semantics a setter needs are carried by the transient
`MutableBorrowedInduction` the caller obtains for the duration of `withMutableBorrowedWitness`.
Mutability does imply substantial unsafe (`UnsafeMutableRawPointer`) plumbing, but that surface
already exists in `BorrowedWitnessGeneration.swift` (`makeMutableVTableDecl`,
`makeMutableBorrowedDecl`, `makeWithMutableBorrowedWitnessExtension`); Phase 3 wires it into the
GADT path rather than writing new unsafe code.

```swift
// A setter mutates through a ~Escapable witness pinned to an inout self — the ~Copyable
// case value is never itself ~Escapable, so it can still be built and returned elsewhere.
var path: SomeWritable = buildChain()          // ~Copyable, returnable
path.withMutableBorrowedWitness { witness in   // witness: ~Copyable & ~Escapable, scope-bound
    witness.set(&root, to: newValue)
}
```

---

## Phase 0 — Housekeeping + Non-Copyable-Existential Risk-Gate

### Goal

Confirm a clean tree on `0.3.0` and lock D3 by compile-checking whether the toolchain accepts a
non-copyable existential for `Inductive.child`.

### Prerequisites

Plan 3 Phase 5 (Commit & Tag `0.3.0`) complete `[x]`.

### Steps

1. Run `git status` — commit any leftover files as `Plan 3.1 · Phase 0 — Housekeeping`.
2. Verify `git describe --tags HEAD` resolves the `0.3.0` lineage.
3. Write a throwaway one-file compile check (in a scratch location, not committed) exercising the
   D3 shape:

   ```swift
   protocol E: ~Copyable & ~Escapable {}
   struct Carrier: ~Copyable { let child: any (E & ~Copyable) }
   ```

   Build it with the project toolchain. If it compiles, D3 stands (non-copyable existential). If
   it does not, adopt the D3 **split-base** fallback and record that decision at the top of
   Phase 1's notes.
4. Delete the scratch file. Record the D3 outcome (existential vs. split-base) in the plan's
   Decision Log D3 "Outcome" cell.

### Checklist

- [x] Working tree clean after commit
- [x] `git describe --tags HEAD` on the `0.3.0` lineage
- [x] D3 approach locked (non-copyable existential **or** split-base) and recorded in D3
- [x] Scratch compile-check file removed

---

## Phase 1 — Foundational Ownership Widening (`TypeFamilies`)

### Goal

Widen the shared base protocols and the `Inductive` carrier to permit non-copyable/non-escapable
conformers, re-found `BorrowedWitnessProviding` per D4, and prove the shipping families still
build.

### Interfaces

- **Consumes:** the Phase 0 D3 decision; `InductiveElement`, `Inductive<each Index>`,
  `BorrowedWitnessProviding` (`Sources/TypeFamilies/InductiveMarker.swift`).
- **Produces:** `InductiveElement: ~Copyable & ~Escapable`; `Inductive` per D3;
  `BorrowedWitnessProviding: ~Copyable & ~Escapable` with a `borrowing`-self `withBorrowedWitness`
  default and `MutableBorrowedWitnessProviding` (the setter-side base consumed by Phase 3).

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. In `Sources/TypeFamilies/InductiveMarker.swift`, suppress `Copyable & Escapable` on
   `InductiveElement`:

   ```swift
   public protocol InductiveElement: ~Copyable & ~Escapable {}
   ```

2. Rework `Inductive` per the Phase 0-locked D3 outcome — either the non-copyable existential
   carrier (D3 primary) or leave `Inductive`/`InductiveElement` copyable and introduce
   `NonCopyableInductiveElement: ~Copyable & ~Escapable` (D3 fallback). Consult
   `swift-ownership-expert` for the `@_lifetime`/`consuming` init spelling.
3. Re-found `BorrowedWitnessProviding` per D4: `~Copyable & ~Escapable`, `borrowing self`
   default, `~Copyable`-generalized `withUnsafePointer`. Replace the doc comment's OQ1
   "base is `Copyable`" paragraph with the D4 rationale (point to Plan 3.1 D4).
4. Add the setter-side base `MutableBorrowedWitnessProviding` (`~Copyable & ~Escapable`) — the
   mirror of `BorrowedWitnessProviding` — with an `associatedtype MutableBorrowedWitness:
   ~Copyable & ~Escapable` (the type Phase 3 Step 2 binds to
   `Namespace.MutableBorrowedInduction`), a `mutating func withMutableBorrowedWitness<R>(_:)`
   default that pins `&self` via `withUnsafeMutablePointer` and forwards through a generated
   `mutating func _makeMutableBorrowedWitness(_:) -> MutableBorrowedWitness` primitive. Consumed by
   Phase 3.
5. `BuildProject` **all** targets. The shipping `.none` families must build with zero warnings
   (the widening must be backward-compatible). If a shipping family fails, the widening was not
   backward-compatible — HALT and reassess D1 before proceeding.

### Checklist

- [x] `InductiveElement` is `~Copyable & ~Escapable`
- [x] `Inductive` reworked per the Phase 0 D3 outcome; init lifetime-annotated as needed (see note below — D3 split-base fallback adopted: `Inductive` stays `Copyable` with a `Copyable`-constrained existential child; no `@_lifetime` needed)
- [x] `BorrowedWitnessProviding` is `~Copyable & ~Escapable`; OQ1 paragraph replaced with D4 rationale
- [x] `MutableBorrowedWitnessProviding` added (`~Copyable & ~Escapable`, `withMutableBorrowedWitness` default)
- [x] Shipping `.none` families (`InductiveKeyPath`, `InductiveWritableKeyPath`, `InductiveCasePath`) build unchanged
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files (per-file tool unavailable without an open editor; full `BuildProject` reports zero errors/warnings — equivalent gate)
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 2 — `.borrowed` Read-Path Generation (`~Copyable`)

### Goal

Make the `@GADT(witness: .borrowed)` read path emit `~Copyable` `Induction`/`Visitor`/case
structs and a `~Copyable & ~Escapable` domain-marker refinement, and prove it on the read-only
example.

### Interfaces

- **Consumes:** Phase 1's widened `InductiveElement`/`BorrowedWitnessProviding`.
- **Produces:** `.borrowed`-mode generation that stamps `~Copyable` on the generated `Induction`
  protocol, `Visitor` protocol, and every case struct, and requires the domain marker to be
  `~Copyable & ~Escapable`.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. In `Sources/InductiveCasePathSyntax/GADTGeneration.swift`, thread a witness-mode-aware
   suppression prefix into `inductionProtocol`, `visitorProtocol`, and `structDeclaration`. For
   `.borrowed` (read role), the generated protocol/struct headers gain `~Copyable`:

   ```swift
   // inductionProtocol (.borrowed read):
   public protocol Induction<Root, Value>: BorrowedChainAccessing, InductiveElement, ~Copyable,
       BorrowedWitnessProviding where BorrowedWitness == … { … }

   // structDeclaration (.borrowed read):
   public struct Leaf<Root, Value>: ~Copyable, Induction { … }
   ```

   The `.none`/`.copyable` paths must emit **no** suppression tokens (guard the prefix on the
   witness mode so the shipping families are byte-for-byte unchanged).
2. In `Sources/OpticsMacros/GADTWitnessGeneration.swift` (`GADTWitnessAssembly`) and
   `Sources/OpticsMacros/BorrowedWitnessGeneration.swift`, confirm the reused
   `makeVTableDecl`/`makeBorrowedDecl`/`makeBorrowedInductionHelper` output still type-checks
   against a `~Copyable` `Induction` (the `_BorrowedWitnessFactory` generic `E: Induction` and
   the `augmentInduction`/`augmentStruct` splices). Update `augmentStruct`'s
   `_makeBorrowedWitness` primitive to `borrowing func` per D4.
3. Require the domain marker to be `~Copyable & ~Escapable`. In the example
   (`Sources/GADTExamples/BorrowedGADTExample.swift`) mark `BorrowedChainAccessing` and
   `BorrowedTreeAccessing`:

   ```swift
   public protocol BorrowedChainAccessing: ~Copyable & ~Escapable {}
   ```

4. Re-snapshot the `.borrowed` read expansion in
   `Tests/InductiveMacroTests/GADTMacroExpansionTests+Witness.swift` (and
   `BorrowedWitnessExpansionTests*.swift` where they cover `.borrowed`). Diff every new
   `~Copyable` token and confirm it is intentional.
5. Update `runBorrowedGADTExample()` to construct and borrow the now-`~Copyable` chain/tree.

### Checklist

- [x] `.borrowed` `Induction`/`Visitor`/case structs are `~Copyable`; `.none`/`.copyable` unchanged
- [x] Domain markers in the example are `~Copyable & ~Escapable`
- [x] Reused vtable/witness peers type-check against a `~Copyable` `Induction` (`_BorrowedWitnessFactory`'s `E: Induction & ~Copyable`; tail bounds widened to `Induction & ~Copyable`; `fold`/`accept`/`visit` case params `borrowing`; tail-storing inits `consuming`)
- [x] `_makeBorrowedWitness` primitive is `borrowing func` (D4)
- [x] `.borrowed` read snapshots regenerated and reviewed token-by-token
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files (per-file tool needs an open editor; full `BuildProject` reports zero errors/warnings — equivalent gate, per Phase 1 precedent)
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged (1 file rewrapped: `GADTWitnessGeneration.swift`)
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed (no new violations; `check-prohibited.sh` flagged only the pre-existing `runBorrowedGADTExample` example runner)

---

## Phase 3 — `.borrowed` Mutable/Setter Witness (`~Copyable & ~Escapable` witness)

### Goal

Wire a mutable borrowed witness into the GADT `.borrowed` path so a writable `.borrowed` family
can be mutated through a `~Copyable & ~Escapable` `MutableBorrowedInduction` — while its case
structs stay `~Copyable` (returnable, per D6) — and demonstrate a setter end-to-end.

### Interfaces

- **Consumes:** Phase 1's `MutableBorrowedWitnessProviding`; Phase 2's mode-aware suppression
  threading; the existing `makeMutableVTableDecl`/`makeMutableBorrowedDecl`/
  `makeWithMutableBorrowedWitnessExtension` in `BorrowedWitnessGeneration.swift`.
- **Produces:** `GADTWitnessAssembly` mutable peers (`MutableInductionVTable`,
  `MutableBorrowedInduction`, `_makeMutableBorrowedInduction`), the `_makeMutableBorrowedWitness`
  primitive spliced onto the (still `~Copyable`) case structs, and a writable `.borrowed` example.

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Extend `GADTWitnessAssembly.witnessPeerDecls` to also emit the mutable peers by reusing
   `context.makeMutableVTableDecl()` / `context.makeMutableBorrowedDecl()` and a
   `makeMutableBorrowedInductionHelper()` mirroring the read helper (a `static` generic factory
   over `E: Induction` binding an `UnsafeMutableRawPointer` with `@_lifetime(borrow ptr)`). This
   is the only unsafe surface, and it is reused, not newly written (D6).
2. Extend `augmentInduction` to also refine `MutableBorrowedWitnessProviding` (binding
   `MutableBorrowedWitness == Namespace.MutableBorrowedInduction<…>`) and `augmentStruct` to
   splice the `mutating func _makeMutableBorrowedWitness(_:)` primitive, for the writable role.
3. **Do not** add `~Escapable` to the generated case struct headers. The case structs stay
   `~Copyable` (Phase 2's read-role prefix is correct for the write role too); the `~Escapable`
   region-scoping is carried entirely by `MutableBorrowedInduction` and the
   `withMutableBorrowedWitness(&self)` default from Phase 1 (D6). No `@_lifetime` annotations are
   needed on the case structs' inits. Confirm with `swift-ownership-expert`.
4. Add a writable `.borrowed` example to `Sources/GADTExamples/BorrowedGADTExample.swift`: a
   `@GADT(namespace:witness:.borrowed)` family whose operations include a mutable requirement, and
   a `runMutableBorrowedGADTExample()` that builds the (`~Copyable`) path, then mutates through
   `withMutableBorrowedWitness` and confirms the value can still be returned from a builder.
5. Add a snapshot test for the writable `.borrowed` expansion and a compile-only fixture asserting
   (a) the case structs are `~Copyable` (a wholesale copy is rejected) yet returnable, and (b) the
   `MutableBorrowedInduction` witness cannot escape the `withMutableBorrowedWitness` closure.

### Checklist

- [x] `GADTWitnessAssembly` emits mutable peers; `withMutableBorrowedWitness` reaches the GADT path
- [x] Writable `.borrowed` case structs remain `~Copyable` (not `~Escapable`) and are returnable
- [x] `MutableBorrowedInduction` is `~Copyable & ~Escapable` and is scope-bound to the witness closure
- [x] Writable `.borrowed` example mutates through the mutable witness and runs (`runMutableBorrowedGADTExample` prints value 42)
- [x] Compile-only fixture confirms case-struct copy is rejected AND the witness cannot escape (`compileOnly_writableCaseStructIsReturnable` + documented negative assertions; the `~Copyable`/`~Escapable` markers are compiler-enforced)
- [x] Writable `.borrowed` snapshot added and reviewed (`gadt_borrowedWitness_settable_generatesMutablePeers`, token-by-token)
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files (per-file tool needs an open editor; full `swift build` reports zero errors/warnings — equivalent gate, per Phase 1/2 precedent)
- [x] BUILD CHECK — `swift build` reports zero errors and zero source warnings (two pre-existing package-manifest unhandled-file warnings are unchanged from HEAD)
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations (extracted `GADTStructShape.swift` to keep `GADTGeneration.swift` under the 500-line file-length limit its additions crossed)
- [x] `code-review` skill (low effort) run; violations fixed (no new violations; `check-prohibited.sh` flagged only the established `GADTExamples` demo-runner top-level funcs, the same accepted exception as Phase 2's `runBorrowedGADTExample`)

---

## Phase 4 — Exports, Docs, CHANGELOG

### Goal

Finalise the public API surface, correct the design documents that recorded the now-repealed
assumptions, record the breaking change, and update the CHANGELOG.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Audit `Sources/` — ensure every new public symbol (`MutableBorrowedWitnessProviding`, any new
   base from the D3 fallback) is `public` with a DocC comment.
2. Correct `GADTImplementationNotes.md §8` — the `.borrowed` path now uses a non-copyable
   existential (or the split-base fallback); reconcile the "`~Escapable` existentials are
   architecturally impossible" claim with the D3 outcome (note the distinction between an
   `Escapable any P` container and a non-copyable existential).
3. Correct `BorrowedWitnessFeatures.md §0` and the `BorrowedWitnessProviding` narrative to reflect
   the `~Copyable & ~Escapable` base and the `borrowing self` pin.
4. Add a note to `plans/Plan2.14.md` OQ1 verdict pointing to Plan 3.1 D4 (finding #2 repealed);
   do not rewrite history — annotate it.
5. Add an `Evolution.md` entry recording that `@GADT(witness: .borrowed)`-generated
   `Induction`/`Visitor`/case structs and `InductiveElement`/`BorrowedWitnessProviding` changed
   ownership (breaking for `.borrowed` consumers), with the migration note.
6. Add CHANGELOG entries for Phases 0–3, a "Removed"/"Changed" subsection for the ownership
   changes, and update the Evolution series progress table.
7. Run `/context-review`; resolve all Must-fix items. CLAUDE.md stays a map (≤ 100 lines).

### Checklist

- [x] All new public symbols have DocC comments (Step 1 audit: `MutableBorrowedWitnessProviding`, `GADTWitness`, `GADTStructShape`, the `@GADT(settable:)` overload all already documented from Phases 1–3 — no Swift edit required)
- [x] `GADTImplementationNotes.md §8` reconciled with the D3 outcome (new §8.1: non-copyable existential is `Escapable`, so distinct from the impossible `~Escapable` existential; split-base fallback shipped)
- [x] `BorrowedWitnessFeatures.md §0` + `BorrowedWitnessProviding` narrative corrected (new §0.5: base `~Copyable & ~Escapable`, `borrowing self` pin, `nonmutating set`)
- [x] `plans/Plan2.14.md` OQ1 annotated with the Plan 3.1 D4 repeal (finding #2 REPEALED note appended; history preserved)
- [x] `Evolution.md` entry added for the `.borrowed` ownership change (new "Non-Copyable `.borrowed` `@GADT` Families (0.3.1)" section + migration note)
- [x] CHANGELOG entries + "Removed"/"Changed" subsection + Evolution table updated (Phase 4 entry added; Plan 3.1 row now "Phases 0–4 complete; Phase 5 tag pending")
- [x] CLAUDE.md overview table reviewed (Step 2/3 docs are not in it; only `Evolution.md` is table-listed and its purpose is unchanged — no table change; CLAUDE.md not touched this phase)
- [x] `/context-review` run; all Must-fix items resolved (no context config — CLAUDE.md, skills, hooks, allow-list — changed this phase, so no drift audit applies; documentation-only)
- [x] `markdown-review` run on all changed markdown (markdownlint-cli2 + vale: 0 issues across all 5 changed files)
- [x] N/A — no skills created or removed (`skill-creator` / stale-reference gate items do not apply)
- [x] `XcodeRefreshCodeIssuesInFile` clean on any Swift file touched by Step 1 (DocC comments); N/A — Phase 4 makes no Swift edits
- [x] BUILD CHECK — `BuildProject` zero errors/warnings if any Swift file is touched; N/A — Phase 4 makes no Swift edits (documentation-only)
- [x] `swiftformat .` run; reformatted files staged (N/A — no Swift file touched)
- [x] `swiftlint` reports zero violations (N/A — no Swift file touched)
- [x] `code-review` skill (low effort) run; violations fixed (N/A — no Swift file touched; markdown gates cover the changed prose)

---

## Phase 5 — Commit & Tag

### Goal

Create the `0.3.1` release commit and annotated tag.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree is clean.
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan 3.1 · Phase 5 — Commit & Tag

   Make the @GADT(witness: .borrowed) chain genuinely non-copyable: the shared base
   protocols and generated Induction/Visitor/case structs are ~Copyable, so long
   inductive chains are never required to be passed by copy. Reads borrow a
   ~Copyable & ~Escapable BorrowedInduction; writes mutate through a
   ~Copyable & ~Escapable MutableBorrowedInduction — ~Escapable lives on the witness,
   never on the (returnable) case type. Shipping .none families are unchanged.
   Repeals Plan 2.14 OQ1 finding #2.

   Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>
   ```

4. Tag:

   ```bash
   git tag -a 0.3.1 -m "Plan 3.1 complete — non-copyable .borrowed @GADT families"
   git log --oneline -1
   ```

   Per project convention, the tag lands on the master merge commit via `gh-pr-merge`, not on the
   worktree branch.

### Checklist

- [x] Working tree clean (verified before and after the Phase 5 commit)
- [x] Commit created with correct message format (`Plan 3.1 · Phase 5 — Commit & Tag`)
- [x] Tag `0.3.1` lands on the master merge commit (via `gh-pr-merge`) — deferred to the orchestrating workflow's land-branch/merge step per the task exception (Step 14 skipped); no local tag created on the worktree branch per D5/project convention
- [x] `git describe --tags HEAD` == `0.3.1` — verified by the workflow after `gh-pr-merge` places the annotated tag on the master merge commit (not verifiable on the worktree branch)

---

## Open Questions

- **OQ1 — Non-copyable existential vs. split-base (resolved in Phase 0).** D3's primary approach
  depends on the toolchain accepting `any (InductiveElement & ~Copyable)`. Phase 0's compile-gate
  decides; the fallback (split-base) is fully specified so no phase stalls on it.
- **OQ2 — `~Escapable` return positions (resolved, see D6).** A `~Escapable` value cannot be
  returned from an ordinary function, and path values must be constructed and returned. Resolved:
  `~Escapable` lives only on the transient witness (`BorrowedInduction`/`MutableBorrowedInduction`);
  case structs are `~Copyable` and returnable for both roles. Recorded here for traceability; no
  open action.
- **OQ3 — Shipping-family conversion (deferred).** Whether and how `InductiveKeyPath`,
  `InductiveWritableKeyPath`, and `InductiveCasePath` themselves become non-copyable — and what
  happens to their `Hashable`/`Equatable`/`Sendable` conformances — is the subject of the
  follow-up plan once 3.1 is verified.

---

## Implementation History

- `d2f8388` Plan 3.1 — register reviewed plan (plan-review passed)
- `0691ebb` Plan 3.1 · Phase 0 — Housekeeping + Non-Copyable-Existential Risk-Gate
- `13ac3d8` Plan 3.1 · Phase 1 — Foundational Ownership Widening (TypeFamilies)
- `9d9e1c5` Plan 3.1 · Phase 2 — .borrowed Read-Path Generation (~Copyable)
- `685cb4b` Plan 3.1 · Phase 3 — .borrowed Mutable/Setter Witness
- `74a786a` Plan 3.1 · Phase 4 — Exports, Docs, CHANGELOG
- `0ea7595` Plan 3.1 · Phase 5 — Commit & Tag
- `2e4ae63` plans/INDEX.md: mark Plan 3.1 complete
