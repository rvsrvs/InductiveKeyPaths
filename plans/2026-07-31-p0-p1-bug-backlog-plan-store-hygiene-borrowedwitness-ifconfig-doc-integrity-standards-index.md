# P0/P1 Bug Backlog: Plan-Store Hygiene, BorrowedWitness `#if`, Doc Integrity, Standards Index

> **Release:** patch
> **Landed:** 0.3.22
> **Depends on:** _none_
> **Kind:** tooling + macro correctness — no public API redesign; no `Package.swift` dependency changes

---

## Overview

Session triage of open git-bug items produced a short priority list. This plan clears every
**P0** and **P1** item from that list end-to-end:

| Priority | ID | Work |
|---|---|---|
| P0 | `3c57862` (kind:plan hygiene) | Correct false/stale land labels and projection drift for Wiki Federation; do **not** implement federation |
| P0 | `9fc4e06` | Teach `@BorrowedWitness` to honor `#if`, then gate ops-protocol `componentKeyPaths` under `#if !EMBEDDED_SWIFT`; close the bug |
| P1 | `1b00d83` (residual) | 0.3.14 coding-standards-split already claimed close of the flat 17/18 symptom; ship the **residual** mechanical hierarchy-README completeness guard and reconcile store status (close residual / re-open+close / leave closed with residual comment — see Phase 0/4) |
| P1 | `0d38566` | Extend doc integrity beyond formal file links: validate formal `#fragment` heading ids and bare `` `*.md` `` mentions; close the bug |

**Out of this plan’s bug list (explicit):** `f38d50b` (workflow testing / promote `workflow-review` — P2 roadmap), full Wiki Federation implementation, and the DO draft
`plans/2026-07-30-self-improving-discovery-optimization-for-ai-tooling.md` (confirm track state via `git status`; leave out of scope — do not implement or force-add).

### Delivered vs. deferred

| | Current state | This plan’s end state |
|---|---|---|
| Wiki plan store (`3c57862`) | Labels/projection may disagree with reality (e.g. false `landed:0.4.0`, phases `not-started` while tags/INDEX tell another story) | Labels + plan header + known projection signals are **truthful**; federation content **unchanged** |
| `@BorrowedWitness` + `#if` | Generator reads protocol members syntactically and drops `#if`-wrapped members in **every** build | Inactive `#if` arms stripped via pure evaluator + expansion-unit flags; supported forms cover in-tree `EMBEDDED_SWIFT` / `!EMBEDDED_SWIFT` |
| Ops-protocol `componentKeyPaths` | Restated **ungated** on three `@BorrowedWitness` ops protocols (Embedded desync risk) | Gated `#if !EMBEDDED_SWIFT` (heap `[String]` policy; same restatement gate on all three ops protocols); full Swift examples/tests still green; **`9fc4e06` closed** |
| coding-standards index | Flat 17/18 layout gone (0.3.14 split **claimed** close of `1b00d83`); no mechanical “leaf listed in hierarchy README” guard | Checker + bats; store status for `1b00d83` **reconciled** with residual guard shipped |
| Doc reference integrity | `check-doc-links.sh` resolves relative `*.md` file targets only | Also: formal `#fragment` → heading id; bare `` `*.md` `` mentions → file; main tree clean under extended checker; **`0d38566` closed** (no free-prose `§N` renumber checks) |
| Workflow testing (`f38d50b`) | Open roadmap bug | **Deferred** |
| Wiki federation content | In-progress / land-truth messy | **Deferred** (hygiene only) |
| DO discovery bootstrap draft | Present on disk as a full plan file; track state via `git status` (often untracked / not in INDEX) | **Deferred** (leave out of scope; do not implement or force-add) |

### Unchanged behaviors

- Public Copyable optic API surface (names, operators, macro spellings) for full Swift builds.
- `Package.swift` dependencies (no add/remove/bump).
- Master-safe land path (bot never merges or pushes `master`).
- Existing formal relative `*.md` **file** link checking (extended, not replaced).
- Wiki vault content and federation design specs (no page moves).
- Partial-store git-bug access remains under `with_store_lock` / `with_gitbug_lock`.
- Feature branches still never stage `plans/INDEX.md` (master-only land fill).

---

## Non-Goals

- Implement Wiki Federation Split Design phases (page map, forest repos, publish rewrite).
- Import or implement the DO / discovery-optimization draft plan.
- Close or implement `f38d50b` (workflow coverage, promote `workflow-review`, lower/raise audit).
- Full Embedded-Swift peel Phase 6 matrix beyond what is required to prove `9fc4e06`.
- Free-prose `§N` / “see §4–§6” renumber verification against heading text.
- Public symbol renames or removals; CHANGELOG **Removed** entries.
- New project skills (scripts + bats only).
- `Package.swift` dependency changes.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `#if` evaluation in the macro is subtle (active compilation conditions vs pure syntax) | Med | Pure injectable evaluator + pinned AST (D1/Phase 2); unit tests with `activeFlags` set/unset; MacroTesting default-unset expansion; no full preprocessor |
| Wiki land truth is messy (tags vs labels vs INDEX) | Med | Phase 0 is **audit-only**; Phase 1 only rewrites labels/header/projection to match **evidence** — never invent a land or retag history |
| Doc checker too noisy on historical prose | Med | Scope strictly: formal `#fragment` + bare `` `*.md` ``; leave free-prose `§` alone (D2); Phase 5 fixes or scopes current-tree hits before close |
| Phase stalls mid-plan | Low | **Parallel-safe DAG after Phase 0:** hygiene (1) ‖ macro (2→3) ‖ standards-index (4→5). Phase 3 depends on 2 only; Phase 5 depends on 4 only; each phase commits with green gates |

---

## Global Constraints

- Swift 6 strict concurrency; `-warnings-as-errors` on first-party targets.
- Zero warnings mandatory; fix all before phase complete.
- No unapproved `Package.swift` dependency changes.
- No `nonisolated(unsafe)` / `@unchecked Sendable` unless this plan documents why (it does not).
- Mechanism scripts: brew bash 5 only (`#!/opt/homebrew/bin/bash`); no Python/Perl for project logic; JS harness-only under `.claude/workflows/`.
- All new/changed scripts: `shellcheck` + `shfmt -d -i 4 -ci`; bats wired into existing test entrypoints where present.
- git-bug store access only under `with_store_lock` / `with_gitbug_lock`.
- Never push or merge `master`; land ends at merge-ready PR.
- Do not stage `plans/INDEX.md` on this feature branch.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Worktree/land-truth audit; DO draft left untouched; baseline for hygiene |
| 1 | Plan-store / INDEX hygiene | Truthful `3c57862` labels/header/signals; P0 hygiene done |
| 2 | `@BorrowedWitness` `#if` support | Pure evaluator + expansion flags; active members only under `#if` |
| 3 | Gate ops-protocol `componentKeyPaths` | Apply gating; full Swift + Phase 2 inactive-arm proof; **close `9fc4e06`** |
| 4 | Coding-standards hierarchy index | Mechanical completeness check; reconcile **`1b00d83` residual** |
| 5 | Doc integrity (anchors + bare mentions) | Extended checker + tree clean + bats; **close `0d38566`** |
| 6 | Exports, Docs, CHANGELOG | Docs notes, CHANGELOG Fixed entries, bug closures recorded |
| 7 | Commit & Tag | Merge-ready land; version at land from **patch** |

---

## Decision Log

> **Architectural Notes stand-in:** this is a tooling + macro-correctness plan; Decision Log D1–D4
> (table + prose below) is the architectural record in lieu of a separate Architectural Notes section.

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Teach `@BorrowedWitness` to honor `#if` via pure injectable evaluator | Ops restatements left ungated because the macro dropped gated members | (a) restructure protocols / drop restatement; (b) evaluate `#if` in generator with injectable flags; (c) leave Embedded broken | **(b)** |
| D2 | Doc integrity = formal `#fragment` + bare `` `*.md` `` | Free-prose `§N` is unbounded and noisy | (a) full prose § resolver; (b) fragment + bare mention only; (c) file links only (status quo) | **(b)** |
| D3 | Residual after 0.3.14 = hierarchy README completeness guard | 0.3.14 split claimed close of flat 17/18 (`1b00d83`); process gap remains | (a) ignore residual; (b) claim re-close without guard; (c) mechanical leaf↔README check + reconcile store | **(c)** |
| D4 | Plan-store hygiene only for `3c57862` | False/stale land labels poison triage and land tooling | (a) implement federation; (b) labels/header/projection only; (c) ignore | **(b)** |

### D1 — `@BorrowedWitness` evaluates `#if`

The three operations protocols restate `componentKeyPaths` so the borrowed-witness vtable still sees the member. Wrapping that restatement in `#if !EMBEDDED_SWIFT` currently **drops** the member from the generated vtable in **every** build (including full Swift), because the generator walks protocol members syntactically and does not evaluate `IfConfigDeclSyntax`. Teaching the generator to strip inactive arms restores the intended Embedded surface without restructuring the ops protocol stack.

**Evaluation seam (required — implementable without MacroTesting compile flags):**

1. Extract a **pure** helper used by the member walker, e.g.  
   `isIfConfigConditionActive(_ condition: ExprSyntax, activeFlags: Set<String>) -> Bool`  
   (and a small walker entry that accepts `activeFlags: Set<String>`).
2. **Production expansion path:** when the walker runs from the macro, pass `activeFlags` for the expansion unit:
   - Preferred: derive from `MacroExpansionContext` / SwiftIfConfig `buildConfiguration` when the toolchain surfaces it.
   - Fallback (full-Swift package targets today): `activeFlags = []` (`EMBEDDED_SWIFT` unset). Document that a real Embedded target which defines the flag must feed the same name into `activeFlags` when config is available.
3. **Tests (two layers):**
   - **Unit tests** call the pure helper / walker with `activeFlags = []` and `activeFlags = ["EMBEDDED_SWIFT"]` — this is the only required way to prove **inactive** `#if !EMBEDDED_SWIFT` (flag set) and **active** bare `#if EMBEDDED_SWIFT`.
   - **MacroTesting / `assertMacro`:** default-unset expansion only (`activeFlags` empty equivalent): `#if false` absent; bare `#if EMBEDDED_SWIFT` absent; `#if !EMBEDDED_SWIFT` **present**. Do **not** require MacroTesting to inject compilation conditions (it has no public API for that).

Intended ops-protocol shape after the generator can honor `#if` (illustrative; `KeyPathOperations` shape — `WritableKeyPathOperations` matches; `CasePathOperations` restates the same gated member even though it does **not** refine `ComponentPathReflecting`):

```swift
@BorrowedWitness
protocol KeyPathOperations {
    // Restated so the borrowed-witness vtable still sees the member.
    // Gated like ComponentPathReflecting: inactive when EMBEDDED_SWIFT is set.
#if !EMBEDDED_SWIFT
    var componentKeyPaths: [String] { get }
#endif
}
```

### D2 — Scoped doc integrity

`check-doc-links.sh` already proves relative Markdown **file** targets exist. This plan extends that family (same script or a tightly coupled sibling invoked from the same gate) to:

1. Formal links with `#fragment` — fragment must match a heading-derived id in the target file.
2. Bare code-span mentions of `*.md` paths — path must resolve as a repo-relative or source-relative file.

**Extraction note (must not reuse `strip_code` unchanged):** the existing `strip_code` helper
removes **every** inline `` `…` `` span before formal-link extraction so code samples do not
yield false link hits. Bare-mention validation needs a **separate** pass that _inspects_
code spans for `*.md` paths (and still ignores fenced blocks and formal markdown links under
their existing rules). Reusing `strip_code` as-is would make bare mentions invisible.

Free-prose “see §4–§6” renumbering is **out of scope** (unbounded false positives).

### D3 — Hierarchy index completeness

After the coding-standards split, navigation is hub map (`SKILL.md`) + **per-hierarchy**
`README.md` with local numbering. Hierarchies are **not** single-level under `references/`:
top-level areas (`bash/`, `context/`, `governance/`, `workflow/`) and nested
`swift/{core,embedded,macros,testing,ui}/` each have their own `README.md`. There is **no**
`references/swift/README.md`.

Mechanical roots: every directory under `coding-standards/references/` that **contains a
`README.md`** (aligned with the hub map). For each such hierarchy, every **immediate** leaf
matching `NN-*.md` (leading zero-padded decimal prefix + hyphen, e.g. `01-Foo.md`,
`10-Recording.md`) must appear as a link or explicit path entry in that hierarchy’s
`README.md`. `README.md` itself is not required to list itself.

**Nested subdirectories:** a directory link (or explicit directory entry) in the hierarchy
README is sufficient; the checker does **not** require every nested file under a subdirectory
to be listed in the parent README (child hierarchies with their own `README.md` are separate
roots). Non-`NN-*.md` names (e.g. `4.4.1-….md`) are **out of scope** unless they are already
linked from that hierarchy’s README (linked extras may be validated as existing files, but
are not required to exist by the completeness rule).

This prevents silent drift. Store handling of `1b00d83` is a **reconcile** after the 0.3.14 land claim (see Phase 0/4), not a second independent product fix of the flat index.

### D4 — Hygiene without federation

`3c57862` is `kind:plan`, not a library defect. Phase 0 audits tags, plan header `Landed:`, phase labels, and INDEX row. Phase 1 rewrites only what evidence supports (e.g. remove false `landed:0.4.0` when max tag is not `0.4.0`; align phases if a real land already happened). No wiki page migration, no forest provisioning.

---

## Bugs addressed

| Bug | Phase(s) | Closure criterion |
|---|---|---|
| `3c57862` | 0–1 | Not “closed as fixed product” — store/projection truthful; plan remains `kind:plan` with accurate status |
| `9fc4e06` | 2–3 | Macro + gated protocols; pure-evaluator + full-Swift tests green; `git bug bug status` closed |
| `1b00d83` | 0, 4 | Phase 0 records store status vs 0.3.14 “Closes” claim; Phase 4 ships residual checker + bats; **reconcile** (close if open; re-open+close with residual note if falsely open; if already closed, leave closed and comment that residual guard shipped under this plan) |
| `0d38566` | 5 | Extended checker + **main tree clean** + bats green; bug closed |
| `f38d50b` | — | **Not** closed; deferred |

---

## Phase 0 — Housekeeping

### Goal

Establish a clean, evidence-based baseline before any label or code edits: worktree state, wiki-plan land truth, bug store status (including `1b00d83` vs 0.3.14 claim), and DO draft track state.

### Interfaces

- **Consumes:** none (audit only).
- **Produces:** written notes in the phase commit message / checklist (land-truth verdict for `3c57862`; `1b00d83` store status; DO draft track state); no product code.

### Prerequisites

Prior unrelated work committed or left intentionally out of scope (DO draft must not be implemented here).

### Steps

1. Run worktree pre-flight:
   `bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight`
   (Use `--rebase` only when the tree is clean enough; **do not** touch, stage, or commit the DO draft unless the user orders it.)
2. `git status` — record whether
   `plans/2026-07-30-self-improving-discovery-optimization-for-ai-tooling.md` is untracked, tracked-dirty, or absent; leave it out of scope either way. Do not implement DO work.
3. Under `with_store_lock`, show open bugs and full `3c57862` labels; record:
   - presence/absence of `landed:0.4.0` (or any `landed:*`)
   - phase label states
   - plan file header `Landed:`
   - `git tag` max and any tag whose message references wiki federation
   - `plans/INDEX.md` row for the wiki federation slug
4. Confirm store status for target bugs:
   - `9fc4e06`, `0d38566`: expect **open** (halt and re-scope if already closed elsewhere).
   - `1b00d83`: record open **or** closed. Note that landed plan
     `2026-07-30-coding-standards-split` (`Landed: 0.3.14`) header claims **Closes `1b00d83`**. Phase 4 residual guard does not assume the store still shows open.
5. Note generator path for Phase 2 (`BorrowedWitness` / `ProtocolDeclSyntax+BorrowedWitness` or current name under `Sources/InductiveCasePathSyntax/`).

### Checklist

- [x] Worktree pre-flight passed on `wt/slot2` (or assigned slot branch)
- [x] DO draft track state recorded via `git status`; left out of scope
- [x] Land-truth notes recorded for `3c57862` (evidence only)
- [x] Open status confirmed for `9fc4e06`, `0d38566`
- [x] `1b00d83` store status recorded (open vs closed) against 0.3.14 “Closes” claim
- [x] No product code changes in this phase

**Phase 0 land-truth notes (evidence only, 2026-07-31):**

| Signal | Evidence |
|---|---|
| DO draft | Untracked `plans/2026-07-30-self-improving-discovery-optimization-for-ai-tooling.md` — out of scope |
| `3c57862` labels | `landed:0.4.0` present; all `phase/phase-0`…`phase-8`:`not-started`; open |
| Wiki plan header | `plans/2026-07-30-wiki-federation-split-design.md` has `Landed: 0.3.21` |
| Tag | Annotated `0.3.21` message: `plan: 2026-07-30-wiki-federation-split-design` |
| Max tag | `0.3.21` (so `landed:0.4.0` is false / impossible) |
| INDEX row | Wiki federation slug **complete** / version **0.3.21** |
| `9fc4e06` | open |
| `0d38566` | open |
| `1b00d83` | **still open** in store (despite 0.3.14 coding-standards-split “Closes” claim) |
| Generator | `Sources/InductiveCasePathSyntax/ProtocolDeclSyntax+BorrowedWitness.swift` |

---

## Phase 1 — Plan-store / INDEX hygiene (`3c57862`)

### Goal

Make plan-store labels and related projection signals for Wiki Federation **match evidence**, without implementing federation.

### Interfaces

- **Consumes:** Phase 0 land-truth notes.
- **Produces:** Corrected git-bug labels and/or plan header fields under store lock; no wiki content changes. **Does not** stage `plans/INDEX.md` on the feature branch (master-only fill remains law).

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. If a false `landed:0.4.0` (or other impossible `landed:*` relative to max tag) is present, remove it under `with_store_lock` / `with_gitbug_lock`.
2. If evidence shows the plan **did** land as a concrete version (annotated tag + merge), stamp `Landed:` and phase labels to match that evidence using existing plan-bug helpers — do not invent tags.
3. If evidence shows the plan **did not** land, keep phases accurate (`not-started` / in-progress as true); ensure no premature `landed:*`.
4. Document the final state in the phase commit message (before → after labels).
5. Do **not** run wiki migration scripts; do **not** open federation implementation phases.

### Checklist

- [x] No false `landed:0.4.0` (or equivalent impossible land label) remains on `3c57862`
- [x] Phase labels and plan header agree with tag/merge evidence
- [x] No `plans/INDEX.md` staged on this branch
- [x] No wiki vault content changes
- [x] `script-review` N/A or green if any helper scripts touched
- [x] `markdown-review` on any plan-header prose touched; findings fixed

**Phase 1 before → after (`3c57862`):**

| | Before | After |
|---|---|---|
| `landed:*` | `landed:0.4.0` (impossible; max tag 0.3.21) | `landed:0.3.21` |
| phases 0–8 | all `not-started` | all `complete` |
| status | open | **closed** (`finish-land`) |
| INDEX / plan header | already complete / `Landed: 0.3.21` | unchanged (no INDEX staged) |

---

## Phase 2 — `@BorrowedWitness` `#if` support

### Goal

The `@BorrowedWitness` generator includes protocol members only when their enclosing `#if` configuration is active under the D1 pure evaluator + expansion-unit `activeFlags` (in-tree `EMBEDDED_SWIFT` forms).

### Interfaces

- **Consumes:** current `@BorrowedWitness` generator and ops protocol shapes (pre-existing; Phase 0 notes path).
- **Produces:** pure `activeFlags`-parameterized `#if` evaluation + walker; production expansion wiring; unit tests (flag set/unset) + MacroTesting default-unset cases.

### Prerequisites

Phase 0 checklist all `[x]`. (Independent of Phase 1 store hygiene — macro path may proceed in parallel after Phase 0.)

### Steps

1. Locate member collection in the BorrowedWitness generator (e.g. `ProtocolDeclSyntax+BorrowedWitness.swift` / related generation files).
2. Implement the **D1 evaluation seam**: pure condition/walker helpers taking `activeFlags: Set<String>`; recurse into `IfConfigDeclSyntax` under the **pinned policy** below. Wire the macro expansion path to supply `activeFlags` (buildConfiguration when available; else `[]` for full-Swift). Comment the policy and unsupported forms next to the helper (no full preprocessor).

   **Pinned `#if` evaluation policy:**
   - **Supported condition AST (required):** bare `true` / `false`; identifier `EMBEDDED_SWIFT`; prefix-`!` of that identifier (`!EMBEDDED_SWIFT`). No other operators or compound conditions are required for this plan.
   - **Clause selection:** walk `IfConfigDecl` clauses in source order; take the first clause whose condition is **active**; if none, take an `#else` clause when present. Members outside any `IfConfigDecl` are always included.
   - **Active means (relative to `activeFlags`):** `true` → active; `false` → inactive; `EMBEDDED_SWIFT` → active iff `"EMBEDDED_SWIFT" ∈ activeFlags`; `!EMBEDDED_SWIFT` → active iff `"EMBEDDED_SWIFT" ∉ activeFlags`.
   - **Production default:** full-Swift package expansion uses `activeFlags = []` unless config supplies the flag.
   - **`#elseif`:** same supported-AST rule; unsupported condition shapes → clause **inactive**, continue (do not crash).
   - **Unknown identifiers / compound conditions** (e.g. `os(…)`-style, `&&`/`||`, parenthesized forms beyond the supported set): clause **inactive**; document in the helper comment. Nested `IfConfigDecl` inside an already-active arm: recurse with the same `activeFlags`.
3. **Tests (required matrix):**
   - **Unit tests on the pure helper/walker:**
     - `activeFlags = []`: `#if false` → exclude; `#if EMBEDDED_SWIFT` → exclude; `#if !EMBEDDED_SWIFT` → **include**.
     - `activeFlags = ["EMBEDDED_SWIFT"]`: `#if EMBEDDED_SWIFT` → **include**; `#if !EMBEDDED_SWIFT` → **exclude** (this is the mandatory inactive-`!EMBEDDED_SWIFT` proof).
   - **MacroTesting default-unset expansion:** member under `#if false` absent; under `#if !EMBEDDED_SWIFT` present on full-Swift expansion. Do not require compile-flag injection into MacroTesting.
4. Full package build green with zero warnings.

### Checklist

- [x] Pure evaluator / walker accepts injectable `activeFlags`
- [x] Production expansion wires `activeFlags` (config or default `[]`)
- [x] Supported forms pinned: `true` / `false` / `EMBEDDED_SWIFT` / `!EMBEDDED_SWIFT`; unsupported shapes documented as inactive
- [x] Unit tests cover flag-unset **and** flag-set matrices (including inactive `#if !EMBEDDED_SWIFT`)
- [x] MacroTesting covers default-unset expansion (`#if false` / `#if !EMBEDDED_SWIFT` present path)
- [x] Verified by — pure-evaluator unit tests + MacroTesting cases added this phase
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files (or Grok: targeted `swift build`)
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 3 — Gate ops-protocol `componentKeyPaths` (close `9fc4e06`)

### Goal

Gate the three operations-protocol restatements of `componentKeyPaths` with `#if !EMBEDDED_SWIFT`, prove full Swift still works, and close `9fc4e06`.

### Interfaces

- **Consumes:** Phase 2 generator `#if` support (pure evaluator + tests).
- **Produces:** Gated restatements on `KeyPathOperations`, `WritableKeyPathOperations`, `CasePathOperations` (names as in tree); updated comments; closed bug `9fc4e06`.

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Wrap the restated `componentKeyPaths` requirements on the three `@BorrowedWitness` operations protocols in `#if !EMBEDDED_SWIFT`, matching the heap `[String]` / full-Swift-only policy used on `ComponentPathReflecting` for the KeyPath ops protocols. Apply the **same** gate to the restatement on `CasePathOperations` even though it does **not** refine `ComponentPathReflecting`.
2. Update the adjacent comments that currently explain why gating was impossible — replace with a durable rationale (restatement needed for the borrowed vtable; gate is safe once the generator honors `#if` via the pure evaluator).
3. Confirm full Swift via the phase’s Verified-by suite: `BorrowedWitnessExamples` and related tests still see `componentKeyPaths` on borrowed witnesses.
4. **Inactive-arm proof (mandatory gate):** rely on **Phase 2 pure-evaluator unit tests** with `activeFlags = ["EMBEDDED_SWIFT"]` proving `#if !EMBEDDED_SWIFT` excludes the member (and flag-unset includes it). Do **not** treat `EmbeddedGADTSmoke` (host-degraded, no Package `EMBEDDED_SWIFT` flag today) as proof. Optional: note residual follow-up for a real Embedded CI matrix (out of Non-Goals).
5. Close `9fc4e06` under store lock with a comment pointing at this plan + phase.

### Checklist

- [x] Three ops protocols gate `componentKeyPaths` under `#if !EMBEDDED_SWIFT`
- [x] `9fc4e06` closed in git-bug
- [x] Verified by — existing BorrowedWitness example/tests (full Swift `componentKeyPaths` still present) **and** Phase 2 pure-evaluator unit tests (`activeFlags` set/unset for inactive vs active `#if !EMBEDDED_SWIFT`) **and** Phase 2 MacroTesting default-unset expansion
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — Coding-standards hierarchy index completeness (`1b00d83` residual)

### Goal

Prevent hierarchy README drift with a mechanical check; **reconcile** `1b00d83` store status with the residual guard (0.3.14 already claimed close of the flat 17/18 symptom).

### Interfaces

- **Consumes:** Phase 0 notes (`1b00d83` store status); `.claude/skills/coding-standards/references/**` layout after the split (multi-level; D3).
- **Produces:** e.g. `.claude/scripts/check-coding-standards-index.sh` (name flexible) + bats; store comment/status reconcile for `1b00d83`; optional wire into an existing commit/review gate if one already runs sibling checkers.

### Prerequisites

Phase 0 checklist all `[x]`. (**Independent of the macro path** — does not require Phase 2 or 3.)

### Steps

1. Implement the D3 rule mechanically:
   - **Roots:** every directory under `.claude/skills/coding-standards/references/` that contains a `README.md` (includes `bash/`, `context/`, `governance/`, `workflow/`, and `swift/{core,embedded,macros,testing,ui}/`; does **not** assume `references/swift/README.md`).
   - **Leaves required in that README:** immediate children matching `NN-*.md` (leading decimal digits + hyphen). `README.md` is not required to list itself.
   - **Nested dirs:** a directory link/entry in the parent README is enough; do not require listing every nested file. A child dir that itself has `README.md` is a separate root.
   - **Non-`NN-*.md`:** not required by the completeness rule.
   - Hub `SKILL.md` remains the top-level router (already present; not part of this checker’s leaf set unless a root’s README is missing entirely — out of scope if hub already routes).
2. Implement the checker in brew bash 5; fail non-zero on missing entries.
3. Add bats for: complete tree (pass), missing README line for an immediate `NN-*.md` leaf (fail), README not required to list itself, nested-dir-only link does not force listing every nested file.
4. Fix any current drift the checker finds in-tree.
5. **Reconcile `1b00d83` under store lock** (using Phase 0 status):
   - If **open:** close with a comment that the 17/18 symptom is obsolete post-0.3.14 and the residual process gap is this checker.
   - If **closed** (per 0.3.14 claim): leave closed; add a comment that this plan shipped the residual hierarchy-README completeness guard (do **not** invent a second close as if the flat-index bug were still open).
   - If store and land claim **disagree** in a way that needs a re-open: re-open only with a residual-process comment, ship the guard, then close — never silently ignore the conflict.

### Checklist

- [x] Checker script shipped and executable
- [x] bats cover pass/fail cases above (including multi-level roots)
- [x] Current tree clean under the checker
- [x] `1b00d83` store status reconciled (closed-with-residual-note / already-closed+comment / re-open+close path as evidence requires)
- [x] Verified by — new bats
- [x] `shellcheck` + `shfmt -d -i 4 -ci` clean on new/changed scripts
- [x] `script-review` run on new scripts; findings fixed
- [x] Swift phase-gate categories 1–2 N/A (no Swift in this phase)
- [x] Swift phase-gate categories 3–5 N/A (script-only; `shellcheck`/`shfmt`/`script-review` stand in)
- [x] No Swift changes; if any are introduced, full Swift phase gate applies instead of the N/A rows above

---

## Phase 5 — Doc integrity: anchors + bare mentions (close `0d38566`)

### Goal

Extend doc integrity tooling so formal `#fragment` links and bare `` `*.md` `` mentions cannot silently rot; make the **main tree green** under the extended checker; close `0d38566`.

### Interfaces

- **Consumes:** `.claude/scripts/check-doc-links.sh` and its bats.
- **Produces:** extended checker behavior (same script or sibling invoked beside it) + bats; fixed or scoped current-tree hits; free-prose `§` still out of scope (D2).

### Prerequisites

Phase 4 checklist all `[x]` (script chain only — not the macro path).

### Steps

1. Formal links: when a relative target includes `#fragment`, resolve the file (existing rules), then verify the fragment matches a heading-derived id in the target (GitHub/GFM-style slug rules as already used in-repo if any; otherwise document the slug algorithm in the script header). Formal-link extraction may continue to use (or share) the existing strip of fenced/inline code so sample links are not false-positived.
2. Bare mentions: **separate extraction pass** (D2) — scan the raw (or fence-stripped-only) source for inline code spans matching a `*.md` path pattern (e.g. `` `path/to/File.md` `` and simple root essay names ending in `.md` if already a convention); require each path to resolve as a repo-relative or source-relative file. **Do not** feed bare-mention detection through `strip_code` unchanged (that helper deletes every `` `…` `` span and would make this check a no-op). Still ignore fenced code blocks for bare-mention hits if that matches project convention; document the choice in the script header.
3. Do **not** flag free-prose `§4` / “§4–§6” citations.
4. Add bats fixtures for: good fragment, bad fragment, good bare mention, missing bare mention, and a control that `§` prose does not fail.
5. **Current-tree clean:** run the extended checker on the main documentation surface it gates; fix broken fragments/bare mentions **or** deliberately narrow scope/allowlist with a documented reason so the default gate is green (mirror Phase 4 drift-fix). Do not close the bug with only synthetic bats while the live tree fails.
6. Wire into the same entrypoint that already runs `check-doc-links` if one exists; otherwise document the manual/CI invocation.
7. Close `0d38566` under store lock.

### Checklist

- [x] Formal `#fragment` validated against target headings
- [x] Bare `` `*.md` `` mentions validated via a **separate** code-span pass (not `strip_code` alone)
- [x] Free-prose `§` intentionally not checked (fixture proves non-fail)
- [x] Current main tree green under the extended checker (fixes or documented scope)
- [x] bats green for cases above
- [x] `0d38566` closed in git-bug
- [x] Verified by — extended `check-doc-links` bats (or sibling suite) + clean tree run
- [x] `shellcheck` + `shfmt -d -i 4 -ci` clean
- [x] `script-review` run; findings fixed
- [x] Swift phase-gate categories 1–2 N/A (no Swift in this phase)
- [x] Swift phase-gate categories 3–5 N/A (script-only; `shellcheck`/`shfmt`/`script-review` stand in)

**Phase 5 scope note:** formal links + `#fragment` always on full tree; bare path-like
mentions default **off** (`CHECK_DOC_BARE=1` enables; bats cover). Historical skill/plan/CHANGELOG
short-path prose is intentionally out of default bare scope.

---

## Phase 6 — Exports, Docs, CHANGELOG

### Goal

Record Fixed entries, update any short doc notes, and confirm no accidental public API / skill surface churn.

### Interfaces

- **Consumes:** Phases 1–5 deliverables.
- **Produces:** `CHANGELOG.md` Fixed entries; optional short notes in coding-standards hierarchy README(s) and/or source comments if new checkers are user-facing; **no** new skills. Do **not** edit `BorrowedWitnessFeatures.md` (Plan 3.6 reclassification redirect stub only — not a live feature doc).

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Audit public API — expect **no** new public symbols; confirm ops-protocol gating is documented in **source comments** (and CHANGELOG Fixed text), not in the redirect stub.
2. CHANGELOG: **Fixed** entries for `9fc4e06`, `0d38566`, plan-store hygiene, and the hierarchy-index residual (word as residual guard / process fix for `1b00d83` — not as reopening the flat 17/18 bug). No Removed. Update any overall-progress / Evolution-adjacent table in `CHANGELOG.md` only if this plan actually changes those rows (expected: Fixed section only).
3. Evolution table (`Evolution.md`): update only if this plan changes migration law (expected: **N/A — no change**).
4. `/context-review`: if CLAUDE/AGENTS (or prefer-tool maps) gained lines for new checkers, run it and resolve Must-fix; if law files are untouched, record **N/A — law files unchanged** on the checklist. Keep law files maps, not procedures.
5. Stale skill references in CLAUDE.md: scan; expect **N/A — no skill surface churn** (this plan adds scripts/bats only, no new skills).
6. Confirm `f38d50b` still open; `3c57862` status truthful; `9fc4e06` and `0d38566` closed; `1b00d83` store state matches Phase 4 reconcile.
7. Confirm no `plans/INDEX.md` in the feature-branch diff.

### Checklist

- [x] CHANGELOG Fixed entries for hygiene + `9fc4e06` + `0d38566` + hierarchy-index residual (`1b00d83`)
- [x] CHANGELOG overall-progress / Evolution-adjacent tables: updated or **N/A — Fixed-only release notes**
- [x] No spurious Removed / public API export churn
- [x] New public symbols DocC: **N/A — no new public symbols**
- [x] CLAUDE.md overview reference docs for current API: **N/A — no public API redesign**
- [x] New skills via `skill-creator` + CLAUDE.md: **N/A — scripts + bats only**
- [x] Stale skill references removed from CLAUDE.md: done or **N/A — no skill surface churn**
- [x] Evolution.md migration table: **N/A — no migration-law change** (or updated if unexpectedly needed)
- [x] `f38d50b` still open (deferred)
- [x] Closed: `9fc4e06`, `0d38566`; `1b00d83` reconciled per Phase 4
- [x] No `plans/INDEX.md` in branch diff
- [x] `/context-review` run with Must-fix resolved, **or** **N/A — law files unchanged**
- [x] `markdown-review` on changed markdown; findings fixed
- [x] `swiftformat .` run; reformatted files staged (or **N/A — no Swift touched this phase**)
- [x] `swiftlint` reports zero violations (or **N/A — no Swift touched this phase**)
- [x] `code-review` skill (low effort) on final delta; violations fixed (or **N/A — docs/CHANGELOG-only final delta**)
- [x] If Swift was touched since Phase 3 and not re-gated: BUILD CHECK — `BuildProject` reports zero errors and zero warnings

---

## Phase 7 — Commit & Tag

### Goal

Land the plan via the master-safe path; concrete version computed at land from **`patch`**.

### Interfaces

- **Consumes:** Phase 6 complete tree.
- **Produces:** merge-ready PR; after maintainer merge, bot tag with `plan: 2026-07-31-p0-p1-bug-backlog-plan-store-hygiene-borrowedwitness-ifconfig-doc-integrity-standards-index` and `> **Landed:** X.Y.Z` stamp (land workflow — bot never merges or pushes `master`).

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. `git status` — working tree clean of implementation work. DO draft may still appear (untracked or otherwise); leave out of scope and do not force-add.
2. Follow `land-branch` / plan-final land skills: push → PR → review → STOP at merge-ready.
3. Maintainer merges; bot pushes annotated tag ref only and runs index-fill correction path as today.
4. Confirm `> **Landed:** X.Y.Z` stamped on this plan file post-land.

### Checklist

- [ ] Working tree clean at land prep (except intentional out-of-scope DO draft / noise recorded in Phase 0)
- [ ] Merge-ready PR opened (implementation phase — not at create)
- [ ] Maintainer merge + bot tag ref with `plan: 2026-07-31-p0-p1-bug-backlog-plan-store-hygiene-borrowedwitness-ifconfig-doc-integrity-standards-index`
- [ ] `> **Landed:** X.Y.Z` stamped; INDEX row filled post-merge only

---

## Open Questions

None blocking implementation. Phase 0 may discover that wiki federation already has a partial land (e.g. tag without complete phase labels); Phase 1 resolves **only** by matching evidence — if ambiguous, leave plan open with accurate `not-started` / in-progress labels and record the ambiguity in the phase commit rather than inventing `Landed:`. Phase 0 may also find `1b00d83` already closed; Phase 4 residual path still ships the checker and comments the store rather than inventing a second product bug.

---

## Provenance

- Session triage (open git-bug P0/P1 list) on worktree `wt/slot2`.
- Interview Groups A–G accepted 2026-07-31 under `/plan-create`.
- Related prior lands: coding-standards-split (`0.3.14`), existential-free / Embedded peel notes for `componentKeyPaths`, `check-doc-links` from root-doc regularization (Plan 3.6).
