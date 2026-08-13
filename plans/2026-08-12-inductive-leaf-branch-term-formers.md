# Inductive Leaf/Branch Term-Formers

> **Release:** patch
> **Landed:** _assigned at land_
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

`#inductive` and `#inductiveWritable` already expand to a concrete factory IIFE
(`InductiveKeyPath.leaf` / `.branch` and the writable twins), but they are **declared** as
`any …Element`. Two macros share the name `#inductive` (KeyPath and CasePath), which
defeats type-directed re-expansion (bug `176e874`, learning 2026-07-26). Unannotated
`let` bindings are existentials; protocol-extension `~=` does not apply when the left-hand
side is `any`; parameters of type `InductiveKeyPath.Branch<Blog, Author, some …>` reject
`any Induction`.

**Amendment (2026-08-13).** Phase 1 spiked an expression `#inductiveBranch` with a
declared `Branch<Root, Next, Tail>` result. Unannotated `let p = #inductiveBranch(\…)`
fails with `generic parameter 'Tail' could not be inferred`. The IIFE is fine under an
explicit annotation. Classification is **inference** (generic skeleton), not hop-token
(D6 original). Expression `#inductiveBranch` is **dead**. This plan continues by changing
the multi-hop former to a **`@freestanding(declaration)`** that emits the whole binding.
`Next` / `Tail` are inferred from `leaf` / `branch` factory arguments inside the
expansion, not from a `KeyPath<Root, Value>` at an expression call site.

This plan ships:

- `#inductiveLet` / `#inductiveWritableLet` — declaration formers, any hop-count after
  cut-elim, emitting `let name = InductiveKeyPath.leaf/branch(…)` (writable twin).
- `#inductiveLeaf` / `#inductiveWritableLeaf` / `#inductiveCaseLeaf` — expression formers
  with concrete `Leaf<Root, Value>` (1-hop only; `Root` / `Value` come from the argument).
- Same-land deletion of existential `#inductive` / `#inductiveWritable` (both modules).
- Expansion-time identity cut-elim, then hop-count.
- Zero **heap-boxed** `InductiveKeyPath*` / `InductiveWritable*` / `InductiveCasePath*`
  existentials in `Sources/` and `Tests/`. The `any …` grep is the mechanical proxy
  (this GADT does not fit Swift’s inline existential buffer). `some Element` and
  generic `Other:` parameters stay legal — they are not boxes.

No public expression `#inductiveBranch`. Revert the Phase 1 expression spike declaration
when the declaration former lands. Expression-position multi-hop stays on factories.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| Lenses | `#inductive` / `#inductiveWritable` declared `any …Element`; factories only at declared-`Branch` sites | `#inductiveLet` / `#inductiveWritableLet` emit concrete `Leaf` / `Branch` bindings; `#inductiveLeaf` / `#inductiveWritableLeaf` for 1-hop expressions; old names gone; no `any InductiveKeyPath*` / `any InductiveWritable*` in `Sources/` or `Tests/` |
| Prisms | CasePath overload of `#inductive` declared `any InductiveCasePathElement` | `#inductiveCaseLeaf` only; CasePath `#inductive` deleted in the same land; no `any InductiveCasePath*` in `Sources/` or `Tests/` |
| Traversals | `#inductiveTraversal` already concrete `Leaf` | unchanged |
| Mixed algebra | `~=` fails when lhs is `any` | extensional operators apply to declaration-emitted concrete bindings and to expression `Leaf`s |

### Unchanged behaviors

- `InductiveKeyPath.leaf(_:)` / `.branch(_:tail:)` and writable twins remain the IIFE spine.
- `@GADT` memberwise `Leaf` / `Branch` constructors (`step:hopID:` / `step:hopID:tail:`) stay.
- `@Lens` attached expansion stays on the token-type spine (`isFreestanding: false`).
- `@Prism` / `@Prism(casePath:)` Layer 1 / Layer 2 output stays.
- `#inductiveTraversal` stays a concrete `InductiveTraversal.Leaf`.
- Extensional `~=` / `>=~` / `<=~` / `>~` / `<~` on **concrete** paths stay.
- `hopID` remains a non-requirement extension on `DependentHop` / `DependentWritableHop`.
- Copyable families stay Copyable. Comparison-time (`HopSequence`) identity cut-elim stays
  deferred (not this plan).
- The labeled manual `step:` / `hopID:` contrast in `BasicExamples.swift` stays.
- Parked example stash (`stash@{0}`) is **not** part of this plan.

---

## Non-Goals

- A public expression `#inductiveBranch` / `#inductiveWritableBranch`.
- Expression-position multi-hop (`readAuthorField(#macro(\…), …)` for a `Branch`).
- `#inductiveCaseBranch` and any CasePath multi-hop freestanding former.
- Token-free / IIFE rewrite of `InductiveCasePath` identity (separate future plan).
- `@GADT`-generated `leaf` / `branch` factories.
- Changing the `@Lens` token-type spine.
- Changing `#inductiveTraversal`.
- Comparison-time identity cut-elimination on `components`.
- A deprecation shim that keeps existential `#inductive` shipping.
- Shipping Vision's `#keypath` spelling as a second name (Phase 5 retargets Vision to
  `#inductiveLet`; no alias).
- `Package.swift` dependency or target changes.
- Unstashing the parked example rewrite.
- Closing classify / prism-operator / example `no-top-level-func` bugs (`848106fa`,
  `09362b22`, `4c96ebfd`).
- A new `CLAUDE.md` hard law for `any InductiveKeyPath*` (Phase 4 is a test gate).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Declaration macro cannot emit a binding whose type is a concrete `Branch` | Low | Phase 1 spike. Red on kill rows → **stop**; do not migrate examples onto a `()` / `any` binding |
| Function-local `#inductiveLet` is illegal (file / type body only) | Med | Not a kill. Record the legal scopes. Type-member / file-level bindings still ship; function examples use a private enum or file-level `let` |
| Hidden boxed `any` in generated helpers, snapshots, or test utilities | Med | Phase 4 repo grep is the gate. Recover by rewriting the helper, never by weakening the grep |
| Snapshot flood when names and declared types change | Med | Re-record only via the documented MacroTesting path (`coding-standards` snapshot rules) |
| Hop-counting CasePath before `Cases` drain treats every 1-hop as 2-hop | Med | Drain uppercase prefix **before** cut-elim and hop-count. Fixture: `#inductiveCaseLeaf(\Root1.Cases.direct)` is legal |
| Treating unresolved CasePath hop tokens (`LeftHop`) as a KeyPath failure | Med | Classify separately. Unresolved hop token is **not** a declaration-macro kill (D4) |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated.
- `-warnings-as-errors` on all targets — warnings are build failures.
- No `Combine` — `async` / `await` only.
- No force unwraps.
- No `@escaping` closures outside macro targets (see `coding-standards`).
- No unapproved `Package.swift` dependency edits.
- No `nonisolated(unsafe)` / `@unchecked Sendable` unless a step documents why (existing
  IIFE `_H{n}` structs may keep the documented `@unchecked Sendable` they already emit).
- Freestanding **expression** macros must have **unique** names. Never overload
  `@freestanding(expression)` `#inductive`.
- Factory methods stay lowercase `leaf` / `branch`. No new `AnyInductive*` types.
- Typealiases `InductiveKeyPathElement` / `InductiveWritableKeyPathElement` /
  `InductiveCasePathElement` may remain if never used as existentials.
- Feature branch never stages `plans/INDEX.md`.

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Unique names; expression formers only where `Leaf<Root, Value>` is enough | Overloading `#inductive` defeats re-expansion; `any` boxes unannotated lets | (a) one `#inductive` with a new declared result; (b) unique expression `Leaf` / `Branch`; (c) **amended:** unique expression `Leaf` + declaration for any hop-count | (c) — D11. Expression `Branch` is dead (D6 original) |
| D2 | Hard-delete old names in the same land | A CasePath-only leftover `#inductive` is the same foot-gun | (a) deprecation shim returning `any`; (b) delete KeyPath first; (c) delete both names in one land | (c) |
| D3 | Expansion-time identity cut-elim, then hop-count | The expander does **not** cut-elim today | (a) hop-count raw components; (b) drop `self`, restore one `self` if empty, then count | (b) |
| D4 | CasePath is Leaf-only this plan | Multi-hop CasePath needs hop tokens the expander cannot invent | (a) `#inductiveCaseBranch`; (b) Leaf only | (b) |
| D5 | Zero **boxed** existentials in `Sources/` and `Tests/` | Hard goal: no shared-heap outline box. Stack `any` would suffice; this GADT does not fit the inline buffer | (a) constructors only; (b) public API; (c) whole `Sources/` + `Tests/`; grep `any Inductive*` as proxy | (c) + proxy |
| D6 | Expression `#inductiveBranch` inference is a hard stop — **fired** | Unannotated `Next` / `Tail` do not infer from `KeyPath<Root, Value>` | (a) fold spike into Phase 2; (b) spike first | (b) fired 2026-08-13: `Tail` uninferred; IIFE OK when annotated |
| D11 | Multi-hop former is a declaration macro | Expression `Branch` cannot infer `Next` / `Tail`; the factory IIFE can | (a) keep annotated-only expression `Branch`; (b) declaration emits `let name = leaf/branch(…)` | (b) |
| D12 | One `#inductiveLet` for every hop-count | A declaration macro has no expression result type, so hop-count split is unnecessary | (a) `#inductiveLeafLet` / `#inductiveBranchLet`; (b) one former | (b) |
| D13 | Binding name is `InductiveBindingName`; `storage:` / `access:` are vocabularies | 4.1.2: no `StaticString` / `Bool` macro parameters | (a) `#inductiveLet("p", \…)` via `ExpressibleByStringLiteral`; (b) attached peer on `let p = \…` | (a) — peer cannot rewrite the original binding |
| D14 | Keep 1-hop **expression** `#inductiveLeaf` (and writable / CasePath twins) | `Leaf<Root, Value>` infers from the argument; expression position stays useful | (a) declaration only; (b) Leaf expression + declaration for any hop-count | (b) |
| D15 | Expression-position `Branch` stays factories | A declaration macro cannot appear as an argument | (a) invent an expression wrapper; (b) two-step: bind, then pass the name | (b) |

### D1 — Unique names (amended)

`#inductiveTraversal` still proves unique name + concrete `Leaf<Root, Value>` for
**expression** 1-hop. That shape is `#inductiveLeaf` / `#inductiveWritableLeaf` /
`#inductiveCaseLeaf`. Do **not** declare an expression `#inductiveBranch`.

```swift
@freestanding(expression)
public macro inductiveLeaf<Root, Value>(
    _ keyPath: KeyPath<Root, Value>
) -> InductiveKeyPath.Leaf<Root, Value> =
    #externalMacro(module: "OpticsMacros", type: "InductiveLeafMacro")

@freestanding(declaration, names: arbitrary)
public macro inductiveLet<Root, Value>(
    _ name: InductiveBindingName,
    _ keyPath: KeyPath<Root, Value>,
    storage: InductiveBindingStorage = .instance,
    access: InductiveBindingAccess = .internal
) = #externalMacro(module: "OpticsMacros", type: "InductiveLetMacro")

@freestanding(declaration, names: arbitrary)
public macro inductiveWritableLet<Root, Value>(
    _ name: InductiveBindingName,
    _ keyPath: WritableKeyPath<Root, Value>,
    storage: InductiveBindingStorage = .instance,
    access: InductiveBindingAccess = .internal
) = #externalMacro(module: "OpticsMacros", type: "InductiveWritableLetMacro")

@freestanding(expression)
public macro inductiveCaseLeaf<Root, Value>(
    _ casePath: CasePath<Root, Value>
) -> InductiveCasePath.Leaf<Root, Value> =
    #externalMacro(module: "OpticsMacros", type: "InductiveCaseLeafMacro")
```

Writable 1-hop expression twin: `#inductiveWritableLeaf` →
`InductiveWritableKeyPath.Leaf`, plugin `InductiveWritableLeafMacro`.

### D2 — Same-land deletion

Delete all of:

```swift
public macro inductive<Root, Value>(…) -> any InductiveKeyPathElement<…>
public macro inductiveWritable<Root, Value>(…) -> any InductiveWritableKeyPathElement<…>
public macro inductive<Root, Value>(…) -> any InductiveCasePathElement<…>
```

Also delete the Phase 1 spike `public macro inductiveBranch` (expression). Do not leave
that name shipping.

### D3 — Cut-elim then hop-count

The expander treats `self` as an ordinary component today (`\Blog.self.owner` is a
2-hop Branch). This plan **adds** expansion-time cut-elim.

| Written literal | After cut-elim | `#inductiveLet` emits | Expression 1-hop |
|---|---|---|---|
| `\Blog.name` | `[name]` | `let name = leaf(_H0.self)` | `#inductiveLeaf` legal |
| `\Blog.self` | `[self]` | `let name = leaf(_H0.self)` | `#inductiveLeaf` legal |
| `\Blog.self.owner` | `[owner]` | `let name = leaf(_H0.self)` | `#inductiveLeaf` legal |
| `\Blog.owner.displayName` | `[owner, displayName]` | `let name = branch(_H0.self, tail: leaf(_H1.self))` | `#inductiveLeaf` diagnostic |

CasePath drain of uppercase prefix (`Cases`) runs **before** cut-elim and hop-count.
`\Root1.Cases.direct` is hop-count 1. Empty remainder after drain is today's `SelfHop`
identity Leaf, not an error.

### D4 — No `#inductiveCaseBranch`

A 2+-hop CasePath literal on `#inductiveCaseLeaf` is a diagnostic pointing at `@Prism`
`*Path.value` or a manual `InductiveCasePath.Branch`. That is **unresolved hop token**,
not a KeyPath declaration-macro kill.

### D5 — Zero boxed existentials

The hard goal is **no shared-heap outline box**. A stack-resident existential would
suffice; Swift’s `any` container only inlines ~3 words, and `Leaf` / `Branch` do not
fit, so a stored `any InductiveKeyPathElement<…>` **is** a heap box (Embedded forbids
that class existential). There is no shipping “stack `any`” for this GADT.

Phase 4 greps `Sources/` and `Tests/` for `any InductiveKeyPath`,
`any InductiveKeyPathElement`, `any InductiveWritable`, and `any InductiveCasePath`.
A hit is a failed phase, not a Should-fix — the grep is the **proxy** for the box,
not a ban on the word `any` in comments. `some Element`, generic
`isEqual<Other: …>(to:)`, and `withBorrowedWitness` stay legal (they are not boxes).
Vision / DocC wait for Phase 5.

### D6 — Expression Branch spike fired

Commits `5a3bece` (Judge RED) and `59319c4` (D6-stop spike) record:

- Unannotated `#inductiveBranch(\Blog.owner.displayName)` →
  `generic parameter 'Tail' could not be inferred`.
- Explicit `Branch<Blog, Author, Leaf<Author, String>>` annotation type-checks.
- Omit-result-type types the call as `()`.
- `where Tail.Root == Next, Tail.Value == Value` on a `public macro` does not parse.

Do not revive that expression declaration.

### D11 — Declaration former

`#inductiveLet("p", \Blog.owner.displayName)` expands (illustrative) to:

```swift
let p = {
    struct _H0: DependentHop, @unchecked Sendable {
        nonisolated(unsafe) static let value: KeyPath<Blog, _> = \Blog.owner
    }
    struct _H1: DependentHop, @unchecked Sendable {
        nonisolated(unsafe) static let value: KeyPath<_H0.Value, _> = \_H0.Value.displayName
    }
    return InductiveKeyPath.branch(_H0.self, tail: InductiveKeyPath.leaf(_H1.self))
}()
```

The binding's type is inferred from `branch` / `leaf`, which take hop metatypes.
The user then writes `readAuthorField(p, from: blog)` — two steps, not one expression.

Vision.md `#keypath("hubCity", \…)` is the same role. This plan ships `#inductiveLet`
only; Phase 5 rewrites Vision to that name.

### D12 — One declaration name

Hop-count is an expansion decision, not a macro-name split. `#inductiveLet` on a 1-hop
path emits `leaf`; on 2+ hops emits nested `branch`. `#inductiveLeaf` remains the
expression 1-hop former and diagnoses 2+ hops toward `#inductiveLet`.

### D13 — Name argument

`InductiveBindingName` is `ExpressibleByStringLiteral` so call sites stay `"authorName"`.
`storage:` and `access:` are user-defined vocabularies (coding-standards 4.1.2 — not
`Bool` / `StaticString` on the macro).

```swift
public struct InductiveBindingName: ExpressibleByStringLiteral, Sendable {
    public let rawValue: StaticString
    public init(stringLiteral value: StaticString) { rawValue = value }
}

public enum InductiveBindingStorage: Sendable {
    case instance
    case type
}

public enum InductiveBindingAccess: Sendable {
    case `internal`
    case `package`
    case `public`
}

#inductiveLet("authorName", \Blog.owner.displayName)
#inductiveLet("authorName", \Blog.owner.displayName, storage: .type)
#inductiveLet("authorName", \Blog.owner.displayName, access: .public, storage: .type)
```

`names: arbitrary`. Validate `rawValue` as a Swift identifier; diagnose otherwise.
v1 emits `let` only (`.type` means `static let`). `var` is out of scope. Types live
in `Sources/InductiveKeyPath/` next to the macro declarations.

### D14 — Keep expression Leaf

```swift
func describe(_ path: some InductiveKeyPathElement<Blog, some Any>)
describe(#inductiveLeaf(\Blog.title))  // legal
```

Multi-hop cannot follow this pattern. That is D15, not a regression.

### D15 — Factories for expression `Branch`

`TypeConstrainedFunctionExamples.readAuthorField` stays typed
`Branch<Blog, Author, some …>`. Call sites bind with `#inductiveLet` (or a factory)
and pass the name. Do not change those parameter types to `some Element` to make an
expression former look like it works.

---

## Architectural Notes

Freestanding KeyPath / Writable pipeline: parse (`KeyPathLiteralParsingPass`) →
`cutEliminateIdentityHops` (drop `self`; empty → restore one `self`) → hop-count →
`InductiveKeyPathExprBuildPass` (`isFreestanding: true`) on the **cut-eliminated** list.
Declaration formers wrap that expression in `let <ident> = <iife>`.

Freestanding CasePath pipeline: argument walk → `drainUppercasePrefix` →
`cutEliminateIdentityHops` → hop-count (expected `.leaf` only) → emit.

Plugin types: `InductiveLetMacro` (`DeclarationMacro`), `InductiveWritableLetMacro`,
`InductiveLeafMacro`, `InductiveWritableLeafMacro`, `InductiveCaseLeafMacro`. No
`InductiveBranchMacro`. Existing `InductiveMacro` / `InductiveWritableMacro` /
`InductiveCasePathMacro` become shared helpers or are deleted with the old names.

Omit-the-result-type and `some Protocol` on a freestanding **expression** declaration
were already tried and failed. Do not re-propose them. Do not re-propose expression
`#inductiveBranch`.

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Declaration `#inductiveLet` binds a concrete `Branch` | 1 | File-local `Blog` / `Author` + `readAuthorField` | `InductiveLetInferenceTests` |
| Formers exist; cut-elim; hop-count | 2 | Declare + expand | snapshots + diagnostics |
| Old names gone; call sites rewritten | 3 | Delete macros; rewrite `#inductive(` / `#inductiveWritable(` | compile + snapshots |
| Zero boxed existentials in `Sources/` + `Tests/` | 4 | Sweep + `any Inductive*` grep proxy | `ZeroAnyInductiveExistentialTests` or script |
| Docs / skills / CHANGELOG | 5 | Vision, DocC, skill prose, close `176e874` | `/context-review` |
| Land-ready commit | 6 | Commit & Tag | no feature-branch tag |

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-0 | [x] complete |
| phase-1 | [ ] not-started |
| phase-2 | [ ] not-started |
| phase-3 | [ ] not-started |
| phase-4 | [ ] not-started |
| phase-5 | [ ] not-started |
| phase-6 | [ ] not-started |

---

## Phase `phase-0` — [x]

> **Depends on:** _none (root)_

### Goal

Confirm the predecessor is landed and record that expression `#inductiveBranch` is
dead (D6) before Phase 1 spikes `#inductiveLet`.

### Prerequisites

Prior plan `2026-08-11-keyed-hop-identity-metatype-factories` landed (`0.4.26`).

### Steps

1. Confirm `0.4.26` is on `origin/master` and this worktree is rebased onto it.
2. Record the D6 kill: `5a3bece` (Judge RED) and `59319c4` (expression spike) —
   unannotated `Tail` does not infer; do not revive that declaration.
3. Leave leftover spike sources (`#inductiveBranch` in `Macros.swift`,
   `InductiveBranchInferenceTests`) for Phase 1 to replace. No other housekeeping
   files.

> Judge: exempt — housekeeping phase has no testable unit.

### Checklist

- [x] Predecessor `0.4.26` is the baseline
- [x] D6 expression-Branch kill recorded (`5a3bece`, `59319c4`)
- [x] Spike leftover deferred to Phase 1 (not cleaned in this node)

---

## Phase `phase-1` — [ ]

> **Depends on:** phase-0

### Goal

Prove that `#inductiveLet("p", \…)` emits a binding whose type is the concrete GADT
(`Leaf` or `Branch` from the factory IIFE); stop the plan if the binding is `()`,
`any`, or otherwise not a usable concrete path.

### Interfaces

- **Consumes:** existing `#inductive` expander IIFE; `InductiveKeyPath.leaf` / `.branch`
- **Produces:** `InductiveLetInferenceTests`; spike `@freestanding(declaration, names:
  arbitrary) #inductiveLet`. Replaces / unships expression `#inductiveBranch`

### Prerequisites

Prior plan `2026-08-11-keyed-hop-identity-metatype-factories` landed (`0.4.26`).
Expression `#inductiveBranch` D6 stop is recorded (`59319c4`).

### Judge

- `declarationLet_infersBranchBlogAuthorLeaf` — after `#inductiveLet("p",
  \Blog.owner.displayName)`, `p` has type
  `InductiveKeyPath.Branch<Blog, Author, InductiveKeyPath.Leaf<Author, String>>`
- `readAuthorField_acceptsDeclarationBinding` — `readAuthorField(p, from: blog)`
  compiles (copied constraint from `TypeConstrainedFunctionExamples.swift`)
- `threeHop_infersNestedBranch` — 3-hop `#inductiveLet` infers nested `Branch`
- `declarationLets_supportExtensionalMatch` — `p ~= q` compiles for two
  `#inductiveLet` bindings

These must fail (RED) before the spike implementation and pass (GREEN) after. A red
**binding is not a concrete `Branch`** (type `()`, `any Induction`, or `Tail`
uninferred on the emitted `let`) **stops the plan**.

Function-local vs type-member / file-level: record which scopes compile. Illegal
function-local is **not** a kill.

> Classify a CasePath hop-token failure separately. It is not a KeyPath kill (D4).

### Steps

1. Replace `Tests/InductiveMacroTests/InductiveBranchInferenceTests.swift` with
   `InductiveLetInferenceTests.swift` (file-local `Blog` / `Author`; `readAuthorField`
   matching the example helper). Cover at least one type-member or file-level binding.
   Add a scoped test that _records_ whether function-local `#inductiveLet` compiles.
2. Declare spike `#inductiveLet` (`DeclarationMacro`, `names: arbitrary`) that expands
   to `let <ident> = <existing IIFE>`. Remove the public expression `#inductiveBranch`
   spike from `Macros.swift`. Do **not** delete `#inductive` yet. Do **not** add
   hop-count gates yet (2-hop fixture is enough).
3. Run the Judge rows. If the kill rows stay red, write the stop reason and **do not
   start Phase 2**.
4. Optional in this spike only: `#inductiveWritableLet`; function-local scope matrix.
   Neither is a KeyPath kill criterion.

### Checklist

- [ ] `InductiveLetInferenceTests` exists and the four Judge rows are GREEN
- [ ] Legal scopes recorded (function-local vs type-member / file-level)
- [ ] Public expression `#inductiveBranch` is gone
- [ ] Old `#inductive` / `#inductiveWritable` still present (deletion is Phase 3)
- [ ] Verified by — `InductiveLetInferenceTests`
- [ ] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [ ] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-2` — [ ]

> **Depends on:** phase-1

### Goal

Ship `#inductiveLet` / `#inductiveWritableLet` and the three 1-hop expression Leaf
formers, with expansion-time identity cut-elim and hop-count diagnostics.

### Interfaces

- **Consumes:** Phase 1 declaration spike; `KeyPathLiteralParsingPass`;
  `InductiveKeyPathExprBuildPass`; `drainUppercasePrefix`
- **Produces:** `#inductiveLet`, `#inductiveWritableLet`, `#inductiveLeaf`,
  `#inductiveWritableLeaf`, `#inductiveCaseLeaf`; `InductiveBindingName` /
  `InductiveBindingStorage` / `InductiveBindingAccess`; `cutEliminateIdentityHops`;
  hop-count diagnostics

### Prerequisites

Phase 1 checklist all `[x]`. Phase 1 kill rows GREEN.

### Judge

- Snapshot: `#inductiveLet("title", \Blog.title)` expands to
  `let title = InductiveKeyPath.leaf(_H0.self)` (or equivalent IIFE)
- Snapshot: `#inductiveLet("name", \Blog.owner.displayName)` expands to
  `let name = …branch(_H0.self, tail: …leaf(_H1.self))`
- Snapshot: `#inductiveLeaf(\Blog.title)` expands to `InductiveKeyPath.leaf(_H0.self)`
- Snapshot: `#inductiveLet("owner", \Blog.self.owner)` equals a 1-hop leaf (one `_H0`)
- Diagnostic: `#inductiveLeaf` on a 2-hop path after cut-elim points at `#inductiveLet`
- Diagnostic: `#inductiveCaseLeaf(\Root1.Cases.branch.left)` after drain is 2-hop → error
- Compile: `#inductiveCaseLeaf(\Root1.Cases.direct)` is a legal Leaf

> These must fail (RED) before the implementation steps begin and pass (GREEN) after.

### Steps

1. Declare the five `public macro`s in `Sources/InductiveKeyPath/Macros.swift` and
   `Sources/InductiveCasePath/Macros.swift`. Register plugin types. Do not delete old
   `#inductive` names in this phase if that would break in-repo call sites (Phase 3
   owns deletion). Prefer adding the new names beside the old ones for one phase if
   the build requires it.
2. Implement `cutEliminateIdentityHops`: drop components named `self`; if the list is
   empty, restore a single `self`.
3. KeyPath / Writable declaration: parse → cut-elim → hop-count → wrap IIFE in
   `let <ident> = …`. 1-hop → `leaf`; 2+ → nested `branch`.
4. KeyPath / Writable / CasePath expression Leaf: parse → cut-elim → hop-count
   (`.leaf` only) → emit IIFE. CasePath: walk → `drainUppercasePrefix` → cut-elim →
   hop-count. Empty-after-drain remains today's `SelfHop` identity Leaf.
5. Diagnostics (error, on the expansion node), parallel to
   `InductiveTraversalMacroDiagnostic.requiresSingleHop`:

   ```text
   `#inductiveLeaf` requires a 1-hop path after identity cut-elimination; use `#inductiveLet`
   `#inductiveCaseLeaf` supports a single hop after Cases/identity drain; multi-hop CasePath uses @Prism or a manual Branch
   ```

6. Record MacroTesting snapshots for declaration Leaf/Branch, expression Leaf, writable
   twins, cut-elim Leaf, and the diagnostics.

### Checklist

- [ ] Five macros declared (`#inductiveLet`, `#inductiveWritableLet`, three expression Leaves)
- [ ] `InductiveBindingName` / `Storage` / `Access` vocabularies declared (no `StaticString` / `Bool` params)
- [ ] IIFE built from the cut-eliminated component list
- [ ] CasePath drain runs before hop-count
- [ ] No `#inductiveBranch` / `#inductiveCaseBranch` expression former
- [ ] Verified by — Phase 2 snapshots + hop-count diagnostics in `Tests/InductiveMacroTests`
- [ ] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [ ] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-3` — [ ]

> **Depends on:** phase-2

### Goal

Remove `#inductive` / `#inductiveWritable` from both modules and rewrite every in-repo
call site in the same phase so no intermediate tree exports a leftover `#inductive`.

### Interfaces

- **Consumes:** Phase 2 formers
- **Produces:** no `public macro inductive` / `inductiveWritable`; rewritten examples,
  tests, and snapshots

### Prerequisites

Phase 2 checklist all `[x]`.

### Judge

- `rg 'macro inductive[<(]' Sources/` is empty (no `inductive` / `inductiveWritable`
  declarations; `inductiveLet` / `inductiveLeaf` / `inductiveWritableLet` /
  `inductiveWritableLeaf` / `inductiveCaseLeaf` do not match this pattern — tighten the
  regex to the deleted names if needed)
- In-repo `#inductive(` / `#inductiveWritable(` call sites are gone
- Example `readAuthorField` / `readPostField` accept a `#inductiveLet` binding (or a
  factory), not an expression `#inductiveBranch`
- CasePath 1-hop sites use `#inductiveCaseLeaf`; multi-hop CasePath examples stay on
  `@Prism` / manual `Branch`

> These must fail (RED) before the rewrite and pass (GREEN) after.

### Steps

1. Delete the three old `public macro` declarations and their plugin entries. Confirm
   expression `#inductiveBranch` is absent.
2. Rewrite every `#inductive(` / `#inductiveWritable(` site:
   - 1-hop expression position → `#inductiveLeaf` / `#inductiveWritableLeaf`
   - named binding or type/file member → `#inductiveLet` / `#inductiveWritableLet`
   - expression-position multi-hop → factory `leaf` / `branch`
3. Convert CasePath **1-hop** sites only. Leave multi-hop CasePath examples on `@Prism` /
   manual `Branch`.
4. Keep the labeled manual `step:` / `hopID:` contrast in `BasicExamples.swift`.
5. Do **not** pop `stash@{0}`.
6. Re-record snapshots that still mention `#inductive` / `#inductiveWritable`.

### Checklist

- [ ] No `public macro inductive` or `inductiveWritable`
- [ ] KeyPath / Writable examples and tests use `#inductiveLet` / `#inductiveLeaf` / factories
- [ ] CasePath 1-hop sites use `#inductiveCaseLeaf` only
- [ ] Verified by — compile of example targets + updated `Tests/InductiveMacroTests`
- [ ] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [ ] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-4` — [ ]

> **Depends on:** phase-3

### Goal

Leave zero **heap-boxed** `InductiveKeyPath*` / `InductiveWritable*` /
`InductiveCasePath*` existentials in `Sources/` and `Tests/` (D5). The `any …` grep
is the proxy.

### Interfaces

- **Consumes:** Phase 3 tree
- **Produces:** rewritten helpers / tests that no longer form those existentials; a
  mechanical grep gate

### Prerequisites

Phase 3 checklist all `[x]`.

### Judge

- Repo grep over `Sources/` and `Tests/` for `any InductiveKeyPath`,
  `any InductiveKeyPathElement`, `any InductiveWritable`, and `any InductiveCasePath`
  has **zero** hits (proxy for “no outlined existential box”)
- Typealiases `InductiveKeyPathElement` / `InductiveWritableKeyPathElement` /
  `InductiveCasePathElement` remain only if they are never written as existentials
- `some InductiveKeyPathElement` / generic `Other:` / `withBorrowedWitness` sites
  are **not** hits

> These must fail (RED) before the sweep and pass (GREEN) after. Do not weaken the grep.

### Steps

1. Enumerate every hit. Rewrite each site to a concrete `Leaf` / `Branch`, a generic
   `some Induction` parameter, or a borrowed-witness entry that does not spell the
   forbidden existential.
2. Add a test or script (preferred: a Swift Testing suite that shells out or a
   `Tests/` fixture driven by an existing helper) that fails the phase if a hit
   reappears. If a script is added under `.claude/`, it is brew bash 5 only.
3. Docs under `Vision.md` are **out of this phase** (Phase 5).

### Checklist

- [ ] Zero `any Inductive*` grep hits in `Sources/` and `Tests/` (boxed-existential proxy)
- [ ] Mechanical gate committed
- [ ] Verified by — the Phase 4 grep gate
- [ ] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [ ] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-5` — [ ]

> **Depends on:** phase-4

### Goal

Finalise the public constructor surface, update documentation and skills, record
CHANGELOG, and close bug `176e874`.

### Prerequisites

Phase 4 checklist all `[x]`.

> Judge: exempt — documentation and export phase.

### Steps

1. Audit `Sources/` — `public` on the five new macros; no leftover `public` on deleted
   names or on expression `#inductiveBranch`.
2. DocC on each new former: declaration vs expression role; hop-count-after-cut-elim;
   sibling name on mismatch. `#inductiveCaseLeaf` must say multi-hop stays `@Prism` /
   manual `Branch`. `#inductiveLet` must say the name argument is the introduced `let`.
3. Rewrite `Vision.md` / `VisionSupplement.md` constructor examples. Replace existential
   `#inductive` and retarget Vision `#keypath` examples to `#inductiveLet` (same role,
   this plan's name). Remove any stale `AnyInductiveKeyPath` snippet presented as
   current API.
4. Update `inductive-keypath` and `swift-macro-expert`. Update
   `vision-consistency-review` dispatch prompt if it still expects `#inductive` → `any`
   or expression `#inductiveBranch`.
5. Confirm README Reference Documents and any CLAUDE.md overview-table rows that name
   constructor APIs still match the new formers, or record N/A if those tables do not
   list `#inductive`.
6. No new skills. This plan only updates existing skills (`inductive-keypath`,
   `swift-macro-expert`, `vision-consistency-review`). Do not invoke `skill-creator`.
7. Remove stale `#inductive` / `#inductiveWritable` / `any InductiveKeyPathElement`
   constructor references from CLAUDE.md if present; otherwise N/A.
8. Run `/context-review`; resolve all Must-fix items before proceeding.
9. Add CHANGELOG entries for Phases 1–5. **Removed:** `#inductive`, `#inductiveWritable`
   (both modules) and their `any …Element` constructor types. **Note:** expression
   `#inductiveBranch` was spiked and withdrawn. Update the Evolution-series
   overall-progress table in `CHANGELOG.md` for this plan.
10. Close git-bug `176e874` only after the new names are the only constructors.
11. Do not close `848106fa`, `09362b22`, or `4c96ebfd` unless a Phase 5 edit fully
    resolves that bug.

### Checklist

- [ ] All new public macros have DocC comments
- [ ] Vision.md reflects current API (no existential `#inductive`; `#keypath` retargeted)
- [ ] README / CLAUDE.md reference-doc rows updated, or explicit N/A
- [ ] New skills created via `skill-creator` — N/A (this plan only updates existing skills)
- [ ] Stale skill / constructor references removed from CLAUDE.md, or explicit N/A
- [ ] Skills updated (`inductive-keypath`, `swift-macro-expert`, `vision-consistency-review` as needed)
- [ ] `/context-review` run; all Must-fix items resolved
- [ ] CHANGELOG entries added for all phases; Removed section lists old macros
- [ ] CHANGELOG Evolution-series overall-progress table updated for this plan
- [ ] Bug `176e874` closed
- [ ] `swiftformat .` run; reformatted files staged
- [ ] `swiftlint` reports zero violations
- [ ] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-6` — [ ]

> **Depends on:** phase-5

### Goal

Create the plan-final commit on the feature branch. The annotated release tag is not
created here — it is computed at land from the header `Release:` kind and origin's max
tag (Plan 3.2 / 3.8).

### Prerequisites

Phase 5 checklist all `[x]`.

> Judge: exempt — commit-and-tag phase has no testable unit.

### Steps

1. `git status` — confirm working tree is clean (or only intentional final files).
2. Stage any files not yet committed. Never stage `plans/INDEX.md`.
3. Commit with message naming the plan **label**, not an invented version:

   ```text
   Plan 2026-08-12-inductive-leaf-branch-term-formers · Phase 6 — Commit & Tag

   Declaration #inductiveLet / #inductiveWritableLet and expression #inductiveLeaf
   (writable / CasePath Leaf) replace existential #inductive / #inductiveWritable.
   Expression #inductiveBranch was withdrawn (D6). Sources/ and Tests/ contain no
   any InductiveKeyPath* / any InductiveWritable* / any InductiveCasePath*.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on the feature branch for the release.

### Checklist

- [ ] Working tree clean after final commit
- [ ] Commit message names plan label and release kind
- [ ] No release annotated tag created on this branch
- [ ] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---

## Open Questions

None. Interview Groups A–G closed on the original expression design. The 2026-08-13
amendment (D11–D15) follows the D6 kill plus the user's choice of a declaration former.
Function-local legality is a Phase 1 _record_, not an open product question.
