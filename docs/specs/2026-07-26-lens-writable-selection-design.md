# Design — `@Lens` Writable-vs-Read-Only Selection Mechanism

- **Date:** 2026-07-26
- **Status:** Approved (brainstorm) — input to Plan 3 (`InductiveWritableKeyPath`, `0.3.0`)
- **Scope:** ONLY how `@Lens` chooses between the writable and read-only optic families.
  The `InductiveWritableKeyPath` family itself (its `Signature`, `WritableKeyPathOperations`
  protocol, `@GADT` generation, `Setter`/`Lens` protocols, `#inductive` accepting
  `WritableKeyPath` literals) is specified by the reconciled Plan 3–6 roadmap in `Vision.md`
  and `GeneralizedAlgebraicDataTypes.md` §5.4/§5.9/§5.11, and phased by `plan-create`.

---

## Problem

Plan 3 promotes the product-type optic from a read-only getter (`InductiveKeyPath`) to a
full read-write lens (`InductiveWritableKeyPath`, over a `WritableKeyPath` step). The
`@Lens` macro must produce one family or the other. But:

- Swift key-path **literals** (`\Root.a.b`) do not syntactically distinguish `KeyPath` from
  `WritableKeyPath` at macro-expansion time.
- A peer/extension macro **cannot see** the `Root` type's stored-property declarations, so
  it cannot detect `var`-vs-`let` mutability on its own.

So the macro cannot *infer* writability; the choice must be **declared** at the call site.

## Decisions

1. **Writable is the default; read-only is the opt-out.** A `@Lens` is a read-write lens by
   default — the theoretically honest default (a Lens = get + set; the read-only case is a
   Getter). Read-only is selected explicitly.
2. **The opt-out is a boolean flag:** `@Lens(keyPath:, readOnly: Bool = false)`. The macro
   builds *both* families itself from the same key-path literal; there is no
   caller-provided value expression and no general escape hatch.
3. **No migration/compatibility burden.** The library has no external consumers; flipping
   the default from read-only to writable is not a banned construct, so it needs **no
   `Evolution.md` entry**. In-repo tests, fixtures, and examples are updated as ordinary
   Plan 3 implementation tasks.

## Macro surface

```swift
// Default — read-write lens (InductiveWritableKeyPath):
@Lens(keyPath: \Company.division.region.hub)
public struct CompanyToHub {}
// → extension CompanyToHub: DependentTypes {
//       public static let value = InductiveWritableKeyPath.Branch(
//           step: \Company.division, name: "division",
//           tail: InductiveWritableKeyPath.Branch(
//               step: \Division.region, name: "region",
//               tail: InductiveWritableKeyPath.Leaf(step: \Region.hub, name: "hub")))
//   }
//   D = InductiveWritableKeyPath.Branch<Company, Division, …>

// Opt-out — read-only getter (InductiveKeyPath), current behaviour:
@Lens(keyPath: \Company.division.region.hub, readOnly: true)
public struct CompanyToHubReadOnly {}
// → static let value = InductiveKeyPath.Branch(step: \Company.division, name: "division", tail: …)
//   D = InductiveKeyPath.Branch<Company, Division, …>

// Generic form — writable by default, flag honoured identically:
@Lens<Company>(keyPath: \.division.region.hub)              // writable
@Lens<Company>(keyPath: \.division.region.hub, readOnly: true)  // read-only
```

`keyPath:` is always required. `readOnly:` defaults to `false`. The two arguments are
independent — there is no XOR grammar and no mutual-exclusion diagnostic.

## Why the compiler enforces writability for free

The macro never introspects `Root`'s property mutability. In the default (writable) case it
emits per-hop key-path **literals** into `InductiveWritableKeyPath.Leaf/Branch(step:)`,
whose `step:` parameter is typed `WritableKeyPath<Root, Next>`. Therefore:

- Every hop is a `var` stored property → each `\Root.hop` literal coerces to
  `WritableKeyPath` → compiles.
- **Any hop is `let`** → the generated `\Root.letHop` cannot coerce to `WritableKeyPath` →
  the Swift type-checker rejects it **at the generated `static let value`**, with a
  read-only-key-path error. The fix is to pass `readOnly: true`.

This delegates the correctness check to the type-checker. No fragile overload resolution,
no macro-side mutability analysis, predictable diagnostics.

## Generated-code builder change

`ExprSyntax(inductiveKeyPath:components:)` currently hard-codes the `InductiveKeyPath`
namespace token in its `.Leaf`/`.Branch` member-access emission
(`Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift`). The reconciled
`InductiveWritableKeyPath.Signature` uses the **same** case labels (`step:`, `name:`,
`tail:`), so the only change needed is the namespace token.

**Plan:** parameterize the builder by namespace — e.g.
`ExprSyntax(inductiveKeyPath:components:namespace:)` — and have `LensAttachedMacro` pass
`InductiveWritableKeyPath` when `readOnly == false` and `InductiveKeyPath` when
`readOnly == true`. The read-only `#inductive` expression builder is untouched (still emits
`InductiveKeyPath`).

Because the emitted `value` references `InductiveWritableKeyPath.*` by name, `@Lens` call
sites that use the default will `import InductiveWritableKeyPath` (the new Plan 3 target).

## Diagnostics

Refine `LensAttachedDiagnostic` (`Sources/OpticsMacros/LensAttachedMacro.swift`):

- Keep `mustBeAttachedToStruct`, `requiresRootKeyPathArgument`, `requiresExplicitRootType`,
  `unsupportedComponent`.
- Parse the `readOnly:` argument as a boolean literal; if present but not a boolean literal,
  emit a diagnostic (the macro needs the value at expansion time to choose the namespace, so
  it must be a literal `true`/`false`, not a computed expression).
- The "a hop is `let` under the writable default" failure is a **compiler** error on the
  generated code, not a macro diagnostic. Best-effort: document that the remedy is
  `readOnly: true`. (A macro-side note is not feasible since the macro cannot detect the
  `let` hop.)

## Testing impact (Plan 3 implementation tasks)

- `Tests/InductiveMacroTests/KeyPathExpansionTests.swift` snapshots the generated
  `InductiveKeyPath.Leaf/Branch` output verbatim. Default sites now expand to
  `InductiveWritableKeyPath.*`; snapshots update accordingly, plus new cases for
  `readOnly: true` (unchanged `InductiveKeyPath.*` output) and the generic form.
- `@Lens(keyPath:)` sites in `KeyPathAlgebraExamples`, `DependentTypeExamples`,
  `Tests/KeyPathAlgebraTests/RuntimeTests.swift`, and the `Company/Division/Region/Hub`
  / `GrandParent` fixtures: any that traverse `let` hops either move to
  `readOnly: true` or their fixture properties become `var`, per each site's intent
  (mutation wanted → `var`; genuinely read-only → `readOnly: true`).
- New runtime tests: writable `value` supports `get`/`set`/`modify`; the
  `readOnly: true` value is the read-only family and carries the same
  `componentKeyPaths` algebra.

## Out of scope

- The `InductiveWritableKeyPath` family, `WritableKeyPathOperations`, `@GADT` generation,
  `Setter`/`Lens` protocols — Plan 3 core.
- `#inductive` accepting `WritableKeyPath` literals — Plan 3.
- Any change to `@Prism` / `@Prism(casePath:)`.
