# Plan 2.3 — Separate InductiveCasePath/Prism into Parallel Target Hierarchy

> **Landed:** 0.2.3
> **Version target:** `0.2.3`
> **Depends on:** `0.2.2`

---

## Overview

Plan 2.3 is a purely structural reorganisation. It moves all `InductiveCasePath` and `@Prism`
work out of the `InductiveKeyPath`, `InductiveKeyPathSyntax`, `InductiveKeyPathMacros`, and
`KeyPathAlgebra` targets and into a parallel set of targets that mirror the existing lens-side
hierarchy exactly. No new types, protocols, operators, or macros are introduced. The end state
is a target graph where the lens and prism sides are fully decoupled below the level of
`TypeFamilies` (shared protocols) and can be imported independently. This structural separation
is a prerequisite for the eventual project-wide rename to "Optics", which is deferred to a
later plan.

### Delivered vs. deferred

| | Plan 2.2 end state | Plan 2.3 end state |
|---|---|---|
| `InductiveKeyPath` target | Contains both `InductiveKeyPath` and `InductiveCasePath` types | Lens type only — `InductiveCasePath` files moved out |
| `InductiveCasePath` target | Does not exist | New target; mirrors `InductiveKeyPath` |
| `InductiveKeyPathSyntax` target | Contains syntax helpers for both lens and prism | Lens syntax helpers only |
| `InductiveCasePathSyntax` target | Does not exist | New target; prism syntax helpers moved here |
| Macro plugin | `InductiveKeyPathMacros` hosts `@Inductive` and `@Prism` | `OpticsMacros` — single plugin, both macros |
| `KeyPathAlgebra` target | Contains lens algebra, prism algebra, and mixed-path operators | Lens algebra only |
| `CasePathAlgebra` target | Does not exist | New target; `PrismPathAlgebra.swift` moved here |
| `OpticsAlgebra` target | Does not exist | New target; `MixedPathAlgebra.swift` moved here |
| Project rename to "Optics" | — | Deferred |
| New optic functionality | — | Deferred |

### Unchanged behaviors

- All 177 tests pass before and after every phase.
- `TypeFamilies` target contents are byte-for-byte identical after this plan (no moves into or out of it).
- `ExampleModels` remains a single shared target; `PrismConformances.swift` stays alongside `Models.swift`.
- `InductiveKeyPathExamples` and `KeyPathAlgebraExamples` executables remain; their dependency lists are updated but their source files are not changed.
- All operator spelling (`~=`, `>=~`, `<=~`, `>~`, `<~`, `>=~?`, `<=~?`, `>~?`, `<~?`, `~=?`) is unchanged.
- All public type names (`InductiveKeyPath`, `InductiveCasePath`, `InductiveKeyPathElement`, `InductiveCasePathElement`, `AnyInductiveKeyPath`, `AnyCasePath`) are unchanged.

---

## Non-Goals

- No new types, protocols, operators, or macros.
- No rename of the Swift package (`InductiveKeyPath` → `Optics`) — deferred.
- No changes to `TypeFamilies` source files.
- No backward-compatibility re-exports from old targets to new ones — callers that `import InductiveKeyPath` for prism types must update to `import InductiveCasePath`.
- No DocC restructuring beyond updating target-name references.
- No new skills.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `MixedPathAlgebra.swift` references both `InductiveKeyPath` and `InductiveCasePath` types; a build break mid-phase if either target's dependency isn't wired before moving the file | High | Phase 3 wires `OpticsAlgebra`'s dependency on both `KeyPathAlgebra` and `CasePathAlgebra` in `Package.swift` before moving the file |
| Renaming `InductiveKeyPathMacros` → `OpticsMacros` cascades to every target's dependency list and to `import` statements in test code | Med | Phase 1 updates `Package.swift` and all `import InductiveKeyPathMacros` statements atomically; `XcodeRefreshCodeIssuesInFile` confirms before `BuildProject` |
| `InductiveKeyPathSyntax` contains utilities (`StringUtilities.swift`, `TypeSyntax+DottedName.swift`) shared by both lens and prism macros; moving too many files breaks the lens macro | Med | Phase 1 audits each file for callers before moving; shared utilities stay in `InductiveKeyPathSyntax` and are imported by `InductiveCasePathSyntax` if needed |
| `KeyPathAlgebra/Exports.swift` currently re-exports `InductiveCasePath`-related symbols; removing them breaks callers that rely on the umbrella import | Med | Phase 3 audits `Exports.swift` and updates all call-sites before removing re-exports |
| `TestFixtures` and `MacroTestUtils` have transitive prism dependencies through `KeyPathAlgebra`; removing prism from that target breaks fixture compilation | Med | Phase 4 updates `TestFixtures` dep to `CasePathAlgebra` or `OpticsAlgebra` before any test target is changed |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated.
- `-warnings-as-errors` on all targets — warnings are build failures.
- No `Combine` — `async`/`await` only.
- No force unwraps.
- No `@escaping` closures outside macro targets.
- Every phase must end with a clean `BuildProject` (zero errors, zero warnings) and all tests passing.
- `Package.swift` dependency changes require no new external packages — this plan adds only new first-party targets.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 1 | Syntax Split + Macro Rename | `InductiveCasePathSyntax` target; `InductiveKeyPathMacros` → `OpticsMacros` |
| 2 | `InductiveCasePath` Target | New `InductiveCasePath` library target; all prism type files moved out of `InductiveKeyPath` |
| 3 | `CasePathAlgebra` + `OpticsAlgebra` Targets | Prism algebra and mixed-path algebra each in their own target |
| 4 | Tests, Examples, and Products | New test targets; updated dependency lists; updated `Package.swift` products |
| 5 | Exports, Docs, CHANGELOG | Public API audit, DocC, Vision.md corrections, CHANGELOG |
| 6 | Commit & Tag | `0.2.3` annotated tag |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Single macro plugin `OpticsMacros` | Swift requires one compiler-plugin executable per `.macro` target | (a) Single `OpticsMacros` hosting both `@Inductive` and `@Prism`; (b) Two separate plugins | (a) — avoids loading two plugin processes; naming is consistent with the future "Optics" rename |
| D2 | New `OpticsAlgebra` target for mixed-path operators | `MixedPathAlgebra.swift` crosses the lens/prism boundary; cannot live in either side without a circular dependency | (a) New `OpticsAlgebra` depending on both sides; (b) Fold into `CasePathAlgebra` | (a) — symmetrical with the lens/prism split; `CasePathAlgebra` stays prism-only |
| D3 | `TypeFamilies` stays shared and unchanged | `PrismTypes`, `CasePathTypes`, `AnyCasePath`, `CasePathable` all live there alongside lens protocols | (a) Move prism protocols to `InductiveCasePath`; (b) Keep `TypeFamilies` shared | (b) — `TypeFamilies` is the correct foundation layer; moving protocols would require updating every target that currently imports it |
| D4 | No re-export shims | Callers that `import InductiveKeyPath` for prism types will break | (a) Add `@_exported import InductiveCasePath` in `InductiveKeyPath`; (b) Accept breakage | (b) — re-exports would defeat the purpose of the separation and defer the inevitable migration |

### D1 — Single macro plugin `OpticsMacros`

Swift's compiler plugin architecture executes each `.macro` target as a separate
subprocess. Having two separate plugins (`InductiveKeyPathMacros` + `InductiveCasePathMacros`)
would mean the build system launches two plugin processes on every compilation, and both must
be loaded for any file that uses either `@Inductive` or `@Prism`. A single `OpticsMacros`
target that hosts both attached macros avoids this overhead, and its name is consistent with
the eventual project rename to "Optics". The rename is mechanical: directory move, target
rename in `Package.swift`, and updating `import InductiveKeyPathMacros` at every call-site.

```swift
// Before: two hypothetical imports in a test target
import InductiveKeyPathMacros  // @Inductive
import InductiveCasePathMacros // @Prism

// After: one import for both
import OpticsMacros
```

### D2 — New `OpticsAlgebra` target for mixed-path operators

`MixedPathAlgebra.swift` defines operators like `>=~?`, `<=~?` that take one
`InductiveKeyPath` argument and one `InductiveCasePath` argument. It cannot live in
`KeyPathAlgebra` (would need to import `CasePathAlgebra`, creating a forward dependency)
or in `CasePathAlgebra` (would need to import `KeyPathAlgebra` — allowed, but conceptually
wrong). A dedicated `OpticsAlgebra` target that imports both algebra targets is the cleanest
cut: the dependency graph becomes a strict DAG, and the name previews the future project
structure.

```swift
// Import pattern after Plan 2.3:
import KeyPathAlgebra   // lens paths + lens algebra
import CasePathAlgebra  // prism paths + prism algebra
import OpticsAlgebra     // operators that cross the lens/prism boundary
```

### D3 — `TypeFamilies` stays shared and unchanged

`TypeFamilies` is the foundation layer: it defines `OpticTypes`, `LensTypes`, `PrismTypes`,
`CasePathable`, `AnyCasePath`, and the full protocol stack. Both the lens and prism sides
depend on it today, and that relationship is correct — these are shared abstractions, not
prism-specific ones. Moving prism protocols out of `TypeFamilies` would require updating
every target that currently imports it and risks a circular dependency during the transition.
The "move prism protocols" question is deferred to a later plan (possibly the "Optics"
rename plan) where `TypeFamilies` itself is likely to be restructured.

### D4 — No re-export shims

Adding `@_exported import InductiveCasePath` inside `InductiveKeyPath` would let existing
callers continue to `import InductiveKeyPath` and get prism types for free. This was
rejected because it defeats the structural goal (the separation becomes invisible to
consumers) and delays the migration that downstream code must eventually make. Breaking
callers is acceptable at this stage of the library's development; the CHANGELOG will record
the import path changes.

---

## Phase 1 — Syntax Split + Macro Rename

### Goal

Create the `InductiveCasePathSyntax` target by moving prism-specific syntax helpers out of
`InductiveKeyPathSyntax`, then rename `InductiveKeyPathMacros` → `OpticsMacros` and wire it
to both syntax targets.

### Interfaces

- **Consumes:** `InductiveKeyPathSyntax` (existing), `InductiveKeyPathMacros` (existing)
- **Produces:** `InductiveCasePathSyntax` (new), `OpticsMacros` (renamed)

### Prerequisites

Plan 2.2 Phase 7 (Commit & Tag) complete `[x]`; working tree clean.

### Steps

1. Audit `Sources/InductiveKeyPathSyntax/` to classify each file as lens-only, prism-only,
   or shared. Expected prism-only files:
   - `CaseInfo.swift`
   - `EnumDeclSyntax+Prisms.swift`
   - `ExtensionDeclSyntax+CasePathable.swift`
   - `StructDeclSyntax+InductiveNode.swift`
   - `VariableDeclSyntax+CasePath.swift`

   Expected shared utilities (stay in `InductiveKeyPathSyntax`):
   - `StringUtilities.swift`
   - `TypeSyntax+DottedName.swift`

   Verify by grepping each file for `CasePath`, `Prism`, `KeyPath` to confirm classification
   before any moves.

2. Create `Sources/InductiveCasePathSyntax/` and move the prism-only files into it using
   `XcodeMV`. Do not edit file contents during the move.

3. If `InductiveCasePathSyntax` files need shared utilities from `InductiveKeyPathSyntax`,
   add `InductiveKeyPathSyntax` as a dependency of `InductiveCasePathSyntax` in `Package.swift`.
   (Avoid duplicating `StringUtilities.swift`.)

4. Add the `InductiveCasePathSyntax` target to `Package.swift`:

   ```swift
   .target(
       name: "InductiveCasePathSyntax",
       dependencies: [
           .product(name: "SwiftSyntax", package: "swift-syntax"),
           .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
           // "InductiveKeyPathSyntax",  // add only if shared utilities are needed
       ],
       swiftSettings: strict
   ),
   ```

5. Move `Sources/InductiveKeyPathMacros/` → `Sources/OpticsMacros/` using `XcodeMV`.
   Do not edit source files during the move.

6. In `Package.swift`, rename the `.macro` target from `InductiveKeyPathMacros` to
   `OpticsMacros` and add `InductiveCasePathSyntax` to its dependencies:

   ```swift
   .macro(
       name: "OpticsMacros",
       dependencies: [
           "InductiveKeyPathSyntax",
           "InductiveCasePathSyntax",
           .product(name: "SwiftSyntax", package: "swift-syntax"),
           .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
           .product(name: "SwiftDiagnostics", package: "swift-syntax"),
           .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
           .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
       ],
       swiftSettings: strict
   ),
   ```

7. Update every target in `Package.swift` that listed `"InductiveKeyPathMacros"` as a
   dependency — change it to `"OpticsMacros"`. Targets affected: `InductiveKeyPath`,
   `KeyPathAlgebra`, `InductiveMacroTests`.

8. Grep for `import InductiveKeyPathMacros` across all Swift source files; replace with
   `import OpticsMacros`. Expected location: `Tests/InductiveMacroTests/`.

9. Run `XcodeRefreshCodeIssuesInFile` on all changed files. Fix any reported issues.

10. Run `BuildProject`. Confirm zero errors and zero warnings.

### Checklist

- [x] `Sources/InductiveCasePathSyntax/` exists and contains the five prism syntax files
- [x] `Sources/InductiveKeyPathSyntax/` no longer contains prism-specific files
- [x] `Sources/OpticsMacros/` exists; `Sources/InductiveKeyPathMacros/` deleted
- [x] `Package.swift` contains `InductiveCasePathSyntax` target and `OpticsMacros` macro target
- [x] All `import InductiveKeyPathMacros` replaced with `import OpticsMacros`
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] All tests pass (`RunAllTests`)
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 2 — `InductiveCasePath` Target

### Goal

Create the `InductiveCasePath` library target by moving all prism type files out of
`InductiveKeyPath` and splitting the `@Prism` macro declaration into its own
`Macros.swift` in the new target.

### Interfaces

- **Consumes:** `TypeFamilies`, `OpticsMacros` (from Phase 1)
- **Produces:** `InductiveCasePath` target (library product)

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Create `Sources/InductiveCasePath/` directory.

2. Move the following files from `Sources/InductiveKeyPath/` → `Sources/InductiveCasePath/`
   using `XcodeMV`:
   - `InductiveCasePath.swift`
   - `InductiveCasePath+Components.swift`
   - `InductiveCasePath+Equatable.swift`
   - `InductiveCasePath+Hashable.swift`

3. Read `Sources/InductiveKeyPath/Macros.swift`. Identify the `@Prism` macro declaration
   (and any related prism `#`-macros if present). Extract those declarations into a new
   `Sources/InductiveCasePath/Macros.swift`. Leave only the `@Inductive`-family and
   `#inductive`/`#keypath` declarations in `Sources/InductiveKeyPath/Macros.swift`.

4. Add the `InductiveCasePath` target to `Package.swift` as a library product and target:

   ```swift
   // In products:
   .library(
       name: "InductiveCasePath",
       targets: ["InductiveCasePath"]
   ),

   // In targets:
   .target(
       name: "InductiveCasePath",
       dependencies: [
           "OpticsMacros",
           "TypeFamilies",
       ],
       swiftSettings: strict
   ),
   ```

5. Update the `InductiveKeyPath` target in `Package.swift` — it no longer depends on
   `InductiveCasePathMacros` for prism syntax (it already depends on `OpticsMacros`);
   verify its dependency list is clean.

6. Grep all files under `Sources/InductiveCasePath/` for `import InductiveKeyPath` and
   replace with the correct imports (`import TypeFamilies`, `import OpticsMacros` as
   needed). The files being moved should not import their old parent target.

7. Run `XcodeRefreshCodeIssuesInFile` on all files in `InductiveCasePath/` and on
   `InductiveKeyPath/Macros.swift`.

8. Run `BuildProject`. Confirm zero errors and zero warnings.

### Checklist

- [x] `Sources/InductiveCasePath/` contains the four type files plus `Macros.swift`
- [x] `Sources/InductiveKeyPath/` no longer contains any `InductiveCasePath` files
- [x] `InductiveKeyPath/Macros.swift` contains only lens-side macro declarations
- [x] `Package.swift` exports `InductiveCasePath` as a library product
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] All tests pass (`RunAllTests`)
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 3 — `CasePathAlgebra` + `OpticsAlgebra` Targets

### Goal

Create `CasePathAlgebra` (prism-side algebra) and `OpticsAlgebra` (mixed-path operators)
targets, stripping `KeyPathAlgebra` down to lens-only algebra.

### Interfaces

- **Consumes:** `InductiveKeyPath` (Phase 2), `InductiveCasePath` (Phase 2), `OpticsMacros` (Phase 1)
- **Produces:** `CasePathAlgebra` target, `OpticsAlgebra` target

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Create `Sources/CasePathAlgebra/` and `Sources/OpticsAlgebra/` directories.

2. Move `Sources/KeyPathAlgebra/PrismPathAlgebra.swift` →
   `Sources/CasePathAlgebra/PrismPathAlgebra.swift` using `XcodeMV`.

3. Move `Sources/KeyPathAlgebra/MixedPathAlgebra.swift` →
   `Sources/OpticsAlgebra/MixedPathAlgebra.swift` using `XcodeMV`.

4. Read `Sources/KeyPathAlgebra/AttachedMacros.swift`. If it contains `@Prism`-related
   attached macro re-declarations (e.g., `public macro Prism(...)`), extract those into
   `Sources/CasePathAlgebra/AttachedMacros.swift` and remove them from the original file.

5. Read `Sources/KeyPathAlgebra/Exports.swift`. Remove any `@_exported import` lines that
   re-export prism-related modules. Add a comment indicating consumers should now
   `import CasePathAlgebra` or `import OpticsAlgebra` for those symbols.

6. Add `CasePathAlgebra` and `OpticsAlgebra` targets and products to `Package.swift`:

   ```swift
   // In products:
   .library(
       name: "CasePathAlgebra",
       targets: ["CasePathAlgebra"]
   ),
   .library(
       name: "OpticsAlgebra",
       targets: ["OpticsAlgebra"]
   ),

   // In targets:
   .target(
       name: "CasePathAlgebra",
       dependencies: [
           "InductiveCasePath",
           "OpticsMacros",
           "TypeFamilies",
       ],
       swiftSettings: strict
   ),
   .target(
       name: "OpticsAlgebra",
       dependencies: [
           "KeyPathAlgebra",
           "CasePathAlgebra",
       ],
       swiftSettings: strict
   ),
   ```

7. Update imports in the moved files:
   - `CasePathAlgebra/PrismPathAlgebra.swift`: replace `import KeyPathAlgebra` with
     `import InductiveCasePath` (and `import TypeFamilies` if needed).
   - `OpticsAlgebra/MixedPathAlgebra.swift`: replace module imports as needed; it may
     simply `import KeyPathAlgebra` and `import CasePathAlgebra` (both are now
     dependencies of `OpticsAlgebra`).

8. Run `XcodeRefreshCodeIssuesInFile` on all changed files.

9. Run `BuildProject`. Confirm zero errors and zero warnings.

### Checklist

- [x] `Sources/CasePathAlgebra/` contains `PrismPathAlgebra.swift` (and `AttachedMacros.swift` if split)
- [x] `Sources/OpticsAlgebra/` contains `MixedPathAlgebra.swift`
- [x] `Sources/KeyPathAlgebra/` contains no prism or mixed-path files
- [x] `KeyPathAlgebra/Exports.swift` re-exports only lens-side modules
- [x] `Package.swift` exports `CasePathAlgebra` and `OpticsAlgebra` as library products
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] All tests pass (`RunAllTests`)
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — Tests, Examples, and Products

### Goal

Add new test targets mirroring the new library targets, update existing test and example
target dependencies, and verify the full test suite passes.

### Interfaces

- **Consumes:** `InductiveCasePath`, `CasePathAlgebra`, `OpticsAlgebra` (all from Phase 3)
- **Produces:** `InductiveCasePathTests`, `CasePathAlgebraTests` test targets; updated `TestFixtures`, `ExampleModels`, example executables

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Update `Tests/TestFixtures/` dependencies in `Package.swift`. `TestFixtures` currently
   depends on `KeyPathAlgebra`; if any fixture types use `InductiveCasePath` or
   `CasePathAlgebra` symbols, add those dependencies:

   ```swift
   .target(
       name: "TestFixtures",
       dependencies: ["KeyPathAlgebra", "CasePathAlgebra"],  // add CasePathAlgebra if needed
       path: "Tests/TestFixtures",
       swiftSettings: strict
   ),
   ```

2. Audit `Tests/InductiveKeyPathTests/` for any test files that test `InductiveCasePath`
   types directly. Move those files to a new `Tests/InductiveCasePathTests/` directory.

3. Audit `Tests/KeyPathAlgebraTests/` for any test files that test `PrismPathAlgebra` or
   `MixedPathAlgebra` directly. Move prism files to `Tests/CasePathAlgebraTests/`; move
   mixed-path files to `Tests/CasePathAlgebraTests/` as well (or create a separate
   `OpticsAlgebraTests/` directory if the volume warrants it).

4. Add new test targets to `Package.swift`:

   ```swift
   .testTarget(
       name: "InductiveCasePathTests",
       dependencies: [
           "InductiveCasePath",
           "TestFixtures",
       ],
       swiftSettings: strict
   ),

   .testTarget(
       name: "CasePathAlgebraTests",
       dependencies: [
           "CasePathAlgebra",
           "OpticsAlgebra",
           "ExampleModels",
           "TestFixtures",
       ],
       swiftSettings: strict
   ),
   ```

5. Update `InductiveMacroTests` dependencies — it already had its `import` updated in
   Phase 1; confirm `Package.swift` lists `OpticsMacros` (not `InductiveKeyPathMacros`).

6. Update `ExampleModels` in `Package.swift` — it currently depends on `KeyPathAlgebra`.
   Add `CasePathAlgebra` and/or `OpticsAlgebra` if `PrismConformances.swift` references
   prism algebra operators:

   ```swift
   .target(
       name: "ExampleModels",
       dependencies: ["KeyPathAlgebra", "CasePathAlgebra"],
       path: "Sources/ExampleModels",
       swiftSettings: strict
   ),
   ```

7. Update `KeyPathAlgebraExamples` and `InductiveKeyPathExamples` dependencies in
   `Package.swift` as needed — add `OpticsAlgebra` if any example source uses mixed-path
   operators.

8. Run `RunAllTests`. All tests must pass. Any failures indicate a missed import or
   dependency — fix before proceeding.

9. Run the example executables to confirm they build and run:
   - `InductiveKeyPathExamples`
   - `KeyPathAlgebraExamples`

### Checklist

- [x] `Tests/InductiveCasePathTests/` exists with migrated prism type tests
- [x] `Tests/CasePathAlgebraTests/` exists with migrated prism algebra tests
- [x] `InductiveKeyPathTests` and `KeyPathAlgebraTests` contain only lens-side tests
- [x] `TestFixtures` dependency list updated
- [x] `ExampleModels` dependency list updated
- [x] Both example executables build and run without errors
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] All tests pass (`RunAllTests`)
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 5 — Exports, Docs, CHANGELOG

### Goal

Finalise the public API surface, update documentation, and record the CHANGELOG entry.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Audit `Sources/InductiveCasePath/`, `Sources/CasePathAlgebra/`, and
   `Sources/OpticsAlgebra/` — add `public` to any type/member that belongs in the public
   API and was `public` in its previous location.

2. Add or update DocC documentation comments on all new public symbols introduced by the
   moves (primarily ensuring module-level landing page comments are accurate for each new
   target).

3. Fix any references in `Vision.md` or `VisionSupplement.md` that name old target names
   (`InductiveKeyPathMacros`, or descriptions that imply prism types live in
   `InductiveKeyPath`).

4. Add an entry to `Evolution.md` (or create an "Import Path Migration" section):
   > **Do not** `import InductiveKeyPath` for prism types. Import `InductiveCasePath`
   > for `InductiveCasePath` and `InductiveCasePathElement`; import `CasePathAlgebra`
   > for `PrismPathAlgebra` operators; import `OpticsAlgebra` for mixed-path operators.

5. Run `/context-review`; resolve all Must-fix items before proceeding.

6. Add a CHANGELOG entry:

   ```markdown
   ## [0.2.3] — Structural: Parallel Target Hierarchy

   ### Added
   - `InductiveCasePathSyntax` target: prism-specific SwiftSyntax helpers
   - `InductiveCasePath` target and library product: `InductiveCasePath`, `InductiveCasePathElement`
   - `CasePathAlgebra` target and library product: `PrismPathAlgebra` operators
   - `OpticsAlgebra` target and library product: mixed lens/prism operators (`>=~?`, `<=~?`, etc.)
   - `InductiveCasePathTests` test target
   - `CasePathAlgebraTests` test target

   ### Changed
   - `InductiveKeyPathMacros` renamed to `OpticsMacros`; hosts both `@Inductive` and `@Prism`
   - `InductiveKeyPath` target now contains only lens-side types
   - `KeyPathAlgebra` target now contains only lens-side algebra
   - `InductiveKeyPathSyntax` target now contains only lens-side syntax helpers

   ### Removed
   - `InductiveKeyPathMacros` target (replaced by `OpticsMacros`)
   - Prism types from `InductiveKeyPath` (moved to `InductiveCasePath`)
   - Prism algebra from `KeyPathAlgebra` (moved to `CasePathAlgebra`)
   - Mixed-path algebra from `KeyPathAlgebra` (moved to `OpticsAlgebra`)

   ### Breaking
   - Callers that `import InductiveKeyPath` for `InductiveCasePath` types must now `import InductiveCasePath`
   - Callers that `import KeyPathAlgebra` for prism operators must now `import CasePathAlgebra`
   - Callers that `import KeyPathAlgebra` for mixed-path operators must now `import OpticsAlgebra`
   - `import InductiveKeyPathMacros` must be replaced with `import OpticsMacros`
   ```

### Checklist

- [x] All new public symbols have DocC comments
- [x] `Vision.md` / `VisionSupplement.md` reflect current target names (no stale names)
- [x] `Evolution.md` updated with import path migration note
- [x] `/context-review` run; all Must-fix items resolved
- [x] CHANGELOG entry added covering all four phases
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 6 — Commit & Tag

### Goal

Create the `0.2.3` release commit and annotated tag.

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree is clean.
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan 2.3 · Phase 6 — Commit & Tag

   Separates all InductiveCasePath and @Prism work into a parallel target
   hierarchy matching the InductiveKeyPath side. Introduces InductiveCasePath,
   CasePathAlgebra, OpticsAlgebra, and InductiveCasePathSyntax targets; renames
   InductiveKeyPathMacros to OpticsMacros. No new optic functionality.

   Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
   ```

4. Tag:

   ```bash
   git tag -a 0.2.3 -m "Plan 2.3 complete — parallel InductiveCasePath target hierarchy"
   git log --oneline -1   # confirm tag lands on correct commit
   ```

5. Push branch and tag; open PR against `master`; invoke `gh-pr-review`; merge via
   `gh-pr-merge`.

### Checklist

- [x] Working tree clean
- [x] Commit created with correct message format
- [x] Tag `0.2.3` on HEAD
- [x] `git describe --tags HEAD` == `0.2.3`
- [x] PR open against `master`
- [x] `gh-pr-review` passed
- [x] PR merged via `gh-pr-merge`; tag confirmed on `master`

---

## Open Questions

None — all design decisions were resolved during the Plan 2.3 interview.
