# Plan 2.8 — GADT Value Promotion: `@Lens` and `@Prism` Rework

> **Landed:** 0.2.8
> **Version target:** `0.2.8`
> **Depends on:** `0.2.7`

---

## Overview

Plan 2.8 reworks the `@Lens` and `@Prism` attached macros to promote GADT values to
`DependentTypes`-conforming types, collapsing the two-tier architecture into one.

Under the old design, `@Lens(keyPath:)` generated a `DependentTypes<KeyPath<Root, Value>>`
conformance plus a full nested prefix-struct hierarchy — `CompanyToHub.Division`,
`CompanyToHub.Division.Region`, and so on — with each nested struct conforming to `LensTypes`
and `OpticPathTypes`. The prefix hierarchy existed to recover the intermediate types that
`KeyPath<Root, Value>` erased. The `LensTypes`/`PrismTypes`/`OpticPathTypes`/`OpticTypes`
protocol stack existed to carry the path algebra across those named types.

Now that the GADT encoding is in place, this ceremony is unnecessary. An
`InductiveKeyPath.Branch<Root, Next, Tail>` value already encodes all intermediate types in
its type parameters. Promoting it via `DependentTypes<InductiveKeyPath.Branch<Root, Next, Tail>>`
gives a named type whose `D` type IS the full inductive structure — nothing is erased,
so nothing needs to be recovered through a parallel naming hierarchy or a separate protocol
stack.

After this plan:

- `@Lens(keyPath: \Company.division.region.hub)` on an empty struct generates exactly one
  `DependentTypes` conformance with `D = InductiveKeyPath.Branch<Company, Division, ...>` and
  `static let value` holding the constructed GADT value. No nested structs. No `LensTypes`.

- `@Prism(casePath: \OrgUnit.Cases.division)` (new form, mirroring `@Lens`) generates
  `DependentTypes<InductiveCasePath.Leaf<OrgUnit, Division>>` on an empty struct.

- `@Prism` on an enum generates one `{CaseName}Path: DependentTypes<InductiveCasePath.Leaf<…>>`
  type directly on the enum extension per case. The `Prisms` namespace enum is removed.

- `LensTypes`, `PrismTypes`, `OpticPathTypes`, and `OpticTypes` are removed entirely (clean
  break, added to `Evolution.md`). The `@Lens(keyPath:names:)` overloads are also removed —
  there are no nested structs to name.

- `DependentTypes` protocol itself is unchanged.

### Delivered vs. Deferred

| Feature area | Plan 2.7 state | Plan 2.8 delivers | Deferred |
|---|---|---|---|
| `@Lens` macro output | Prefix-struct hierarchy + `LensTypes`/`OpticPathTypes` | Single `DependentTypes<GADT>` conformance; no nested structs | — |
| `@Prism` enum annotation | `Prisms` namespace + `PrismTypes` structs | `{CaseName}Path: DependentTypes` directly on enum extension | — |
| `@Prism(casePath:)` struct form | Absent | New form mirroring `@Lens` for case paths | — |
| Protocol stack (`LensTypes`, `PrismTypes`, `OpticPathTypes`, `OpticTypes`) | Present | Hard-removed; added to `Evolution.md` | — |
| `isImmediateParent` in GADT design | Absent | Absent | Future plan |
| Unified `@InductiveType` macro | Absent | Absent | Future plan |
| `#inductive` / `#keypath` expression macros | Unchanged | Unchanged | — |
| `DependentTypes<D>` protocol | Unchanged | Unchanged | — |

### Unchanged Behaviors

- `#inductive(\Root.a.b)` — call-site syntax and output type unchanged
- `InductiveKeyPathElement` / `InductiveCasePathElement` protocols — unchanged
- `InductiveKeyPath.Leaf`, `InductiveKeyPath.Branch`, `InductiveCasePath.Leaf`, `InductiveCasePath.Branch` — unchanged
- `AnyInductiveKeyPath<Root, Value>`, `AnyInductiveCasePath<Root, Value>` — unchanged
- `match`, `fold`, all path algebra operators (`>=~`, `<=~`, `>~`, `<~`, `~=`, intensional and mixed variants) — unchanged
- `@Prism` Layer 1 (`CasePathable` conformance + `AllCasePaths`) — unchanged
- `DependentTypes<D>` protocol — unchanged

---

## Non-Goals

- `isImmediateParent` equivalent in the new design (deferred to a future plan)
- Unified `@InductiveType` macro combining `@Lens` and `@Prism` under one name
- Any changes to `DependentTypes<D>` protocol
- Changes to `#inductive` or `#keypath` expression macros
- Embedded Swift path algebra (`_firstComponent` / `_dropFirstThen`)
- `Package.swift` dependency changes

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `DependentTypes` associated-type inference from `static let value` fails to compile across some Swift 6 edge | Medium | Test with a 1-hop, 2-hop, and 3-hop expansion immediately; if inference fails, emit explicit `public typealias D = <constructed-type>` in the macro output instead |
| Macro expansion tests require extensive rewrite | High | Expected — treat Phase 1 checklist item as the primary signal; update tests as part of the macro implementation, not after |
| `@Prism` Layer 1 generation entangled with old Layer 2/3 in the prism macro | Medium | Read `PrismAttachedMacro.swift` fully before starting Phase 2; isolate Layer 1 code first, then replace Layer 2/3 |
| Test fixture uses of old prefix hierarchy types are widespread | High | Run `XcodeGrep` for `LensTypes`, `PrismTypes`, `OpticPathTypes`, `OpticTypes`, `\.Division`, `\.Region`, `Prisms.` before starting each phase; fix all before marking complete |

**If any phase stalls**: stop and confer with the user. No fallback path — the rework is
designed as a clean break.

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated
- `-warnings-as-errors` on all targets — warnings are build failures
- No `Combine` — `async`/`await` only
- No force unwraps
- No `@escaping` closures outside macro targets
- All constructs prohibited in `Evolution.md` remain prohibited
- `Path` suffix is reserved for GADT-promoted case path types (D1); do not use it for any other purpose in this plan
- `Node` suffix is prohibited for new types in this plan (D4/D5); all prior `{CaseName}Node` types are removed

---

## Phases at a Glance

> **Phase 0 omitted:** Plan 2.7 is fully committed and tagged (`0.2.7`). No trailing housekeeping
> is required.

| # | Title | Delivers |
|---|---|---|
| 1 | `@Lens` Rework | New `@Lens` macro output; `LensTypes`, `OpticPathTypes`, `OpticTypes` removed; all `@Lens` usages in tests and fixtures migrated; all expansion tests updated; build clean |
| 2 | `@Prism` Rework | `@Prism(casePath:)` new macro form; `@Prism` enum annotation updated; `PrismTypes` removed; `Prisms` namespace gone; all `@Prism` usages migrated; build clean |
| 3 | Exports, Docs, CHANGELOG | Reference docs updated; DocC comments on all new/changed public symbols; skills updated; CHANGELOG entries for all phases |
| 4 | Commit & Tag | `0.2.8` annotated tag on master merge commit |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Case-promoted type suffix: `Path` | `struct Division` inside `extension OrgUnit` would make `typealias D = InductiveCasePath.Leaf<OrgUnit, Division>` self-referential — a suffix is load-bearing regardless of namespace | `Node` (existing, abstract); `Path` (semantically precise: the type IS the case path) | `Path` — more accurate in the new design where these are promoted paths, not graph nodes |
| D2 | `@Lens` emits single `DependentTypes<GADT>` conformance | Under the GADT encoding, intermediate types are carried in `D`'s type parameters; no prefix hierarchy is needed to recover them | Keep prefix hierarchy; drop it entirely | Drop entirely — zero nested structs, zero `LensTypes` |
| D3 | `@Prism` enum annotation puts promoted types directly on enum extension | The `Prisms` namespace was invented to avoid shadowing (`struct Division` in `Prisms` vs standalone `Division`) — the `Path` suffix solves shadowing without a namespace | Keep `Prisms` namespace; remove it | Remove — the suffix disambiguates; a namespace adds ceremony |
| D4 | Clean break for all four protocols | No callers outside this package; typealiases would pollute autocomplete | Typealiases; deprecation; hard removal | Hard removal — add to `Evolution.md` prohibition table |
| D5 | `@Lens(keyPath:names:)` overloads removed | The `names:` parameter named nested prefix structs; with no nested structs, there is nothing to name | Keep as no-op; remove | Remove — add to `Evolution.md` |
| D6 | `D` associated type inferred via `static let value` | Swift infers associated types from `static let` initializers; explicit `typealias D` is unnecessary if inference succeeds | Explicit `typealias D` in macro output; let inference work | Try inference first; fall back to explicit `typealias D` if Swift rejects it |

### D1 — `Path` suffix for case-promoted types

`struct DivisionPath` inside `extension OrgUnit` reads as "the type representing the Division
case path." The underlying problem — that `Division` inside `OrgUnit` scope would shadow the
standalone `Division` type — exists regardless of whether the promoted type lives in a `Prisms`
namespace or directly on the extension. The suffix is the correct fix in both positions.

### D2 — Single `DependentTypes<GADT>` conformance

The old `@Lens` prefix hierarchy was compensating for information loss: `KeyPath<Root, Value>`
erases all intermediate types, so they had to be re-encoded in the names of nested structs.
`InductiveKeyPath.Branch<Root, Next, Tail>` encodes those types structurally. Promoting the
GADT value gives a type whose `D` IS the full inductive structure. Nothing is lost; nothing
needs recovering.

> The "Before" block below is a simplified illustration of the old output — it is not
> compilable as written; `Predecessor` and `Value` are stand-ins for the actual intermediate
> types resolved at each expansion site.

Before (3-hop path):

```swift
extension CompanyToHub: DependentTypes, OpticPathTypes, LensTypes {
    public typealias D = KeyPath<Company, Company>
    public typealias Predecessor = Company
    public typealias First = Division.Value
    public static let value = \Root.self
    public static let keyPath = \Company.division.region.hub
    public static let step: KeyPath<Predecessor, Value> = \Root.self
    public static let components: [String] = []

    public struct Division: DependentTypes, OpticPathTypes, LensTypes { /* ... */ }
}
```

After (3-hop path):

```swift
extension CompanyToHub: DependentTypes {
    public static let value = InductiveKeyPath.Branch(
        step: \Company.division, name: "division",
        tail: InductiveKeyPath.Branch(
            step: \Division.region, name: "region",
            tail: InductiveKeyPath.Leaf(step: \Region.hub, name: "hub")
        )
    )
}
// D is inferred: InductiveKeyPath.Branch<Company, Division, InductiveKeyPath.Branch<Division, Region, InductiveKeyPath.Leaf<Region, Hub>>>
```

### D3 — No `Prisms` namespace

Current `@Prism` on enum `OrgUnit` (Layer 2 + 3):

```swift
extension OrgUnit {
    public enum Prisms {
        public static let division: InductiveCasePath.Leaf<OrgUnit, Division> = ...
        public struct DivisionNode: PrismTypes { ... }
    }
}
```

After:

```swift
extension OrgUnit {
    public struct DivisionPath: DependentTypes {
        public static let value = InductiveCasePath.Leaf(
            casePath: \OrgUnit.Cases.division, name: "division"
        )
    }
}
```

Value access: `OrgUnit.DivisionPath.value` (one extra step vs `OrgUnit.Prisms.division`).

### D4 — Hard removal of the four protocol types

No production callers outside this package exist for `LensTypes`, `PrismTypes`,
`OpticPathTypes`, or `OpticTypes` — the only usages are internal to macro-generated code
and the test fixtures that validate that generated code. Adding typealiases or deprecation
warnings would perpetuate the old API surface in autocomplete and documentation without
serving any user. The clean break is the right call; the `Evolution.md` prohibition table
ensures they cannot re-enter.

### D5 — Removal of `@Lens(keyPath:names:)` overloads

The `names:` overloads existed to let callers give explicit names to the generated nested
prefix structs (e.g., `@Lens(keyPath: \Company.division, names: .relative)`). With the
prefix hierarchy gone, there are no nested structs to name. Keeping these overloads as
no-ops would be misleading. They are removed; the `Evolution.md` prohibition table
documents the reason.

### D6 — Associated type inference from `static let value`

Swift's associated-type inference resolves `DependentTypes.D` from the declared type of
`static let value`. The macro generates `let value = InductiveKeyPath.Branch(...)` without
an explicit `typealias D`. If Swift 6 rejects the inferred form for any reason (e.g., the
inferred type is too deeply nested for inference to succeed), the fallback is to emit an
explicit `public typealias D = InductiveKeyPath.Branch<…>` alongside `static let value`.
Test 1-hop, 2-hop, and 3-hop expansions immediately in Phase 1 to determine whether
inference succeeds before writing the rest of the macro.

---

## Phase 1 — `@Lens` Rework

### Goal

Rewrite `LensAttachedMacro.swift` to emit a single `DependentTypes<GADT>` conformance;
remove `LensTypes`, `OpticPathTypes`, and `OpticTypes`; update macro declarations; migrate
all `@Lens` usages in fixtures and tests; confirm all tests green with zero warnings.

### Interfaces

- **Consumes:** `@Lens(keyPath:)` macro (current: prefix hierarchy + `LensTypes`/`OpticPathTypes`)
- **Produces:**
  - `@Lens(keyPath:)` on an empty struct → `extension S: DependentTypes { public static let value = InductiveKeyPath.Branch(...) / InductiveKeyPath.Leaf(...) }`
  - `LensTypes`, `OpticPathTypes`, `OpticTypes` removed from `Sources/`
  - `@Lens(keyPath:names:)` overloads removed from `AttachedMacros.swift`

### Prerequisites

Plan 2.7 Phase 5 (Commit & Tag) complete. Tag `0.2.7` on HEAD.

### Steps

1. Read `Sources/OpticsMacros/LensAttachedMacro.swift` fully. Note the `ExtensionMacro`
   and `MemberMacro` expansion entry points and the `[ExtensionDeclSyntax]` builder.

2. Locate `Sources/` — identify every file defining `LensTypes`, `OpticPathTypes`, `OpticTypes`
   protocols. Run `XcodeGrep` across all targets for these names.

3. Rewrite `LensAttachedMacro.swift`:
   - **`ExtensionMacro` expansion** — emit one extension conforming to `DependentTypes` only.
     The `static let value` initializer walks the key path components and constructs the
     nested GADT call chain.

     1-hop (Leaf):

     ```swift
     InductiveKeyPath.Leaf(step: \Root.prop, name: "prop")
     ```

     N-hop (Branch wrapping Leaf or Branch):

     ```swift
     InductiveKeyPath.Branch(
         step: \Root.first,
         name: "first",
         tail: InductiveKeyPath.Branch(
             step: \First.second,
             name: "second",
             tail: InductiveKeyPath.Leaf(step: \Second.third, name: "third")
         )
     )
     ```

     The component names come from `KeyPathPropertyComponentSyntax.declName.baseName.text`
     (already extracted in current implementation). Each step key path is spelled relative
     to the inferred intermediate type — the same spelling used by `#inductive`.

   - **`MemberMacro` expansion** — remove entirely (return `[]`). No nested structs,
     no `typealias Root`.

   - **`@attached` declaration** — update to:

     ```swift
     @attached(extension, conformances: DependentTypes, names: named(value))
     public macro Lens<Root, Value>(keyPath: KeyPath<Root, Value>)
         = #externalMacro(module: "OpticsMacros", type: "LensAttachedMacro")

     @attached(extension, conformances: DependentTypes, names: named(value))
     public macro Lens<Root>(keyPath: PartialKeyPath<Root>)
         = #externalMacro(module: "OpticsMacros", type: "LensAttachedMacro")
     ```

     Remove all four `names:` overloads.

4. Remove `LensTypes`, `OpticPathTypes`, `OpticTypes` protocol declarations from `Sources/`.
   Remove any default implementations, operator overloads, or `classify` / `>=~` overloads
   that are typed as `<L: LensTypes, R: LensTypes>`. (These are replaced by the value-level
   algebra on `InductiveKeyPathElement`, which is unchanged.)

5. `XcodeGrep` for `LensTypes`, `OpticPathTypes`, `OpticTypes`, `\.Division`, `\.Region`,
   `Prisms`, `.step`, `.components`, `.Predecessor` across all test files and example files.
   Remove or rewrite every reference:
   - Old prefix-hierarchy usage: `CompanyToDept.Division.value` → `#inductive(\Company.division)` or `CompanyToDept.value.fold(leaf: ..., branch: ...)` as appropriate
   - Old `LensTypes` generic constraints → `InductiveKeyPathElement` constraint
   - Old `components:` → `componentKeyPaths`

6. Update macro expansion tests (`swift-macro-testing`). Expected output for every
   `@Lens`-annotated test case must change to the new single-extension form.

7. Verify `DependentTypes.swift` still compiles cleanly (no changes needed to the protocol).

8. Run the full test suite.

### Checklist

- [x] `LensAttachedMacro.swift` — `ExtensionMacro` emits `DependentTypes` only; no nested struct generation
- [x] `LensAttachedMacro.swift` — `MemberMacro` removed (or returns `[]`)
- [x] `AttachedMacros.swift` — only two `@Lens` macro overloads remain (no `names:` variants); `@attached` lists only `DependentTypes` and `named(value)`
- [x] `LensTypes`, `OpticPathTypes`, `OpticTypes` deleted from `Sources/`; `XcodeGrep` returns zero hits in `.swift` files
- [x] All `@Lens`-generated prefix hierarchy usage removed from tests and fixtures; `XcodeGrep` for old nested type names returns zero hits
- [x] Macro expansion tests updated; expected output matches new single-extension form
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 2 — `@Prism` Rework

### Goal

Add `@Prism(casePath:)` macro form on empty structs; update the `@Prism` enum annotation to
emit `{CaseName}Path: DependentTypes<InductiveCasePath.Leaf<…>>` directly on the enum
extension; remove the `Prisms` namespace generation; remove `PrismTypes`; migrate all
affected tests.

### Interfaces

- **Consumes:** `@Prism` enum annotation (current: `Prisms` namespace + `PrismTypes` structs + `InductiveCasePath.Leaf` statics)
- **Produces:**
  - `@Prism(casePath: \Root.Cases.name)` on empty struct → `extension S: DependentTypes { public static let value = InductiveCasePath.Leaf(...) / InductiveCasePath.Branch(...) }`
  - `@Prism` on enum → Layer 1 unchanged; Layer 2 now `{CaseName}Path: DependentTypes` directly on enum extension; no `Prisms` namespace; no `PrismTypes`
  - `PrismTypes` deleted from `Sources/`

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Read `Sources/OpticsMacros/PrismAttachedMacro.swift` (or equivalent file) fully. Identify
   the Layer 1 (CasePathable) generation code — this must remain untouched. Identify the
   Layer 2 (`InductiveCasePath.Leaf` statics) and Layer 3 (`PrismTypes` struct) code — this
   is replaced.

2. Add `@Prism(casePath:)` macro declaration to `AttachedMacros.swift`. Before writing the
   declaration, read `Sources/InductiveKeyPath/InductiveCasePath.swift` (or equivalent) to
   confirm the exact type of the `casePath:` argument in `InductiveCasePath.Leaf.init(casePath:name:)`.
   Use the same type for the macro parameter. The macro signature takes the form:

   ```swift
   /// Promotes a case key path literal to a `DependentTypes`-conforming type.
   /// The annotated struct must be empty. The macro generates a single extension
   /// conforming to `DependentTypes` with `static let value` holding the promoted
   /// `InductiveCasePath.Leaf` or `InductiveCasePath.Branch` value.
   ///
   /// Usage:
   ///
   ///     @Prism(casePath: \OrgUnit.Cases.division)
   ///     public struct OrgUnitDivisionPath {}
   ///
   @attached(extension, conformances: DependentTypes, names: named(value))
   public macro Prism<Root, Value>(casePath: KeyPath<Root.AllCasePaths, Value>)
       = #externalMacro(module: "OpticsMacros", type: "PrismCasePathAttachedMacro")
   ```

   The `casePath:` type must match what `\Root.Cases.caseName` resolves to under `@CasePathable`.
   Adjust the generic signature if the existing `InductiveCasePath.Leaf` initializer uses a
   different type (e.g., a project-local `CasePath<Root, Value>` typealias).

3. Implement `PrismCasePathAttachedMacro` in `Sources/OpticsMacros/`. The macro structure
   mirrors `LensAttachedMacro` with these key differences:

   - The `casePath:` argument's `KeyPathExprSyntax` has a leading `Cases` component
     (`\Root.Cases.caseName`). Skip the first component when extracting case names:

     ```swift
     let components = keyPathExpr.components
         .compactMap { $0.component.as(KeyPathPropertyComponentSyntax.self) }
         .dropFirst()   // skip the "Cases" accessor generated by @CasePathable
     ```

   - Build `InductiveCasePath.Leaf` / `InductiveCasePath.Branch` (not `InductiveKeyPath`
     variants) from the remaining components. A single-component path produces a `Leaf`;
     multiple components produce nested `Branch` wrappers.

   - The step key path for each component uses `\Root.Cases.caseName` syntax for the
     `casePath:` label on each `InductiveCasePath` node, not `\Root.property` as in `@Lens`.

   - Emit the same `extension S: DependentTypes { public static let value = ... }` structure
     as `LensAttachedMacro`.

4. Update `@Prism` enum annotation macro — replace Layer 2 and Layer 3 generation:
   - **Remove:** generation of `enum Prisms { ... }` namespace, `InductiveCasePath.Leaf` statics
     inside `Prisms`, and `{CaseName}Node: PrismTypes` structs
   - **Add:** for each enum case, emit `public struct {CaseName}Path: DependentTypes` directly
     on the enum extension.

     For `case division(Division)`:

     ```swift
     public struct DivisionPath: DependentTypes {
         public static let value = InductiveCasePath.Leaf(
             casePath: \OrgUnit.Cases.division,
             name: "division"
         )
     }
     ```

     For `case inactive` (no associated value — `Void`):

     ```swift
     public struct InactivePath: DependentTypes {
         public static let value = InductiveCasePath.Leaf(
             casePath: \OrgUnit.Cases.inactive,
             name: "inactive"
         )
     }
     ```

   - The `Path` suffix avoids shadowing the associated-value type (see D1).
   - The `@attached(extension)` declaration's `names:` must declare the generated struct names.
     Use `names: suffixed(Path)` — this declares that the macro generates names with a `Path`
     suffix, covering all `{CaseName}Path` structs without enumerating them individually, and
     is the correct mechanism for `@attached(extension)` macros generating names that follow
     a predictable suffix pattern.

5. Remove `PrismTypes` protocol declaration from `Sources/`. Remove any `>=~` / `<=~` / `classify`
   overloads typed as `<L: PrismTypes, R: PrismTypes>`. Value-level prism algebra on
   `InductiveCasePathElement` is unchanged.

6. `XcodeGrep` for `PrismTypes`, `DivisionNode`, `ContractorNode`, `InactiveNode`, `Prisms.`,
   `.caseStep`, `.Prisms` across all test and example files. Remove or rewrite each reference:
   - `OrgUnit.Prisms.division` → `OrgUnit.DivisionPath.value`
   - `DivisionNode.caseStep` → `OrgUnit.DivisionPath.value.casePath`
   - `PrismTypes` generic constraint → `InductiveCasePathElement` constraint

7. Update macro expansion tests for all `@Prism`-annotated test cases.

8. Run the full test suite.

### Checklist

- [x] `@Prism(casePath:)` macro declared in `AttachedMacros.swift` with correct `@attached` attributes
- [x] `PrismCasePathAttachedMacro` implemented; 1-hop (Leaf) and multi-hop (Branch) expansions verified
- [x] `@Prism` enum annotation — `{CaseName}Path` structs generated directly on enum extension; no `Prisms` namespace
- [x] Layer 1 (`CasePathable`) generation confirmed unchanged
- [x] `PrismTypes` deleted from `Sources/`; `XcodeGrep` returns zero hits in `.swift` files
- [x] All `Prisms.` and `PrismTypes` usage removed from tests and fixtures
- [x] Macro expansion tests updated for all `@Prism`-annotated cases
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 3 — Exports, Docs, CHANGELOG

### Goal

Update all reference documents and skills to reflect the new `@Lens`/`@Prism` semantics;
record the removed protocols in `Evolution.md`; update `DependentTypes.swift` doc comment;
finalise all DocC documentation comments on new and changed public symbols; record CHANGELOG
entries for all phases.

### Interfaces

- **Consumes:** New macro output from Phases 1–2
- **Produces:** Updated `Vision.md`, `GeneralizedAlgebraicDataTypes.md`, `VisionSupplement.md`,
  `Evolution.md`, `DependentTypes.swift`, `inductive-keypath` skill; DocC comments on
  `@Lens`, `@Prism`, `@Prism(casePath:)`, `DependentTypes`; CHANGELOG entries under `[0.2.8]`

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Update `DependentTypes.swift` doc comment — replace the `@Lens` example that shows the
   old `KeyPath<Company, Company>` identity value with an example showing the new GADT
   promotion:

   ```swift
   /// ### Usage with `@Lens`
   ///
   /// The `@Lens` macro synthesises a `DependentTypes` conformance where `D` is the
   /// concrete GADT type — `InductiveKeyPath.Leaf` for single-hop paths, or
   /// `InductiveKeyPath.Branch<Root, Next, Tail>` for multi-hop paths:
   ///
   /// ```swift
   /// @Lens(keyPath: \Company.division.region)
   /// public struct CompanyToRegion {}
   /// // CompanyToRegion.D == InductiveKeyPath.Branch<Company, Division, InductiveKeyPath.Leaf<Division, Region>>
   /// // CompanyToRegion.value.keyPath == \Company.division.region
   /// // CompanyToRegion.value.componentKeyPaths == ["division", "region"]
   /// ```
   ```

2. In `Vision.md` — rewrite the `@Lens(keyPath:)` section (currently §"What the Macros Generate"
   `@Lens(keyPath:)`) to show the new single-extension output. Remove all references to the
   prefix hierarchy, `LensTypes`, `OpticPathTypes`. Rewrite the `@Prism` section to show
   `{CaseName}Path` generated types and the new `@Prism(casePath:)` form. Remove the
   "Four Protocols" subsection.

3. In `GeneralizedAlgebraicDataTypes.md` — update §5.9 (macro system table) to reflect the
   new Layer 2 output for `@Lens` and `@Prism`. Remove `LensTypes`/`PrismTypes`/`OpticPathTypes`
   references.

4. In `VisionSupplement.md` — remove references to `LensTypes`, `PrismTypes`, `OpticPathTypes`,
   `OpticTypes`; update any formal property statements that reference these.

5. In `Evolution.md` — add a new section "Protocol Stack Removal (0.2.8 — Plan 2.8)" with
   the prohibition table:

   | Construct | Prohibited since | Use instead |
   |---|---|---|
   | `LensTypes` | 0.2.8 | `DependentTypes where D: InductiveKeyPathElement` |
   | `PrismTypes` | 0.2.8 | `DependentTypes where D: InductiveCasePathElement` |
   | `OpticPathTypes` | 0.2.8 | Removed — no replacement; use GADT element protocols |
   | `OpticTypes` | 0.2.8 | Removed — no replacement; use GADT element protocols |
   | `@Lens(keyPath:names:)` | 0.2.8 | `@Lens(keyPath:)` — no nested structs to name |
   | `@Prism` `Prisms` namespace | 0.2.8 | `{CaseName}Path` structs directly on enum extension |
   | `{CaseName}Node` struct suffix | 0.2.8 | `{CaseName}Path` |

6. Update the `inductive-keypath` skill — replace all `@Lens`/`@Prism` examples with the
   new single-conformance forms. Remove `LensTypes`/`PrismTypes` sections.

7. Search all other skills in `.claude/skills/` for references to the removed protocols;
   update each.

8. Audit `Sources/` — confirm `@Lens`, `@Prism`, `@Prism(casePath:)` macro declarations are
   all `public`, and that no `LensTypes`/`PrismTypes`/`OpticPathTypes`/`OpticTypes` references
   remain anywhere in `Sources/`.

9. Add or update DocC documentation comments:
   - `@Lens(keyPath:)` — describe the new single-extension output with GADT `D` type
   - `@Prism(casePath:)` — new symbol; verify the doc comment drafted in Phase 2 Step 2 is
     present and accurate in the final declaration
   - `@Prism` enum annotation — update to describe `{CaseName}Path` generation

10. Run `/context-review`; resolve all Must-fix items before proceeding.

11. Invoke `skill-creator` for any new skills needed; update CLAUDE.md if needed. Remove
    stale skill references from CLAUDE.md.

12. Verify that all three reference documents listed in CLAUDE.md's overview table
    (`Vision.md`, `VisionSupplement.md`, `GeneralizedAlgebraicDataTypes.md`) contain no
    stale type or namespace names from before this plan.

13. Verify prior-phase CHANGELOG entries are present; add any that are missing. Add entries
    for all phases under `## [0.2.8]`. Include a "Removed" section listing `LensTypes`,
    `PrismTypes`, `OpticPathTypes`, `OpticTypes`, `@Lens(keyPath:names:)`.

14. Update the Evolution series progress table in `CHANGELOG.md`.

### Checklist

- [x] `DependentTypes.swift` doc comment updated to show GADT promotion example
- [x] `Vision.md` — `@Lens` and `@Prism` sections rewritten; no `LensTypes`/`OpticPathTypes` references remain
- [x] `GeneralizedAlgebraicDataTypes.md` — §5.9 updated; removed protocol references gone
- [x] `VisionSupplement.md` — removed protocol references gone
- [x] `Evolution.md` — Protocol Stack Removal section added with full table
- [x] `inductive-keypath` skill updated
- [x] All other skills with removed-protocol references updated
- [x] All new/changed public symbols have DocC comments (`@Prism(casePath:)`, updated `@Lens`, updated `@Prism` enum form)
- [x] `Sources/` contains no `LensTypes`, `PrismTypes`, `OpticPathTypes`, `OpticTypes` references
- [x] All three CLAUDE.md overview table reference documents reflect current API — no stale protocol or namespace names
- [x] New skills created (invoked `skill-creator`) if needed; CLAUDE.md updated
- [x] `/context-review` run; all Must-fix items resolved
- [x] Stale skill references removed from CLAUDE.md
- [x] Prior-phase CHANGELOG entries verified; CHANGELOG entries added for all phases under `[0.2.8]` including "Removed" section
- [x] Evolution table updated
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed `.swift` files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — Commit & Tag

### Goal

Commit all Plan 2.8 work and tag `0.2.8` on the master merge commit.

### Interfaces

None — this phase produces no new Swift types or files.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Run `/git-commit` — pre-flight checks, staged diff review, commit message.
2. Run `/git-push` — push branch to remote.
3. Run `/gh-pr-create` — create PR targeting `master`.
4. Run `/gh-pr-review` — confirm CI green and code review passing.
5. Run `/gh-pr-merge` — merge to `master`; tag `0.2.8` on the merge commit.
6. Verify: `git describe --tags HEAD` equals `0.2.8`.
7. Run `/phase-ledger` — record all phases complete.

### Checklist

- [x] Working tree clean before commit
- [x] `git-commit` pre-flight passed; commit created
- [ ] Branch pushed to remote
- [ ] PR created
- [ ] CI green; `gh-pr-review` passed
- [ ] PR merged to `master`
- [ ] Annotated tag `0.2.8` on `master` merge commit
- [ ] `git describe --tags HEAD` equals `0.2.8`
- [ ] `phase-ledger` updated

---

## Open Questions

None.

---

## Implementation History

- `ba4fca5` Plan 2.8 · Phase 1 — @Lens Rework
- `7b3cd57` Plan 2.8 · Phase 2 — @Prism Rework
- `71fe720` Plan 2.8 · Phase 3 — Exports, Docs, CHANGELOG
- `5e82c75` CHANGELOG.md: mark Plan 2.7 complete, add Plan 2.8 row in evolution table
- `c30fbe6` Plan 2.8 · Phase 4 — Commit & Tag (pre-flight)
- `784a44e` Plan 2.8 · Phase 4 — Commit & Tag (CHANGELOG entry)
