---
type: knowledge
domain: tech
created: 2026-07-12
updated: 2026-07-15
confidence: high
source: memory-migration
---

# AffineTraversal

The optic produced by composing a [[Lens]] with a [[Prism]]: a path that may fail (wrong enum case) but always returns a single target when it succeeds. Lives in [[CategoryTheory#Kleisli(Maybe)]].

**Planned for Plan 5 (0.5.0).**

---

## Structure

Type: `InductiveAffineTraversal<Root, Next, Value>`

`componentKeyPaths` is **heterogeneous** — both `KeyPath` and `CaseKeyPath` steps:
```swift
// Company → OrgUnit → Division → Region (struct then enum then struct)
[KeyPath<Company, OrgUnit>,          // struct field — total, via inclusion functor i
 CaseKeyPath<OrgUnit, Division>,     // enum case    — native Kleisli generator
 KeyPath<Division, Region>]          // struct field — total, via inclusion functor i
```
All three erase to `AnyKeyPath`. Prefix algebra applies uniformly.

The overall path collapses to a partial function `Root → Value?`. Once any case projection fails, the result is `nil` — standard Kleisli `flatMap` behavior.

---

## Composition table (VisionSupplement §13.3)

| Left ∘ Right | Result |
|---|---|
| `InductiveKeyPath ∘ InductiveKeyPath` | `InductiveKeyPath` (stays in Swft) |
| `InductiveCasePath ∘ InductiveCasePath` | `InductiveAffineTraversal` |
| `InductiveKeyPath ∘ InductiveCasePath` | `InductiveAffineTraversal` |
| `InductiveCasePath ∘ InductiveKeyPath` | `InductiveAffineTraversal` |
| `* ∘ InductiveTraversal` | `InductiveTraversal` (Plan 4) |

The `then(_:)` operator builds the composed type automatically.

---

## Protocol

`AffineTypes: OpticPathTypes` — type-level algebra for mixed components sequences.

Mixed-path operators: `>=~?`, `<=~?` (the `?` suffix signals partial / revisable path — introduced provisionally in Plan 2, finalized in Plan 3).

See [[PlanSeries]], [[CategoryTheory]], [[InductiveKeyPath]], [[InductiveCasePath]], [[Content/Rocca-Lenses-Prisms-Swift-2017]] (calls this "Affine", defines as Lens ∘ Prism composition).
