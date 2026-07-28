# Plan 2.7 — GADT Constructor Namespacing and Pattern Matching

> **Landed:** 0.2.7
> **Version target:** `0.2.7`
> **Depends on:** `0.2.6`

---

## Overview

Plan 2.7 makes the GADT constructor types from Plan 2.6 ergonomic at call sites. It introduces two caseless namespace enums — `InductiveKeyPath` and `InductiveCasePath` — so that `InductiveKeyPathLeaf<Root,Value>` becomes `InductiveKeyPath.Leaf<Root,Value>` and `InductiveKeyPathBranch<Root,Next,Tail>` becomes `InductiveKeyPath.Branch<Root,Next,Tail>`, mirroring the enum-case dot syntax Swift programmers expect. Phase 1 performs the mechanical rename throughout all Swift source, macro output, tests, and macro expansion tests. Phase 2 adds a `Match<Root,Value>` enum nested inside each namespace, a required `match` computed property on each element protocol implemented directly on each GADT struct, and a `fold` protocol extension default — giving callers exhaustive pattern matching via `switch path.match` alongside a type-safe fold catamorphism. The flat names (`InductiveKeyPathLeaf`, `InductiveKeyPathBranch`, `InductiveCasePathLeaf`, `InductiveCasePathBranch`) are retired as a clean break and added to `Evolution.md` as prohibited constructs. A note in `Vision.md` documents `@InductiveEnum` — a general macro for lifting arbitrary user enum declarations into this same pattern — as a future plan.

### Delivered vs. deferred

| | Plan 2.6 state | Plan 2.7 end state |
|---|---|---|
| KeyPath GADT structs | `InductiveKeyPathLeaf`, `InductiveKeyPathBranch` (flat top-level names) | `InductiveKeyPath.Leaf`, `InductiveKeyPath.Branch` (namespaced) |
| CasePath GADT structs | `InductiveCasePathLeaf`, `InductiveCasePathBranch` (flat top-level names) | `InductiveCasePath.Leaf`, `InductiveCasePath.Branch` (namespaced) |
| Pattern matching | None | `InductiveKeyPath.Match<Root,Value>` + `match` computed property + `fold`; parallel for CasePath |
| `@InductiveEnum` macro | Not planned | Deferred; documented as future plan in `Vision.md` |
| Embedded path algebra | Array-based `componentKeyPaths` | Deferred (unchanged) |

### Unchanged behaviors

- All algebra operators (`>=~`, `<=~`, `>~`, `<~`, `~=`, intensional and mixed variants) — behavior and spelling unchanged
- `AnyInductiveKeyPath<Root,Value>` and `AnyInductiveCasePath<Root,Value>` type-erased wrappers — public interface unchanged
- `#inductive(\Root.a.b)` macro call-site syntax — unchanged; generated type names change internally
- `componentKeyPaths: [String]` protocol requirement — unchanged
- All 203 existing tests continue to pass (type names updated, semantics identical)

---

## Non-Goals

- `@InductiveEnum` general macro for arbitrary user-defined enums (documented as future plan in `Vision.md`; not implemented here)
- Embedded path algebra migration — `componentKeyPaths: [String]` stays Array-based; structural recursion via `_firstComponent`/`_dropFirstThen` deferred
- Prism/traversal hierarchy changes
- Backward-compatibility typealiases for the retired flat names — clean break only
- General catamorphism infrastructure beyond `match` and `fold`

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Flat names in macro string literals not caught by Swift type checker | High | `swift-macro-testing` expansion tests fail if macro output still emits flat names; fix before marking Phase 1 complete |
| Markdown/doc references to flat names missed by the Swift build | Medium | `grep -r` all `.md` files for all four flat names as a required Phase 3 checklist item |
| `Match<Root,Value>.branch` holds `any InductiveKeyPathElement<Root,Value>` — `Sendable` synthesis is non-trivial | Medium | Add conditional `Sendable` on `Match` gated on `Root: Sendable, Value: Sendable`; verify at Phase 2 build step |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated
- `-warnings-as-errors` on all targets — warnings are build failures
- No `Combine` — `async`/`await` only
- No force unwraps
- No `@escaping` closures outside macro targets (see `coding-standards`)
- `InductiveKeyPathLeaf`, `InductiveKeyPathBranch`, `InductiveCasePathLeaf`, `InductiveCasePathBranch` are prohibited constructs as of this plan — use the namespaced forms

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 1 | Namespace Scaffolding | Caseless `InductiveKeyPath`/`InductiveCasePath` enums; `Leaf`/`Branch` moved inside; all references updated; macro output updated; all tests green |
| 2 | Match Enum + `match` + `fold` | `Match<Root,Value>` enums; `match` computed property requirement + impls; `fold` protocol extension; new test files |
| 3 | Reference Docs and Skill Updates | `Vision.md`, `GeneralizedAlgebraicDataTypes.md`, `VisionSupplement.md`, `Evolution.md`, skills |
| 4 | Exports, Docs, CHANGELOG | Public API audit, DocC, CHANGELOG entries |
| 5 | Commit & Tag | `0.2.7` annotated tag |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Caseless enum namespace (no type params) | `Leaf` is 2-param, `Branch` is 3-param; a parameterised outer enum cannot nest types of different arities cleanly | (a) `enum InductiveKeyPath<Root,Value>` with 2 params; (b) caseless `enum InductiveKeyPath`; (c) struct namespace | Caseless enum (b) — nests any arity; idiomatic Swift namespace idiom; not instantiable |
| D2 | `branch` case erases `Next` via existential | `Match<Root,Value>` is 2-param; `Branch<Root,Next,Tail>` has an unresolvable third param at match-enum level | (a) 3-param `Match<Root,Next,Value>`; (b) erase `Next` via `any InductiveKeyPathElement<Root,Value>`; (c) fold only, no match enum | Erase `Next` (b) and provide fold — callers get exhaustive `switch` without naming `Next`; GADT structs available directly when `Next` matters |
| D3 | `match` computed property required; `fold` as extension default | Need one implementation point; fold-first creates a circular dependency | (a) `fold` as requirement, `match` as extension default; (b) `match` as requirement, `fold` as extension default | `match` required (b) — each struct's `match` is one line; `fold` is derived for all conformers via protocol extension |
| D4 | Clean break — no typealiases | Flat names are an internal implementation detail, not a public promise | (a) `public typealias InductiveKeyPathLeaf = InductiveKeyPath.Leaf` shims; (b) hard prohibition in `Evolution.md` | Hard prohibition (b) — typealiases pollute autocomplete and delay adoption of canonical names |

### D1 — Caseless enum namespace

Swift allows types of any generic arity to be nested inside a caseless enum. A 2-param outer enum `InductiveKeyPath<Root,Value>` would require `Branch` to share those type parameters, which conflicts with `Branch`'s independent `Next` parameter. A caseless enum with no type parameters acts as a pure namespace with no restriction on the arities of its nested types:

```swift
public enum InductiveKeyPath {                              // caseless — not instantiable
    public struct Leaf<Root, Value>: InductiveKeyPathElement { /* … */ }
    public struct Branch<Root, Next, Tail: InductiveKeyPathElement>: InductiveKeyPathElement
        where Tail.Root == Next { /* … */ }
    public enum Match<Root, Value> {
        case leaf(Leaf<Root, Value>)
        case branch(any InductiveKeyPathElement<Root, Value>)
    }
}
```

### D2 — Existential erasure in `Match.branch`

`Branch<Root,Next,Tail>` carries a concrete `Next` type that is absent from `Match<Root,Value>`. Making `Match` 3-param would force every `switch` site to name `Next`, defeating the ergonomic goal. The `branch` case holds `any InductiveKeyPathElement<Root,Value>`, erasing `Next`. Callers who need `Next`-typed operations use the concrete GADT struct directly.

```swift
switch anyPath.match {
case .leaf(let l):
    // Next is fully preserved; keyPath is statically typed
    print(l.keyPath)
case .branch(let b):
    // Next erased — use componentKeyPaths for structure-agnostic access
    print(b.componentKeyPaths)
}
```

### D3 — `match` computed property required; `fold` as extension default

Making `match` the protocol requirement keeps each GADT struct's obligation to one line. `fold` is derived once for all conformers in a protocol extension, eliminating the circular dependency that would arise if `fold` were the requirement:

```swift
var match: InductiveKeyPath.Match<Root, Value> { get }

extension InductiveKeyPathElement {
    public func fold<R>(
        leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R,
        branch: (any InductiveKeyPathElement<Root, Value>) -> R
    ) -> R {
        switch match {
        case .leaf(let l):   return leaf(l)
        case .branch(let b): return branch(b)
        }
    }
}
```

### D4 — Clean break

Typealiases would keep flat names visible in autocomplete, discouraging adoption of the namespaced forms that are the purpose of this plan. The flat names are added to `Evolution.md` as prohibited constructs so the `code-review` skill catches any regression immediately.

---

## Phase 1 — Namespace Scaffolding

### Goal

Introduce `enum InductiveKeyPath` and `enum InductiveCasePath` as caseless namespace containers; move `Leaf` and `Branch` structs inside each; update every reference site (protocols, extensions, macros, macro expansion tests, production tests) to the namespaced names; all tests green with zero warnings.

### Interfaces

- **Consumes:** `InductiveKeyPathLeaf<Root,Value>`, `InductiveKeyPathBranch<Root,Next,Tail>`, `InductiveCasePathLeaf<Root,Value>`, `InductiveCasePathBranch<Root,Next,Tail>` (Plan 2.6)
- **Produces:** `InductiveKeyPath.Leaf<Root,Value>`, `InductiveKeyPath.Branch<Root,Next,Tail>`, `InductiveCasePath.Leaf<Root,Value>`, `InductiveCasePath.Branch<Root,Next,Tail>`

### Prerequisites

Plan 2.6 Phase 7 (Commit & Tag) complete `[x]`. Tag `0.2.6` on HEAD.

### Steps

1. In the `InductiveKeyPath` target — introduce `enum InductiveKeyPath` and move the existing Leaf and Branch structs inside it, renaming them `Leaf` and `Branch`:

   ```swift
   public enum InductiveKeyPath {
       public struct Leaf<Root, Value>: InductiveKeyPathElement { /* move existing members */ }
       public struct Branch<Root, Next, Tail: InductiveKeyPathElement>: InductiveKeyPathElement
           where Tail.Root == Next { /* move existing members */ }
   }
   ```

2. In the `InductiveCasePath` target — same transformation for the CasePath pair:

   ```swift
   public enum InductiveCasePath {
       public struct Leaf<Root, Value>: InductiveCasePathElement { /* move existing members */ }
       public struct Branch<Root, Next, Tail: InductiveCasePathElement>: InductiveCasePathElement
           where Tail.Root == Next { /* move existing members */ }
   }
   ```

3. Use `XcodeGrep` to locate every occurrence of `InductiveKeyPathLeaf`, `InductiveKeyPathBranch`, `InductiveCasePathLeaf`, `InductiveCasePathBranch` across all Swift source; update each to the namespaced form. Include protocol conformance extensions, algebra operator implementations, and helper extensions.

4. Update the `OpticsMacros` target — all `SyntaxFactory` calls and string-literal type references that emit flat names must emit the namespaced names:
   - `InductiveKeyPathLeaf` → `InductiveKeyPath.Leaf`
   - `InductiveKeyPathBranch` → `InductiveKeyPath.Branch`
   - `InductiveCasePathLeaf` → `InductiveCasePath.Leaf`
   - `InductiveCasePathBranch` → `InductiveCasePath.Branch`

5. Update macro expansion tests (`swift-macro-testing`) — expected output strings must reflect the namespaced names.

6. Update all production test files that reference flat names.

7. Run the full test suite and confirm all 203 tests pass with zero warnings.

### Checklist

- [x] `enum InductiveKeyPath` (caseless) contains `Leaf` and `Branch`; no top-level `InductiveKeyPathLeaf` / `InductiveKeyPathBranch` remain in `.swift` source
- [x] `enum InductiveCasePath` (caseless) contains `Leaf` and `Branch`; no top-level `InductiveCasePathLeaf` / `InductiveCasePathBranch` remain in `.swift` source
- [x] `XcodeGrep` for all four flat names in `.swift` files returns zero hits
- [x] Macro expansion tests updated; expected expansions show namespaced names
- [x] All 203 existing tests pass (names updated, semantics identical)
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 2 — Match Enum + `match` + `fold`

### Goal

Add `InductiveKeyPath.Match<Root,Value>` and `InductiveCasePath.Match<Root,Value>` enums; add `match` as a required computed property and implement it on each GADT struct; add `fold` as a protocol extension default; update the Any-wrappers to capture `match` at erasure time; add new test files.

### Interfaces

- **Consumes:** `InductiveKeyPath.Leaf/Branch`, `InductiveCasePath.Leaf/Branch` (Phase 1); `InductiveKeyPathElement`, `InductiveCasePathElement` protocols (Plan 2.6)
- **Produces:** `InductiveKeyPath.Match<Root,Value>`, `InductiveCasePath.Match<Root,Value>`, `match` computed property requirement, `fold` protocol extension

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Add `Match<Root,Value>` as a nested enum inside `InductiveKeyPath`:

   ```swift
   public enum InductiveKeyPath {
       public enum Match<Root, Value> {
           case leaf(Leaf<Root, Value>)
           case branch(any InductiveKeyPathElement<Root, Value>)
       }
   }
   ```

2. Add `match` as a required computed property to `InductiveKeyPathElement`:

   ```swift
   // Add to InductiveKeyPathElement:
   var match: InductiveKeyPath.Match<Root, Value> { get }
   ```

3. Implement `match` on each GADT struct:

   ```swift
   extension InductiveKeyPath.Leaf {
       public var match: InductiveKeyPath.Match<Root, Value> { .leaf(self) }
   }
   extension InductiveKeyPath.Branch {
       public var match: InductiveKeyPath.Match<Root, Value> { .branch(self) }
   }
   ```

4. Add `fold` as a protocol extension default on `InductiveKeyPathElement`:

   ```swift
   extension InductiveKeyPathElement {
       public func fold<R>(
           leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R,
           branch: (any InductiveKeyPathElement<Root, Value>) -> R
       ) -> R {
           switch match {
           case .leaf(let l):   return leaf(l)
           case .branch(let b): return branch(b)
           }
       }
   }
   ```

5. Repeat steps 1–4 for `InductiveCasePath` / `InductiveCasePathElement` / `InductiveCasePath.Match`.

6. Update `AnyInductiveKeyPath` and `AnyInductiveCasePath`. Both type erasers discard the element's structural information at init — the underlying element's `match` value must be captured at that point. Add a stored property and capture it in each struct's `init`; expose it via the element protocol conformance extension:

   ```swift
   // AnyInductiveKeyPath — add to struct body and init:
   // private let _match: InductiveKeyPath.Match<Root, Value>
   // In init(_ ikp: some InductiveKeyPathElement<Root, Value>): self._match = ikp.match

   extension AnyInductiveKeyPath {
       public var match: InductiveKeyPath.Match<Root, Value> { _match }
   }
   ```

   ```swift
   // AnyInductiveCasePath — same pattern:
   // private let _match: InductiveCasePath.Match<Root, Value>
   // In init(_ icp: some InductiveCasePathElement<Root, Value>): self._match = icp.match

   extension AnyInductiveCasePath {
       public var match: InductiveCasePath.Match<Root, Value> { _match }
   }
   ```

7. Add new test files `InductiveKeyPathMatchTests.swift` and `InductiveCasePathMatchTests.swift` covering:
   - `Leaf.match` is `.leaf`
   - `Branch.match` is `.branch`
   - `fold` on a leaf invokes the `leaf` closure
   - `fold` on a branch invokes the `branch` closure
   - `switch path.match` exhaustively covers both cases without `default`
   - `AnyInductiveKeyPath.match` reflects the erased element's original case
   - `AnyInductiveCasePath.match` reflects the erased element's original case

### Checklist

- [x] `InductiveKeyPath.Match<Root,Value>` exists with `.leaf` and `.branch` cases
- [x] `InductiveCasePath.Match<Root,Value>` exists with `.leaf` and `.branch` cases
- [x] `match` is a required computed property on `InductiveKeyPathElement` and `InductiveCasePathElement`
- [x] `InductiveKeyPath.Leaf.match` is `.leaf(self)`; `InductiveKeyPath.Branch.match` is `.branch(self)`
- [x] `fold` protocol extension exists on both element protocols
- [x] `AnyInductiveKeyPath` stores `_match` at init; `var match` conformance returns it
- [x] `AnyInductiveCasePath` stores `_match` at init; `var match` conformance returns it
- [x] New test files exist and all match/fold cases (including Any-wrappers) are covered
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 3 — Reference Docs and Skill Updates

### Goal

Update all reference documents and skills to reflect the namespaced type names; add the `@InductiveEnum` future-plan note to `Vision.md`; add the flat-name prohibition to `Evolution.md`.

### Interfaces

- **Consumes:** Namespaced names from Phases 1–2
- **Produces:** Updated `Vision.md`, `GeneralizedAlgebraicDataTypes.md`, `VisionSupplement.md`, `Evolution.md`; updated `inductive-keypath` skill and any other skills referencing old flat names

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. `grep -r "InductiveKeyPathLeaf\|InductiveKeyPathBranch\|InductiveCasePathLeaf\|InductiveCasePathBranch" .` across all `.md` files; replace every hit with the namespaced equivalent.

2. In `Vision.md` — update all code examples and type-name references to namespaced forms; append to the Implementation Roadmap section:

   > **Future plan: `@InductiveEnum`** — A macro that, given any Swift enum declaration, generates the caseless namespace enum, nested constructor structs conforming to a user-defined protocol, a `Match` enum, and a `fold` catamorphism. This technique is illustrated in the GADT design documents. Deferred until the core optics hierarchy (Lens, Prism, Traversal, AffineTraversal) is complete.

3. In `GeneralizedAlgebraicDataTypes.md` — replace all flat-name references with namespaced names throughout; verify the Phase A checklist items still accurately describe what was delivered.

4. In `VisionSupplement.md` — replace all flat-name references with namespaced names.

5. In `Evolution.md` — add entries to the prohibited-constructs table:

   | Construct | Prohibited since | Use instead |
   |---|---|---|
   | `InductiveKeyPathLeaf` | 0.2.7 | `InductiveKeyPath.Leaf` |
   | `InductiveKeyPathBranch` | 0.2.7 | `InductiveKeyPath.Branch` |
   | `InductiveCasePathLeaf` | 0.2.7 | `InductiveCasePath.Leaf` |
   | `InductiveCasePathBranch` | 0.2.7 | `InductiveCasePath.Branch` |

6. Update the `inductive-keypath` skill (`.claude/skills/inductive-keypath/`) — replace all flat-name references with namespaced names in examples and descriptions.

7. Search all other skills in `.claude/skills/` for remaining flat-name references; update each.

### Checklist

- [x] `grep -r "InductiveKeyPathLeaf\|InductiveKeyPathBranch\|InductiveCasePathLeaf\|InductiveCasePathBranch" **/*.md` returns zero hits
- [x] `Vision.md` `@InductiveEnum` future-plan note present in Implementation Roadmap
- [x] `GeneralizedAlgebraicDataTypes.md` updated; Phase A checklist still accurate
- [x] `VisionSupplement.md` updated
- [x] `Evolution.md` prohibition table updated for all four flat names
- [x] `inductive-keypath` skill updated
- [x] All other skills with flat-name references updated
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — Exports, Docs, CHANGELOG

### Goal

Finalise the public API surface, update DocC documentation comments, and record CHANGELOG entries for all phases.

### Interfaces

None — this phase produces no new Swift types or files.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Audit `Sources/` — confirm `enum InductiveKeyPath`, `enum InductiveCasePath`, `Match`, `match`, and `fold` are all `public`.
2. Add DocC documentation comments on all new public symbols (`Match`, `match`, `fold`).
3. Verify `Vision.md` reflects the current API — no stale type names, no flat names.
4. Run `/context-review`; resolve all Must-fix items before proceeding.
5. Add CHANGELOG entries for Phases 1–4 under `## [0.2.7]`.
6. Update the Evolution series progress table in `CHANGELOG.md`.

### Checklist

- [x] All new public symbols have DocC comments (`Match`, `match`, `fold`)
- [x] `Vision.md` reflects current API — no stale type or namespace names
- [x] `VisionSupplement.md` reflects current API — no stale flat names
- [x] `GeneralizedAlgebraicDataTypes.md` reflects current API — no stale flat names
- [x] New skills created (invoked `skill-creator`) if needed; CLAUDE.md updated
- [x] `/context-review` run; all Must-fix items resolved
- [x] Stale skill references removed from CLAUDE.md
- [x] CHANGELOG entries added for all phases under `[0.2.7]`
- [x] Evolution table updated
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 5 — Commit & Tag

### Goal

Commit all Plan 2.7 work and tag `0.2.7` on the master merge commit.

### Interfaces

None — this phase produces no new Swift types or files.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Run `/git-commit` — pre-flight checks, staged diff review, commit message.
2. Run `/git-push` — push branch to remote.
3. Run `/gh-pr-create` — create PR targeting `master`.
4. Run `/gh-pr-review` — confirm CI green and code review passing.
5. Run `/gh-pr-merge` — merge to `master`; tag `0.2.7` on the merge commit.
6. Run `/phase-ledger` — record all phases complete.

### Checklist

- [x] `git-commit` pre-flight passed; commit created
- [ ] Branch pushed to remote
- [ ] PR created
- [ ] CI green; `gh-pr-review` passed
- [ ] PR merged to `master`
- [ ] Annotated tag `0.2.7` on `master` merge commit
- [ ] `phase-ledger` updated

---

## Open Questions

None.

---

## Implementation History

- `6de9bd2` Plan 2.7 setup — move Plan2.6.md to plans/, add Plan2.7.md, update INDEX.md
- `276afb3` Plan 2.7 · Phase 1 — Namespace Scaffolding
- `6308dbe` Plan 2.7 · Phase 2 — Match Enum + match + fold
- `5307f04` Plan 2.7 · Phase 3 — Documentation & Skill Sync
- `d132948` Plan 2.7 · Phase 3 — CHANGELOG and Plan2.6 historical name updates
- `6ea6984` Plan 2.7 · Phase 4 — Exports, Docs, CHANGELOG
- `df34c2d` Plan 2.7 · Phase 5 — Commit & Tag
