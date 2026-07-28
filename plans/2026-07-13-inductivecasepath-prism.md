# InductiveKeyPath — Plan 2: InductiveCasePath + @Prism

> **Landed:** 0.2.0
> **Version target:** `0.2.0`
> **Depends on:** `0.1.0`

## Overview

Plan 1 established the prism **protocol layer**: `CaseKeyPath`, `CasePathable`,
`PrismTypes`, and the pure-prism path algebra. All conformances were hand-written;
no macro generated them.

Plan 2 completes the stack in three directions:

1. **`InductiveCasePath<Root, Next, Value>`** — the value-level parallel to
   `InductiveKeyPath` for enum cases. It is the free morphism in the Kleisli(Maybe)
   category, preserving the first-hop enum type `Next` and enabling runtime pattern
   matching, composition, and path algebra on sum types.

2. **`@Prism` macro** — generates all three layers from a single annotation on an
   enum: `CasePathable` + `AllCasePaths` conformance (Layer 1, normalization),
   `Prisms` namespace with `InductiveCasePath` statics (Layer 2, value-level paths),
   and `PrismTypes`-conforming node structs inside `Prisms` (Layer 3, type-level algebra).

3. **Mixed-path algebra operators** — `>=~?`, `<=~?`, `>~?`, `<~?`, `~=?`, and
   `classifyMixed` for any two `OpticPathTypes` conformers regardless of family (lens,
   prism, or future affine). These operators may be revised in Plan 3 once
   `AffineTypes` is in scope.

### Delivered vs. deferred

| | Plan 1 end state | Plan 2 end state |
|---|---|---|
| Lenses | `InductiveKeyPath`, `LensTypes`, `@Inductive` macro, full algebra | Unchanged |
| Prisms | `CaseKeyPath`, `CasePathable`, `PrismTypes`, hand-written conformances, pure-prism algebra | `InductiveCasePath`, `@Prism` macro, `Prisms` namespace, generated conformances |
| Traversals | deferred | deferred |
| Mixed algebra | deferred | `>=~?` / `<=~?` / `classifyMixed` provisional operators for any two `OpticPathTypes` conformers |

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | **Housekeeping** | Commit uncommitted Plan 1 changes; retag `0.1.0` |
| 1 | **InductiveCasePath Type** | `InductiveCasePathElement` protocol + `InductiveCasePath` enum |
| 2 | **Equatable + Hashable** | Type-erasure-aware equality and hashing |
| 3 | **componentKeyPaths** | SPI components with cut-elimination |
| 4 | **Prisms Namespace — Hand-Written** | Validate `Prisms` design against `OrgUnit` and `NetworkError` |
| 5 | **@Prism Macro** | Full three-layer generation replacing hand-written conformances |
| 6 | **Mixed-Path Algebra** | `>=~?` / `<=~?` / `~=?` for any two `OpticPathTypes` |
| 7 | **Test Suite** | Q1–Q8 laws, macro expansion tests, mixed algebra tests |
| 8 | **Exports, Docs, CHANGELOG** | Public API surface, DocC, Vision.md fix, skills, CLAUDE.md |
| 9 | **Commit & Tag** | Single commit; annotated tag `0.2.0` |

---

## Architectural Notes

### A. `Prisms` Namespace — Not `Cases`

The primary design decision for Plan 2 (resolved in planning) is that Layer 2
InductiveCasePath statics live in **`OrgUnit.Prisms`**, not `OrgUnit.Cases`.

`CasePathable` adds `typealias Cases = Case<Self>` to all conforming types. For
`OrgUnit: CasePathable`, this makes `OrgUnit.Cases = Case<OrgUnit>` — the ROOT TYPE
for key path expressions like `\OrgUnit.Cases.division`. Adding an `enum Cases { }`
would shadow this typealias, breaking all `CaseKeyPath` syntax throughout the codebase.

The `Prisms` name is unambiguous and semantically correct (these are prism paths).
`OrgUnit.Prisms.division` is the `InductiveCasePath` value; `OrgUnit.Prisms.DivisionNode`
is the `PrismTypes`-conforming node struct.

**Impact on Vision.md**: The `@Prism` example in Vision.md §"InductiveCasePath"
(and the Plan 2 roadmap entry) both show `enum Cases { }` — this is the original
draft, written before the namespace conflict was discovered. Phase 8 corrects these
to `enum Prisms { }`.

### B. Layer 3 Naming Convention — `Node` Suffix

`PrismTypes`-conforming node structs are nested inside the `Prisms` enum and named
`{PascalCase(caseName)}Node`:

```swift
OrgUnit.Prisms.DivisionNode      // for case division(Division)
OrgUnit.Prisms.ContractorNode    // for case contractor(String)
OrgUnit.Prisms.InactiveNode      // for case inactive
```

The `Node` suffix avoids a self-reference trap: if the struct were named `Division`,
writing `typealias Value = Division` inside it would resolve to `OrgUnit.Prisms.Division`
(itself) rather than the standalone `Division` struct. This is not a style choice — it
is required for correctness. The suffix also signals "this is a point in the optic graph"
rather than a domain type.

### C. `@Prism` Macro Scope and Generated Structure

`@Prism` is a new `@attached(member, extension)` macro defined in `Macros.swift` and
implemented as `PrismAttachedMacro: ExtensionMacro, MemberMacro` in
`InductiveKeyPathMacros`. Applied to an enum, it generates three layers:

```swift
@Prism
enum OrgUnit { case division(Division); case contractor(String); case inactive }

// ── Layer 1 ───────────────────────────────────────────────────────────────
extension OrgUnit: CasePathable {
    public struct AllCasePaths {
        public var division:   CaseKeyPath<OrgUnit, Division> { \OrgUnit.Cases.division }
        public var contractor: CaseKeyPath<OrgUnit, String>   { \OrgUnit.Cases.contractor }
        public var inactive:   CaseKeyPath<OrgUnit, Void>     { \OrgUnit.Cases.inactive }
    }
    public static var allCasePaths: AllCasePaths { .init() }
}

// ── Layer 2 + 3 ───────────────────────────────────────────────────────────
extension OrgUnit {
    public enum Prisms {

        // Layer 2 — InductiveCasePath statics (camelCase = value)
        public static let division:   InductiveCasePath<OrgUnit, Never, Division> =
            .leaf(\OrgUnit.Cases.division)
        public static let contractor: InductiveCasePath<OrgUnit, Never, String>   =
            .leaf(\OrgUnit.Cases.contractor)
        public static let inactive:   InductiveCasePath<OrgUnit, Never, Void>     =
            .leaf(\OrgUnit.Cases.inactive)

        // Layer 3 — PrismTypes node structs (PascalCase + Node suffix = type)
        public struct DivisionNode: PrismTypes {
            public typealias Root        = OrgUnit
            public typealias Predecessor = OrgUnit
            public typealias Value       = Division      // standalone struct, no conflict
            public static var caseStep: CaseKeyPath<OrgUnit, Division> {
                \OrgUnit.Cases.division
            }
            public static var components: [AnyKeyPath] { [caseStep] }
        }
        public struct ContractorNode: PrismTypes {
            public typealias Root        = OrgUnit
            public typealias Predecessor = OrgUnit
            public typealias Value       = String
            public static var caseStep: CaseKeyPath<OrgUnit, String> {
                \OrgUnit.Cases.contractor
            }
            public static var components: [AnyKeyPath] { [caseStep] }
        }
        public struct InactiveNode: PrismTypes {
            public typealias Root        = OrgUnit
            public typealias Predecessor = OrgUnit
            public typealias Value       = Void
            public static var caseStep: CaseKeyPath<OrgUnit, Void> {
                \OrgUnit.Cases.inactive
            }
            public static var components: [AnyKeyPath] { [caseStep] }
        }
    }
}
```

The macro handles three case shapes:

- **Single-value** (`case division(Division)`) → `Value = Division`
- **Multi-value** (`case serverError(Int, String)`) → `Value = (Int, String)` (tuple)
- **Zero-value** (`case inactive`) → `Value = Void`

### D. `InductiveCasePath` Lives in the `InductiveKeyPath` Module

`InductiveCasePath.swift` is added to `Sources/InductiveKeyPath/`, alongside
`InductiveKeyPath.swift`. This mirrors the existing module structure:

- `TypeFamilies` — protocol families (`CaseKeyPath`, `CasePathable`, `PrismTypes`)
- `InductiveKeyPath` — concrete inductive types (`InductiveKeyPath`, `InductiveCasePath`)
- `KeyPathAlgebra` — algebra operators (lens, prism, mixed)

`InductiveCasePath` depends on `CaseKeyPath` from `TypeFamilies`; the `InductiveKeyPath`
module already imports `TypeFamilies`, so no `Package.swift` changes are needed.

### E. Kleisli Composition and componentKeyPaths

`InductiveCasePath` lives in **Kleisli(Maybe)**, not **Swft**. Key consequences:

- **Identity**: The identity morphism in Kleisli(Maybe) is `Optional(a)` — the unit of the
  `Optional` monad. At the `CaseKeyPath` level there is no natural "identity case key path"
  analogous to `\.self`. Cut-elimination for `InductiveCasePath` therefore applies only to
  explicit `\.self`-rooted hops inserted via identity patterns; in practice, case path
  components arrays never have identity elements to cut.
- **`Q1` composition invariant**: For `.branch(caseKeyPath: ck, child: tail)`:
  `cp.preview(root) == ck.extract(root).flatMap { tail.preview($0) }` — the Kleisli
  law that parallels the lens `P1` composition invariant.
- **`preview` and `review`**: `InductiveCasePath` supports `preview(_ root: Root) -> Value?`
  (Kleisli evaluation) and `review(_ value: Value) -> Root` (embed/inject). These are
  not stored; they are computed from `componentKeyPaths` via Kleisli composition.

### F. Mixed-Path Operators

`>=~?`, `<=~?`, `>~?`, `<~?`, `~=?`, and `classifyMixed` extend path comparison to
**any two `OpticPathTypes` conformers** (regardless of family). They compare the
`components: [AnyKeyPath]` arrays using the same prefix logic as the pure operators,
returning `KeyPathRelationship?` where `nil` signals the comparison cannot be made
(e.g., different root types). When components arrays mix `KeyPath` and `CaseKeyPath`
elements, `AnyKeyPath` equality is used — a `KeyPath<A,B>` never equals a
`CaseKeyPath<A,B>` (= `KeyPath<Case<A>, Case<B>>`), so cross-family paths with
different step types at the same position will be classified `.unrelated`. This is
correct: Plan 3 introduces `AffineTypes` as the proper structure for mixed-step paths.

The `?` suffix on the five comparison operators signals "these may be revised when
Plan 3 introduces `AffineTypes`". The coordinator function is named `classifyMixed`
(not `classify?`) because Swift identifiers cannot contain `?`. All are added to
`KeyPathAlgebra/MixedPathAlgebra.swift`.

`classifyMixed` returns `KeyPathRelationship?` — currently unreachable under the
`where L.Root == R.Root` constraint, but reserved for future relaxation of that
constraint when `AffineTypes` enables cross-root comparisons. The `guard let` in
each operator is forward-compatible scaffolding.

### G. Replacing Hand-Written Conformances

Phase 5 replaces the six hand-written structs in `ExampleModels/PrismConformances.swift`
with `@Prism`-generated ones. The old names (`OrgUnitDivision`, `NetworkErrorTimeout`, etc.)
become `OrgUnit.Prisms.DivisionNode`, `NetworkError.Prisms.TimeoutNode`, etc.

`PrismProtocolTests.swift` must be updated in Phase 7 to use the new names. Until Phase 5
is complete, tests continue to use the old hand-written types.

---

## Phase 0 — Housekeeping

### Goal

Commit the 38 modified and 2 deleted files that accumulated during Plan 1 sessions
but were never staged, then move the `0.1.0` annotated tag to include them. These
changes (extended doc sections in `Vision.md`, `VisionSupplement.md`,
`GeneralizedAlgebraicDataTypes.md`; style and formatting cleanup in all `.swift` files;
deletion of the duplicate `InductiveTypes.swift` and the stale `prism-usage.md` command)
are logically Plan 1 work and belong under the `0.1.0` milestone.

### Prerequisites

- All Plan 1 phases marked `[x]` in `Plan1.md`
- `git log --oneline -1` shows `e9cb853 Plan 1 · Phase 9 — Commit & Tag`
- Tag `0.1.0` exists and points to `e9cb853`

### Steps

1. Run `git status` and confirm the expected working-tree changes match the list
   in the git status section of CLAUDE.md for this session.

2. Stage all changes. Do **not** use `git add -A`; stage by file group:

   ```bash
   # Documentation
   git add Vision.md VisionSupplement.md GeneralizedAlgebraicDataTypes.md
   # Deleted files
   git add Sources/InductiveKeyPath/InductiveTypes.swift
   git add .claude/commands/prism-usage.md
   # All modified .swift source files — use git status output to enumerate
   git add Sources/ Tests/
   ```

3. Commit:

   ```text
   Plan 1 · Documentation groundwork (retrospective)

   Commit 38 modified and 2 deleted files produced during Plan 1 sessions
   but not staged before the Phase 9 tag. Extended doc sections: Vision.md
   (InductiveCasePath value-level design), VisionSupplement.md (§§10–13
   Kleisli category and mixed-path algebra), GeneralizedAlgebraicDataTypes.md
   (§§5.3–5.10 prism/lens/traversal macro projections). Style and formatting
   cleanup across all .swift source files. Removed duplicate InductiveTypes.swift
   (redundant with TypeFamilies/InductiveTypes.swift) and stale prism-usage.md
   command.

   Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
   ```

4. Move the `0.1.0` tag to the new HEAD commit:

   ```bash
   git tag -d 0.1.0
   git tag -a 0.1.0 HEAD -m "Plan 1 complete — Prism Protocol Layer (including documentation groundwork)"
   ```

5. Verify:

   ```bash
   git log --oneline -3          # new commit should be HEAD
   git describe --tags HEAD      # should output: 0.1.0
   ```

### Checklist

- [x] `git status` confirms exactly the expected file set
- [x] All modified and deleted files staged
- [x] Commit created with the message above
- [x] `0.1.0` tag deleted and recreated on new commit
- [x] `git describe --tags HEAD` outputs `0.1.0`

---

## Phase 1 — `InductiveCasePath` Type

### Goal

Create `Sources/InductiveKeyPath/InductiveCasePath.swift` with the element protocol
and enum that parallel `InductiveKeyPath.swift`. No Equatable, Hashable, or
`componentKeyPaths` yet — those come in Phases 2 and 3.

### Prerequisites

- Phase 0 complete; working tree clean

### Steps

1. **Read `Sources/InductiveKeyPath/InductiveKeyPath.swift`** to confirm the exact
   shape of `InductiveKeyPathElement` and `InductiveKeyPath`, then mirror it exactly
   substituting `CaseKeyPath` for `KeyPath`.

2. **Create `Sources/InductiveKeyPath/InductiveCasePath.swift`**:

   ```swift
   import TypeFamilies

   // MARK: - InductiveCasePathElement

   public protocol InductiveCasePathElement<Root, Value>: Sendable {
       associatedtype Root
       associatedtype Value
       func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool
   }

   // MARK: - InductiveCasePath

   public enum InductiveCasePath<Root, Next, Value>: @unchecked Sendable, InductiveTypes {
       case leaf(CaseKeyPath<Root, Value>)
       case branch(
           caseKeyPath: CaseKeyPath<Root, Next>,
           child: any InductiveCasePathElement<Next, Value>
       )
   }

   // MARK: - Leaf initializer

   public extension InductiveCasePath where Next == Never {
       init(caseKeyPath: CaseKeyPath<Root, Value>) {
           self = .leaf(caseKeyPath)
       }
   }

   // MARK: - InductiveCasePathElement conformance

   extension InductiveCasePath: InductiveCasePathElement {
       public func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool {
           guard let other = other as? Self else { return false }
           return false
       }
   }
   ```

   Key points:
   - `InductiveCasePathElement` does NOT carry a `caseKeyPath` property because
     a `.branch` node's root-level extraction requires Kleisli composition, not a
     single key path. The protocol exists solely to enable the existential in `.branch`.
   - `InductiveCasePath: InductiveTypes` supplies the `Next` associated type for free.
   - `@unchecked Sendable` mirrors `InductiveKeyPath` — the existential child is
     `Sendable`-constrained via the protocol.
   - `isEqual(to:)` returns `false` as a compile-time-safe stub. Phase 2 Step 4
     replaces it with `return self == other` once `Equatable` is in place.

3. **Run `XcodeRefreshCodeIssuesInFile`** on the new file. Fix all errors before
   proceeding. Expected: zero issues (the file introduces no overloads yet).

4. **Run `BuildProject`**. Confirm zero errors and zero warnings.

### Checklist

- [x] `Sources/InductiveKeyPath/InductiveCasePath.swift` created
- [x] `InductiveCasePathElement<Root, Value>` protocol defined with `isEqual(to:)`
- [x] `InductiveCasePath<Root, Next, Value>` enum with `.leaf` and `.branch` cases
- [x] Leaf convenience initializer (`where Next == Never`) added
- [x] `InductiveCasePath: InductiveTypes` conformance in place
- [x] `InductiveCasePath: InductiveCasePathElement` conformance stub in place
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 2 — Equatable + Hashable

### Goal

Add `Equatable` and `Hashable` conformances to `InductiveCasePath`, mirroring the
existing `InductiveKeyPath+Equatable.swift` and `InductiveKeyPath+Hashable.swift`.
Type-erasure-aware equality is required because the `.branch` child is `any InductiveCasePathElement<Next, Value>` — Swift cannot synthesize `Equatable` across an existential.

### Prerequisites

- Phase 1 complete; `InductiveCasePath.swift` compiles cleanly

### Steps

1. **Read** `Sources/InductiveKeyPath/InductiveKeyPath+Equatable.swift` and
   `Sources/InductiveKeyPath/InductiveKeyPath+Hashable.swift` to understand the
   existing pattern.

2. **Create `Sources/InductiveKeyPath/InductiveCasePath+Equatable.swift`**, mirroring
   `InductiveKeyPath+Equatable.swift` exactly but substituting `InductiveCasePath`
   and `CaseKeyPath` for their lens counterparts:

   - The `.leaf(lhsCK) == .leaf(rhsCK)` case compares two `CaseKeyPath` values.
     Because `CaseKeyPath<Root, Value> = KeyPath<Case<Root>, Case<Value>>` and
     `KeyPath` is `Equatable`, this is `lhsCK == rhsCK` — standard key path equality.
   - The `.branch` case uses `child.isEqual(to: otherChild)` for the existential children.

3. **Create `Sources/InductiveKeyPath/InductiveCasePath+Hashable.swift`**, mirroring
   `InductiveKeyPath+Hashable.swift`. Hashing must align with extensional equality
   (`~=`) — hash from `componentKeyPaths`. Because `componentKeyPaths` is not yet
   available (Phase 3), use structural hashing (case + child hash) as a placeholder;
   add no marker comment. Phase 3 Step 5 replaces the structural hash with the
   canonical-form hash over `componentKeyPaths`.

4. **Update `InductiveCasePath.swift`'s `isEqual(to:)` stub** — replace `return false`
   with `return self == other` now that `Equatable` is defined.

5. **Run `XcodeRefreshCodeIssuesInFile`** on both new files and the updated
   `InductiveCasePath.swift`. Fix all errors.

6. **Run `BuildProject`**. Zero errors and zero warnings.

### Checklist

- [x] `InductiveCasePath+Equatable.swift` created
- [x] `InductiveCasePath+Hashable.swift` created with placeholder hash
- [x] `isEqual(to:)` stub removed; now delegates to `==`
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 3 — `componentKeyPaths`

### Goal

Implement the `componentKeyPaths: [AnyKeyPath]` property on `InductiveCasePath`,
conforming to the existing `_InductiveKeyPathComponents` SPI protocol. Update
`InductiveCasePath+Hashable.swift` to hash from the canonical sequence.

### Prerequisites

- Phase 2 complete; Equatable and Hashable compile

### Steps

1. **Read** `Sources/InductiveKeyPath/InductiveKeyPath.swift` and whichever file
   implements `_InductiveKeyPathComponents` conformance on `InductiveKeyPath`. Identify
   the cut-elimination rule: any `AnyKeyPath` equal to the identity key path `\.self`
   (typed `KeyPath<T, T>`) is omitted from the sequence.

   For `InductiveCasePath`, there is no natural identity `CaseKeyPath` in practice
   (no enum case projects the whole value back). Cut-elimination for case path
   components is therefore a no-op in almost all cases. Implement it faithfully
   anyway — the rule is "if the component erases to the same `AnyKeyPath` as
   `\Case<T>.self` for some `T`, omit it" — for forward compatibility.

2. **Add `_InductiveKeyPathComponents` conformance** to `InductiveCasePath`
   (in `InductiveCasePath.swift` or a new `InductiveCasePath+Components.swift`):

   ```swift
   @_spi(Internals)
   extension InductiveCasePath: _InductiveKeyPathComponents {
       public var componentKeyPaths: [AnyKeyPath] {
           switch self {
           case .leaf(let ck):
               return [ck]              // single CaseKeyPath; no identity to cut
           case .branch(let ck, let child):
               // child is any InductiveCasePathElement<Next, Value>
               // recurse via the SPI protocol
               if let childComponents = child as? any _InductiveKeyPathComponents {
                   return [ck] + childComponents.componentKeyPaths
               }
               // Fallback for non-SPI conformers (should not occur in practice)
               return [ck]
           }
       }
   }
   ```

   > **Note**: The `as? any _InductiveKeyPathComponents` cast on the existential child
   > is the same pattern used by `InductiveKeyPath`. If the pattern differs in the
   > current codebase, match what is there exactly.

3. **Add the `isSuperpath` / `isSubpath` named predicates** in the same extension
   or a separate `InductiveCasePath+Ordering.swift`, mirroring `InductiveKeyPath`:

   ```swift
   @_spi(Internals)
   public extension InductiveCasePath {
       func isSuperpath<N2, V2>(of other: InductiveCasePath<Root, N2, V2>) -> Bool {
           let lc = componentKeyPaths, rc = other.componentKeyPaths
           guard lc.count <= rc.count else { return false }
           return zip(lc, rc).allSatisfy { $0 == $1 }
       }
       func isSubpath<N2, V2>(of other: InductiveCasePath<Root, N2, V2>) -> Bool {
           other.isSuperpath(of: self)
       }
   }
   ```

4. **Add extensional matching (`~=`)** for `InductiveCasePath`:

   ```swift
   @_spi(Internals)
   public func ~= <Root, Next, V>(
       lhs: InductiveCasePath<Root, Next, V>,
       rhs: InductiveCasePath<Root, Next, V>
   ) -> Bool {
       lhs.componentKeyPaths == rhs.componentKeyPaths
   }
   public extension InductiveCasePath {
       static func ~= <N2>(lhs: Self, rhs: InductiveCasePath<Root, N2, Value>) -> Bool {
           lhs.componentKeyPaths == rhs.componentKeyPaths
       }
   }
   ```

5. **Update `InductiveCasePath+Hashable.swift`**: Replace the structural hash
   placeholder with the canonical-form hash over `componentKeyPaths`.

6. **Run `XcodeRefreshCodeIssuesInFile`** on all modified files. Fix all errors.

7. **Run `BuildProject`**. Zero errors and zero warnings.

### Checklist

- [x] `_InductiveKeyPathComponents` conformance added to `InductiveCasePath`
- [x] `.leaf` case: `componentKeyPaths == [ck]`
- [x] `.branch` case: `componentKeyPaths == [ck] + child.componentKeyPaths`
- [x] `isSuperpath(of:)` and `isSubpath(of:)` predicates added
- [x] Extensional `~=` (same-Next and cross-Next) added
- [x] `InductiveCasePath+Hashable.swift` updated to hash from `componentKeyPaths`
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — `Prisms` Namespace — Hand-Written

### Goal

Validate the `Prisms` namespace design by extending `PrismConformances.swift` with
hand-written `OrgUnit.Prisms` and `NetworkError.Prisms` structures. This phase does
**not** replace the existing hand-written `PrismTypes` structs (those are replaced in
Phase 5) — it adds the `Prisms` namespace alongside them as a design validation step.

### Prerequisites

- Phase 3 complete; `InductiveCasePath` fully functional (componentKeyPaths, ordering, ~=)

### Steps

1. **Read** `Sources/ExampleModels/PrismConformances.swift` to understand the current
   hand-written layout.

2. **Add the following to `PrismConformances.swift`** (after the existing content):

   ```swift
   // MARK: - OrgUnit.Prisms

   extension OrgUnit {
       public enum Prisms {
           // Layer 2 — InductiveCasePath statics
           public static let division: InductiveCasePath<OrgUnit, Never, Division> =
               .leaf(\OrgUnit.Cases.division)
           public static let contractor: InductiveCasePath<OrgUnit, Never, String> =
               .leaf(\OrgUnit.Cases.contractor)
           public static let inactive: InductiveCasePath<OrgUnit, Never, Void> =
               .leaf(\OrgUnit.Cases.inactive)

           // Layer 3 — PrismTypes node structs
           // Named {PascalCase(caseName)}Node to avoid conflict with associated value types
           // (e.g., struct Division inside OrgUnit.Prisms would shadow standalone Division type)
           public struct DivisionNode: PrismTypes {
               public typealias Root        = OrgUnit
               public typealias Predecessor = OrgUnit
               public typealias Value       = Division
               public static var caseStep: CaseKeyPath<OrgUnit, Division> {
                   \OrgUnit.Cases.division
               }
               public static var components: [AnyKeyPath] { [caseStep] }
           }
           public struct ContractorNode: PrismTypes {
               public typealias Root        = OrgUnit
               public typealias Predecessor = OrgUnit
               public typealias Value       = String
               public static var caseStep: CaseKeyPath<OrgUnit, String> {
                   \OrgUnit.Cases.contractor
               }
               public static var components: [AnyKeyPath] { [caseStep] }
           }
           public struct InactiveNode: PrismTypes {
               public typealias Root        = OrgUnit
               public typealias Predecessor = OrgUnit
               public typealias Value       = Void
               public static var caseStep: CaseKeyPath<OrgUnit, Void> {
                   \OrgUnit.Cases.inactive
               }
               public static var components: [AnyKeyPath] { [caseStep] }
           }
       }
   }

   // MARK: - NetworkError.Prisms

   extension NetworkError {
       public enum Prisms {
           public static let timeout: InductiveCasePath<NetworkError, Never, Duration> =
               .leaf(\NetworkError.Cases.timeout)
           public static let notFound: InductiveCasePath<NetworkError, Never, Void> =
               .leaf(\NetworkError.Cases.notFound)
           public static let serverError: InductiveCasePath<NetworkError, Never, (Int, String)> =
               .leaf(\NetworkError.Cases.serverError)

           public struct TimeoutNode: PrismTypes {
               public typealias Root        = NetworkError
               public typealias Predecessor = NetworkError
               public typealias Value       = Duration
               public static var caseStep: CaseKeyPath<NetworkError, Duration> {
                   \NetworkError.Cases.timeout
               }
               public static var components: [AnyKeyPath] { [caseStep] }
           }
           public struct NotFoundNode: PrismTypes {
               public typealias Root        = NetworkError
               public typealias Predecessor = NetworkError
               public typealias Value       = Void
               public static var caseStep: CaseKeyPath<NetworkError, Void> {
                   \NetworkError.Cases.notFound
               }
               public static var components: [AnyKeyPath] { [caseStep] }
           }
           public struct ServerErrorNode: PrismTypes {
               public typealias Root        = NetworkError
               public typealias Predecessor = NetworkError
               public typealias Value       = (Int, String)
               public static var caseStep: CaseKeyPath<NetworkError, (Int, String)> {
                   \NetworkError.Cases.serverError
               }
               public static var components: [AnyKeyPath] { [caseStep] }
           }
       }
   }
   ```

3. **Run `XcodeRefreshCodeIssuesInFile`** on `PrismConformances.swift`. Investigate
   any type-resolution errors immediately — they signal design problems with the
   `Prisms` namespace or the `Node` naming convention that must be fixed before Phase 5.

4. **Manually verify** by reading through and confirming:
   - `OrgUnit.Prisms.division` is an `InductiveCasePath<OrgUnit, Never, Division>`
   - `OrgUnit.Prisms.DivisionNode.self` compiles as a `PrismTypes` metatype
   - `OrgUnit.Prisms.DivisionNode.caseStep` returns `\OrgUnit.Cases.division`
   - `OrgUnit.Prisms.DivisionNode.components` contains exactly one `AnyKeyPath`

5. **Run `BuildProject`**. Zero errors and zero warnings. Existing 148/148 tests still pass.

### Checklist

- [x] `OrgUnit.Prisms` extension added (Layer 2 statics + Layer 3 node structs)
- [x] `NetworkError.Prisms` extension added (Layer 2 statics + Layer 3 node structs)
- [x] `DivisionNode`, `ContractorNode`, `InactiveNode` all compile as `PrismTypes`
- [x] `TimeoutNode`, `NotFoundNode`, `ServerErrorNode` all compile as `PrismTypes`
- [x] All six InductiveCasePath statics are `.leaf(...)` with correct type signatures
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 5 — `@Prism` Macro

### Goal

Implement the `@Prism` attached macro that generates all three layers from an enum
annotation, then apply it to `NetworkError` and `OrgUnit`, replacing the hand-written
conformances from Plan 1 and the Phase 4 validation stubs.

### Prerequisites

- Phase 4 complete; hand-written `Prisms` namespace validated and compiling
- Familiarity with `InductiveAttachedMacro.swift` (the pattern `@Prism` follows)

### Steps

1. **Read `Sources/InductiveKeyPathMacros/InductiveAttachedMacro.swift`** in full to
   understand the `ExtensionMacro + MemberMacro` pattern, how SwiftSyntax is used to
   inspect struct properties, and how extensions are generated. `@Prism` follows the
   same structure but inspects `EnumCaseDeclSyntax` instead of stored properties.

2. **Add the macro declaration to `Sources/InductiveKeyPath/Macros.swift`**:

   ```swift
   @attached(
       member,
       names: named(AllCasePaths), named(allCasePaths), named(Prisms)
   )
   @attached(extension, conformances: CasePathable)
   public macro Prism() = #externalMacro(
       module: "InductiveKeyPathMacros",
       type: "PrismAttachedMacro"
   )
   ```

3. **Create `Sources/InductiveKeyPathMacros/PrismAttachedMacro.swift`** implementing
   `PrismAttachedMacro: ExtensionMacro, MemberMacro`.

   The macro must:

   **a. Parse enum cases** from the attached declaration using:

   ```swift
   // Collect all EnumCaseDeclSyntax → EnumCaseElementSyntax pairs
   // Extract: caseName (identifier), associatedValue type (or Void if absent)
   ```

   **b. Generate Layer 1 (`ExtensionMacro`)** — `CasePathable` conformance extension:

   ```swift
   // extension {TypeName}: CasePathable {
   //     public struct AllCasePaths {
   //         public var {caseName}: CaseKeyPath<{TypeName}, {ValueType}> {
   //             \{TypeName}.Cases.{caseName}
   //         }
   //     }
   //     public static var allCasePaths: AllCasePaths { .init() }
   // }
   ```

   **c. Generate Layer 2 + 3 (`MemberMacro`)** — `Prisms` enum as a member:

   ```swift
   // public enum Prisms {
   //     // Layer 2 — one static let per case
   //     public static let {caseName}: InductiveCasePath<{TypeName}, Never, {ValueType}> =
   //         .leaf(\{TypeName}.Cases.{caseName})
   //
   //     // Layer 3 — one struct per case
   //     public struct {PascalCase(caseName)}Node: PrismTypes {
   //         public typealias Root        = {TypeName}
   //         public typealias Predecessor = {TypeName}
   //         public typealias Value       = {ValueType}
   //         public static var caseStep: CaseKeyPath<{TypeName}, {ValueType}> {
   //             \{TypeName}.Cases.{caseName}
   //         }
   //         public static var components: [AnyKeyPath] { [caseStep] }
   //     }
   // }
   ```

   **d. Handle the three case shapes:**
   - Zero-value (`case inactive`): `ValueType = Void`; key path syntax: `\{T}.Cases.{n}` → `CaseKeyPath<T, Void>`
   - Single-value (`case division(Division)`): `ValueType = Division`
   - Multi-value (`case serverError(Int, String)`): `ValueType = (Int, String)` (tuple — express as a `TupleTypeSyntax`)

   **e. Apply the `Node` suffix rule** consistently for Layer 3 struct names
   (`{PascalCase(caseName)}Node`), regardless of whether the associated value type
   name matches the case name.

4. **Add `PrismAttachedMacro` to the `@_exported` plugin registration** in the macros
   target's `@main` struct or wherever `InductiveAttachedMacro` is registered.

5. **Apply `@Prism` to example types** in `Sources/ExampleModels/Models.swift`:

   ```swift
   @Prism
   public enum NetworkError: Error, Sendable { ... }

   @Prism
   public enum OrgUnit: Sendable { ... }
   ```

6. **Remove all hand-written content from `Sources/ExampleModels/PrismConformances.swift`**
   that `@Prism` now generates:
   - The CasePathable extensions for `NetworkError` and `OrgUnit` (Layer 1)
   - The six hand-written `PrismTypes` structs (`OrgUnitDivision`, `NetworkErrorTimeout`, etc.)
   - The Phase 4 validation stubs (`OrgUnit.Prisms`, `NetworkError.Prisms`)

   Keep any content NOT generated by `@Prism` (e.g., `AnyCasePath` instances if any).
   If the file is now empty, delete it and remove it from the package.

7. **Run `XcodeRefreshCodeIssuesInFile`** on `Models.swift`, `PrismConformances.swift`
   (or confirm its deletion), and `Macros.swift`. Fix all errors.

8. **Check macro expansion** by inspecting what the Swift compiler generates (via
   Xcode's "Expand Macro" action or `RunCodeSnippet`). Confirm Layer 1 and Layer 2
   match the canonical code in Architectural Note C above.

9. **Run `BuildProject`**. Zero errors and zero warnings.

> **If macro tests fail to compile**: Check that the generated `Prisms` enum member name
> is registered in the `names:` list of `@attached(member, names:)`. Unnamed generated
> members cause build failures under `-warnings-as-errors` if any warning fires.

### Checklist

- [x] `@Prism()` macro declared in `Macros.swift`
- [x] `PrismAttachedMacro.swift` created in `InductiveKeyPathMacros`
- [x] Layer 1 generation: `CasePathable` conformance + `AllCasePaths` struct
- [x] Layer 2 generation: `Prisms` enum with `InductiveCasePath` statics
- [x] Layer 3 generation: `{CaseName}Node: PrismTypes` structs inside `Prisms`
- [x] All three case shapes handled (zero, single, multi-value)
- [x] `@Prism` applied to `NetworkError` and `OrgUnit` in `Models.swift`
- [x] Hand-written Plan 1 conformances and Phase 4 stubs removed
- [x] Macro expansion inspected and matches the Architectural Note C canonical output
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 6 — Mixed-Path Algebra

### Goal

Add `>=~?`, `<=~?`, `>~?`, `<~?`, `~=?`, and `classifyMixed` for any two
`OpticPathTypes` conformers, regardless of whether they are `LensTypes` or `PrismTypes`.
These operators compare `components: [AnyKeyPath]` arrays using the same prefix logic as
the pure-family operators, returning `KeyPathRelationship?` where `nil` means the
comparison is not meaningful (different root types, or the operator contract is unclear
and deferred to Plan 3).

### Prerequisites

- Phase 5 complete; `@Prism` macro working and tests still green

### Steps

1. **Read `Sources/KeyPathAlgebra/PrismPathAlgebra.swift`** and identify the comment
   block that marks mixed operators as deferred to Plan 2. Note the exact signatures
   that were reserved.

2. **Read `Sources/KeyPathAlgebra/OpticPathAlgebra.swift`** for the pure-lens operator
   implementations to use as the template.

3. **Create `Sources/KeyPathAlgebra/MixedPathAlgebra.swift`**:

   ```swift
   import TypeFamilies
   import InductiveKeyPath

   // MARK: - Mixed-path comparison operators
   // Returns nil when the comparison cannot be determined; reserved for future
   // relaxation of the root-type constraint.

   public func classifyMixed<L: OpticPathTypes, R: OpticPathTypes>(
       _ lhs: L.Type, _ rhs: R.Type
   ) -> KeyPathRelationship? where L.Root == R.Root {
       let lc = L.components
       let rc = R.components
       if lc == rc { return .equal }
       if lc.count < rc.count, zip(lc, rc).allSatisfy({ $0 == $1 }) { return .superpath }
       if rc.count < lc.count, zip(rc, lc).allSatisfy({ $0 == $1 }) { return .subpath }
       return .unrelated
   }

   public func >=~? <L: OpticPathTypes, R: OpticPathTypes>(
       lhs: L.Type, rhs: R.Type
   ) -> Bool where L.Root == R.Root {
       guard let rel = classifyMixed(lhs, rhs) else { return false }
       return rel == .superpath || rel == .equal
   }

   public func <=~? <L: OpticPathTypes, R: OpticPathTypes>(
       lhs: L.Type, rhs: R.Type
   ) -> Bool where L.Root == R.Root {
       guard let rel = classifyMixed(lhs, rhs) else { return false }
       return rel == .subpath || rel == .equal
   }

   public func >~? <L: OpticPathTypes, R: OpticPathTypes>(
       lhs: L.Type, rhs: R.Type
   ) -> Bool where L.Root == R.Root {
       classifyMixed(lhs, rhs) == .superpath
   }

   public func <~? <L: OpticPathTypes, R: OpticPathTypes>(
       lhs: L.Type, rhs: R.Type
   ) -> Bool where L.Root == R.Root {
       classifyMixed(lhs, rhs) == .subpath
   }

   public func ~=? <L: OpticPathTypes, R: OpticPathTypes>(
       lhs: L.Type, rhs: R.Type
   ) -> Bool where L.Root == R.Root {
       classifyMixed(lhs, rhs) == .equal
   }
   ```

   > **Note**: The coordinator is named `classifyMixed` (not `classify?`) because
   > Swift identifiers cannot contain `?`. The `?` suffix is valid in operator syntax
   > (`>=~?` etc.) but not in plain function names.
   >
   > **Overload conflict check**: The pure-lens and pure-prism `>=~` operators are
   > constrained to `L: LensTypes` and `L: PrismTypes` respectively. The mixed
   > `>=~?` operators are constrained to `L: OpticPathTypes`. Since `LensTypes` and
   > `PrismTypes` both refine `OpticPathTypes`, there is a potential overload
   > ambiguity when calling `>=~?` with two `LensTypes` arguments. Guard against
   > this by confirming the Swift compiler resolves to the more-specific overload
   > (it should, per Swift's protocol overload specificity rules). If not, rename
   > the mixed operators to `>=~~`, `<=~~`, etc.

4. **Remove the deferred-to-Plan-2 comment block** from `PrismPathAlgebra.swift`.

5. **Run `XcodeRefreshCodeIssuesInFile`** on `MixedPathAlgebra.swift` and
   `PrismPathAlgebra.swift`. Fix all errors.

6. **Run `BuildProject`**. Zero errors and zero warnings.

### Checklist

- [x] `Sources/KeyPathAlgebra/MixedPathAlgebra.swift` created
- [x] `classifyMixed` implemented on any two `OpticPathTypes` with same Root
- [x] `>=~?`, `<=~?`, `>~?`, `<~?`, `~=?` implemented and delegating to `classifyMixed`
- [x] Deferred comment block removed from `PrismPathAlgebra.swift`
- [x] No overload conflicts with pure-lens or pure-prism operators confirmed
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 7 — Test Suite

### Goal

Add comprehensive tests for `InductiveCasePath` (formal properties Q1–Q8), `@Prism`
macro expansion, and mixed-path algebra. Update `PrismProtocolTests.swift` to use
the macro-generated type names from Phase 5.

### Prerequisites

- Phase 6 complete; full build passing

### Steps

1. **Update `Tests/KeyPathAlgebraTests/PrismProtocolTests.swift`** to replace the
   six old hand-written names with the `@Prism`-generated names:

   | Old name | New name |
   |---|---|
   | `OrgUnitDivision` | `OrgUnit.Prisms.DivisionNode` |
   | `OrgUnitContractor` | `OrgUnit.Prisms.ContractorNode` |
   | `OrgUnitInactive` | `OrgUnit.Prisms.InactiveNode` |
   | `NetworkErrorTimeout` | `NetworkError.Prisms.TimeoutNode` |
   | `NetworkErrorNotFound` | `NetworkError.Prisms.NotFoundNode` |
   | `NetworkErrorServerError` | `NetworkError.Prisms.ServerErrorNode` |

   All 31 existing tests should continue to pass after the rename.

2. **Create `Tests/InductiveKeyPathTests/InductiveCasePathTests.swift`** with:

   - **Q1 — Kleisli composition invariant**: For a hand-constructed `.branch` value,
     verify `cp.preview(root) == ck.extract(root).flatMap { child.preview($0) }`.
     (Construct a nested enum or a two-hop case path to test this.)

   - **Q2 — componentKeyPaths count**: Leaf path → count 1; branch path of depth 2
     → count 2.

   - **Q3 — componentKeyPaths decomposition**: For `.leaf(ck)`, components == `[ck]`.
     For `.branch(ck, child)`, components == `[ck] + child.componentKeyPaths`.

   - **Q4 — extensional matching**: Two independently constructed paths with the
     same component sequence are `~=`-equal and have equal hash values.

   - **Q5 — reflexivity**: `cp.isSuperpath(of: cp)` and `cp.isSubpath(of: cp)`.

   - **Q6 — proper prefix**: If `cp1` has a strictly shorter component sequence
     that is a prefix of `cp2`, then `cp1.isSuperpath(of: cp2)` and
     `cp2.isSubpath(of: cp1)`.

   - **Q7 — value coherence**: For any `root: Root`, Kleisli-composing the
     `componentKeyPaths` via `flatMap` yields the same result as `cp.preview(root)`.

   - **Q8 — leaf termination**: Paths constructed from a single case key path
     use the `.leaf` case; `componentKeyPaths.count == 1`.

   - **Prism Law 1** (preview-after-review): For each leaf path in `OrgUnit.Prisms`,
     verify `cp.preview(cp.review(value)) == value`.

   - **Prism Law 2** (review-after-preview): If `cp.preview(root) != nil`,
     verify `cp.review(cp.preview(root)!) == root`.

3. **Create `Tests/InductiveMacroTests/PrismMacroExpansionTests.swift`** with:

   - Macro expansion tests for `@Prism` using the `swift-macro-testing` library
     (already a dependency), parallel to `MacroExpansionTests.swift`.
   - Test the Layer 1 expansion (CasePathable + AllCasePaths) for a minimal enum.
   - Test the Layer 2 expansion (Prisms statics) for each case shape.
   - Test the Layer 3 expansion (node structs) for each case shape.
   - Test a zero-value case (`case inactive` → `Void`).
   - Test a multi-value case (`case serverError(Int, String)` → tuple).

4. **Create `Tests/KeyPathAlgebraTests/MixedPathAlgebraTests.swift`** with:

   - **Same-family**: `OrgUnit.Prisms.DivisionNode >=~? OrgUnit.Prisms.ContractorNode`
     → both should be `.unrelated` (different CaseKeyPath steps).
   - **Cross-family unrelated**: A `LensTypes` path from `Company` and a `PrismTypes`
     path from `Company` with no shared prefix → `.unrelated`.
   - **Same operator as pure versions**: For two pure-prism paths where `>=~?` and
     `>=~` are both applicable, confirm they return the same result.
   - **`classifyMixed` reflexivity**: Any path classified against itself → `.equal`.

5. **Run all tests via `BuildProject` + test runner**. Target: 180+ tests passing
   (148 from Plan 1 + Q1–Q8 + law tests + macro expansion + mixed algebra).

### Checklist

- [x] `PrismProtocolTests.swift` updated with new `Prisms.{Name}Node` references
- [x] All 31 pre-existing prism tests still pass
- [x] `InductiveCasePathTests.swift` created with Q1–Q8 and Prism Law 1 + 2 tests
- [x] `PrismMacroExpansionTests.swift` created covering all three layers and all case shapes
- [x] `MixedPathAlgebraTests.swift` created with cross-family and same-family tests
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] All tests pass
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 8 — Exports, Docs, CHANGELOG

### Goal

Finalize the public API surface, update `Vision.md` to fix the `Cases`/`Prisms`
inconsistency, update DocC, create the three skills recommended since Plan 1, and
clean up `CLAUDE.md`.

### Prerequisites

- Phase 7 complete; all tests pass

### Steps

#### 8a — Update `Vision.md`

The `@Prism` example in `Vision.md` §"InductiveCasePath — Value-Level Prism Structure"
currently shows `enum Cases { }` (the original draft). Correct it to `enum Prisms { }`:

1. In the Layer 2 code block (around line 680), change `enum Cases {` → `enum Prisms {`.
2. In the Plan 2 roadmap entry, change the phrase "in the `Cases` namespace" →
   "in the `Prisms` namespace".
3. Verify that all `\OrgUnit.Cases.division` references on the RHS of static
   `let` declarations remain unchanged — these refer to `OrgUnit.Cases` = `Case<OrgUnit>`
   (the typealias from `CasePathable`), which is correct.
4. Add `@Prism` to the "What the Macros Generate" section with the three-layer
   breakdown from Architectural Note C, referencing the `Prisms` namespace and `Node` suffix.

#### 8b — Exports

Verify that all new public types are accessible from their respective modules:

- `InductiveCasePath` and `InductiveCasePathElement` from `InductiveKeyPath`
- `>=~?`, `<=~?`, `classifyMixed` from `KeyPathAlgebra`
- `@Prism` macro from `InductiveKeyPath`

Check any `Exports.swift` or `@_exported` files that Plan 1 introduced. Add missing
entries. Run `BuildProject` to confirm no missing-symbol warnings.

#### 8c — DocC

Open `Sources/TypeFamilies/TypeFamilies.docc/TypeFamiliesProtocolStack.md` and add
an "InductiveCasePath — Free Kleisli Morphism" section, parallel to the existing
`InductiveKeyPath` section. Cover:

- The Kleisli(Maybe) ambient category
- `InductiveCasePath` enum structure (`.leaf` / `.branch`)
- `componentKeyPaths` and extensional equality (`~=`)
- Q1 and prism laws briefly

Add `InductiveCasePath` and `@Prism` to the topic group in the DocC catalog.

#### 8d — Create skills

Create three skill files that Plan 1 recommended but never implemented:

**`.claude/commands/prism-law-verifier.md`** — Guides verification of `AnyCasePath`
and `InductiveCasePath` round-trip prism laws (Law 1 and Law 2) for any `PrismTypes`
conformer. Includes: the law statements, how to call `preview` / `review` / `embed` /
`extract`, what failure modes to look for, and how to locate the relevant test group.

**`.claude/commands/optic-algebra-checker.md`** — Guides verification of path algebra
operator results (`>=~`, `<=~`, `classify`) against the composition table in
`VisionSupplement.md §13.3`. Includes: how to read `components` arrays, how to
interpret `KeyPathRelationship` values, and how to catch false-positive `.equal`
results from misaligned Hashable implementations.

**`.claude/commands/vision-consistency-review.md`** — Provides a checklist for
comparing the current codebase against the design invariants in `Vision.md` and
`VisionSupplement.md`. Covers: protocol stack completeness, macro output versus
Vision.md examples, `componentKeyPaths` alignment with P1–P8 / Q1–Q8, and operator
naming conventions.

#### 8e — Update `CLAUDE.md`

1. **Remove stale skill references** from the Tools table: `macro-dev-standards`,
   `observablebox-parity-check`, `observation-behavior-tests`, `chronicle-verifier`,
   `udf-patterns`, `reducer-testing`. These belonged to a different project and
   do not exist in this repository.

2. **Add `GeneralizedAlgebraicDataTypes.md`** to the Key Reference Documents table
   (it was recommended at the end of Plan 1 but never added).

3. **Add the three new skills** to the Tools table:

   | Task | Tool |
   |---|---|
   | Verify prism round-trip laws | `prism-law-verifier` skill |
   | Check algebra operator correctness | `optic-algebra-checker` skill |
   | Review code against Vision documents | `vision-consistency-review` skill |

4. **Update the "inductive-keypath.md" command file** (`.claude/commands/inductive-keypath.md`)
   to cover the Plan 2 additions: `InductiveCasePath`, the `Prisms` namespace, `@Prism`
   macro usage, and the mixed-path `>=~?` operators.

#### 8f — CHANGELOG

**Verify phase entries**: Confirm that `CHANGELOG.md` contains individual entries for
phases 0–7 (each added by the implementer at the end of that phase per CLAUDE.md
Step 7). Add any that are missing using the standard format from CLAUDE.md before
adding the Phase 8 entry below.

Prepend the following entry to `CHANGELOG.md` immediately below `## [Unreleased]`:

```markdown
## [Plan 2 — Phase 8] — YYYY-MM-DD

### Context

**Plan series:** Plan 2 of 6 (see Evolution.md).
**Phase goal:** Finalize public API surface, correct Vision.md namespace to Prisms,
update DocC, create three skills, and clean up CLAUDE.md.

### Added
- `.claude/commands/prism-law-verifier.md` — skill for verifying prism round-trip laws
- `.claude/commands/optic-algebra-checker.md` — skill for checking algebra operator results
- `.claude/commands/vision-consistency-review.md` — skill for Vision document consistency review

### Changed
- `Vision.md` — corrected `enum Cases` → `enum Prisms` in @Prism example; added @Prism to
  "What the Macros Generate" section
- `CLAUDE.md` — removed stale skill refs; added GeneralizedAlgebraicDataTypes.md to key
  references; added three new skills to Tools table
- `.claude/commands/inductive-keypath.md` — updated to cover Plan 2 additions
- `Sources/TypeFamilies/TypeFamilies.docc/TypeFamiliesProtocolStack.md` — added
  InductiveCasePath section

### Build
- Clean build ✓ — {N}/{N} tests pass; 0 failures, 0 regressions.
```

Also update the **Evolution series — overall progress** table at the bottom of
`CHANGELOG.md` to reflect Plan 2 Phase 8 as complete.

#### 8g — Run `code-review` skill

Run the `code-review` skill (low effort) against all files changed in Plan 2.
Fix any violations found before proceeding to Phase 9.

### Checklist

- [x] `Vision.md` corrected: `enum Prisms` (not `enum Cases`) in @Prism example
- [x] `Vision.md` @Prism section added to "What the Macros Generate"
- [x] All new public types accessible from their modules
- [x] All new public symbols have DocC comments
- [x] DocC `TypeFamiliesProtocolStack.md` updated with InductiveCasePath section
- [x] `prism-law-verifier.md` skill created
- [x] `optic-algebra-checker.md` skill created
- [x] `vision-consistency-review.md` skill created
- [x] `CLAUDE.md` stale skill references removed
- [x] `CLAUDE.md` `GeneralizedAlgebraicDataTypes.md` added to key references table
- [x] `CLAUDE.md` new skills added to Tools table
- [x] `inductive-keypath.md` command updated for Plan 2 additions
- [x] `CHANGELOG.md` entries verified for phases 0–7; missing entries added
- [x] `CHANGELOG.md` Plan 2 Phase 8 entry prepended
- [x] Evolution series progress table updated in `CHANGELOG.md`
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 9 — Commit & Tag

### Goal

Stage all Plan 2 changes, create a single commit, and tag `0.2.0`.

### Prerequisites

- All Phases 0–8 complete; all checklists fully `[x]`; `BuildProject` reports clean build

### Steps

1. Run `git log --oneline -5` and `git diff HEAD` to review what is staged vs. unstaged.

2. Stage exactly the files changed by Plan 2 (no `git add -A`). Use `git status` output
   to enumerate; expected set includes:
   - `Sources/InductiveKeyPath/InductiveCasePath.swift` (new)
   - `Sources/InductiveKeyPath/InductiveCasePath+Equatable.swift` (new)
   - `Sources/InductiveKeyPath/InductiveCasePath+Hashable.swift` (new)
   - `Sources/InductiveKeyPath/Macros.swift` (modified — `@Prism` declaration)
   - `Sources/InductiveKeyPathMacros/PrismAttachedMacro.swift` (new)
   - `Sources/ExampleModels/Models.swift` (modified — `@Prism` annotations)
   - `Sources/ExampleModels/PrismConformances.swift` (modified or deleted)
   - `Sources/KeyPathAlgebra/MixedPathAlgebra.swift` (new)
   - `Sources/KeyPathAlgebra/PrismPathAlgebra.swift` (modified — deferred comment removed)
   - `Tests/InductiveKeyPathTests/InductiveCasePathTests.swift` (new)
   - `Tests/InductiveMacroTests/PrismMacroExpansionTests.swift` (new)
   - `Tests/KeyPathAlgebraTests/PrismProtocolTests.swift` (modified — renamed types)
   - `Tests/KeyPathAlgebraTests/MixedPathAlgebraTests.swift` (new)
   - `Vision.md` (modified)
   - `CHANGELOG.md` (modified)
   - `CLAUDE.md` (modified)
   - `Sources/TypeFamilies/TypeFamilies.docc/TypeFamiliesProtocolStack.md` (modified)
   - `.claude/commands/prism-law-verifier.md` (new)
   - `.claude/commands/optic-algebra-checker.md` (new)
   - `.claude/commands/vision-consistency-review.md` (new)
   - `.claude/commands/inductive-keypath.md` (modified)

3. Commit:

   ```text
   Plan 2 · InductiveCasePath + @Prism

   Introduces InductiveCasePath<Root, Next, Value> as the value-level parallel
   to InductiveKeyPath for enum cases (the free morphism in Kleisli(Maybe)).
   The @Prism macro generates all three layers from a single enum annotation:
   CasePathable conformance (Layer 1), Prisms namespace with InductiveCasePath
   statics (Layer 2), and PrismTypes-conforming node structs (Layer 3). Mixed-
   path algebra operators (>=~?, <=~?, classifyMixed) extend path comparison to any
   two OpticPathTypes conformers. Hand-written Plan 1 conformances replaced.
   148 prior tests preserved; expanded suite covers Q1-Q8 formal properties,
   prism laws, macro expansion, and mixed algebra.

   Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
   ```

4. Create the annotated tag:

   ```bash
   git tag -a 0.2.0 HEAD -m "Plan 2 complete — InductiveCasePath + @Prism macro"
   ```

5. Verify:

   ```bash
   git log --oneline -1          # should show Plan 2 commit
   git describe --tags HEAD      # should output: 0.2.0
   ```

6. Update `CHANGELOG.md` with the Phase 9 entry and the Plan 2 overall summary,
   following the Plan 1 format (see existing `## [Plan 1]` entry).

### Checklist

- [x] All prior phase checklists are `[x]`
- [x] `git status` shows only expected Plan 2 files staged
- [x] Commit created with the message above
- [x] `git tag -a 0.2.0` created on HEAD commit
- [x] `git describe --tags HEAD` outputs `0.2.0`
- [x] `CHANGELOG.md` Plan 2 Phase 9 entry and overall Plan 2 summary added

---

## Skill Recommendations

The following skills are created in Phase 8d above. For reference, their intended
scope and use cases:

| Skill | Trigger | Checks |
|---|---|---|
| `prism-law-verifier` | After adding/modifying a `PrismTypes` conformer | Law 1 (preview-after-review), Law 2 (review-after-preview); calls `preview` / `review`; references Q1–Q8 |
| `optic-algebra-checker` | After adding algebra tests or operators | Operator results vs. VisionSupplement §13.3 composition table; Hashable alignment; `classifyMixed` correctness |
| `vision-consistency-review` | Before marking any phase complete | Protocol stack completeness, macro output vs. Vision.md canonical examples, componentKeyPaths alignment with P1–P8/Q1–Q8 |

These should be invoked in Phase 5 (after macro expansion verification), Phase 6
(after mixed-path algebra), and Phase 8 (before final commit), respectively.

---

## Appendix: Name Mapping — Plan 1 → Plan 2

| Plan 1 hand-written name | Plan 2 macro-generated name | Protocol |
|---|---|---|
| `OrgUnitDivision` | `OrgUnit.Prisms.DivisionNode` | `PrismTypes` |
| `OrgUnitContractor` | `OrgUnit.Prisms.ContractorNode` | `PrismTypes` |
| `OrgUnitInactive` | `OrgUnit.Prisms.InactiveNode` | `PrismTypes` |
| `NetworkErrorTimeout` | `NetworkError.Prisms.TimeoutNode` | `PrismTypes` |
| `NetworkErrorNotFound` | `NetworkError.Prisms.NotFoundNode` | `PrismTypes` |
| `NetworkErrorServerError` | `NetworkError.Prisms.ServerErrorNode` | `PrismTypes` |
| _(none)_ | `OrgUnit.Prisms.division` | `InductiveCasePath` value |
| _(none)_ | `OrgUnit.Prisms.contractor` | `InductiveCasePath` value |
| _(none)_ | `OrgUnit.Prisms.inactive` | `InductiveCasePath` value |
| _(none)_ | `NetworkError.Prisms.timeout` | `InductiveCasePath` value |
| _(none)_ | `NetworkError.Prisms.notFound` | `InductiveCasePath` value |
| _(none)_ | `NetworkError.Prisms.serverError` | `InductiveCasePath` value |
