# SwiftLint YAML low-hanging fruit enforcement

> **Release:** patch
> **Landed:** 0.3.16
> **Design:** `docs/specs/2026-07-30-swiftlint-enforcement-of-swift-coding-standards.md` (Phase P1 only)
> **Tracks:** git-bug `kind:plan` `b22de4a` (`slug:2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement`, `type:tooling`)

---

## Overview

A substantial set of Swift coding standards under
`.claude/skills/coding-standards/references/swift/**` and hard migration constraints in
`Evolution.md` are still enforced only by review. This plan lands the design’s **P1
low-hanging fruit**: stock opt-in / threshold configuration and YAML `custom_rules` (regex)
in `.swiftlint.yml` and `Tests/.swiftlint.yml`, with path excludes for **all**
`Sources/*Examples*` / `ExampleModels` demo targets, fail-closed cleanup of remaining
production and test hits, and documentation that records what is now mechanical vs still
review-only.

This is a **tooling plan**. It does **not** change library API, macros, operators, or
`Package.swift` dependencies. It does **not** introduce a custom SwiftLint binary, native
SwiftSyntax rules, or an SPM/Xcode SwiftLint build-tool plugin (design P2–P3).

### Delivered vs. deferred

| | Before this plan | After this plan |
|---|---|---|
| Evolution residue tokens (imports, removed type names) | Review + compiler | Regex denylist (error) on non-Example Sources/Tests |
| Embedded/runtime token bans (GCD, `Mirror`, `@objc`, type-erasers, …) | Mostly review; partial existing custom rules | Expanded regex denylist (error) + existing rules retained |
| XCTest in Tests | Review | Regex ban (error) |
| Method body length | `function_body_length` **disabled** | Coarse stock rule **warning 40 / error 60** (not §2.1 executable count) |
| Test file length | Tests override 500/700 | Tighten to **warning 400 / error 500** |
| Example targets (`*Examples`, `ExampleModels`) | Lint-included | **Path-excluded** from SwiftLint (D7) |
| Native SwiftSyntax rules / plugin / analyzer | Absent | **Deferred** (design P2–P4) |
| `legacy_objc_type`, `private_swiftui_state` | Off | **Deferred** (explicit interview choices) |

### Unchanged behaviors

- All public optics APIs, macros (`@GADT`, `@Lens`, `@Prism`, `#inductive`, …), path algebra
  operators, and Evolution **semantics** (what the compiler already rejects).
- Existing useful root custom rules (`embedded_swift_no_any`, `no_combine_import`,
  `no_any_keypath_array`, `no_weak_self_closure`, `no_deinit`, Sendable warnings) — retained
  or only strengthened, not removed without replacement.
- No new `Package.swift` products, targets, or package dependencies.
- Example **sources themselves** are not required to satisfy the new production denylist;
  they remain buildable demo code under path exclude.

---

## Non-Goals

- Native SwiftSyntax / Bazel-built custom SwiftLint rules (design P2).
- SPM/Xcode `SwiftLintBuildToolPlugin` / `SwiftLintPlugins` dependency (design P3).
- Analyzer / type-aware rules (design P4).
- Enabling `legacy_objc_type` or `private_swiftui_state` (deferred until needed / UI appears).
- Claiming stock `function_body_length` implements coding-standards §2.1 (executable-line
  counting) — that remains a future F3 rule.
- Package.swift dependency or plugin changes of any kind.
- Library API, Vision, or optic behavior changes.
- Tightening macro-generated output formatting via SwiftLint (MacroTesting remains authority).
- Removing Example targets from the package or rewriting demos for Embedded purity.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Regex false positives (comments, identifiers, macro impl) | Med | `match_kinds` / `excluded_match_kinds`; path filters; split phases; disable one rule with documented reason rather than weaken the whole set |
| Body-length 40/60 forces large refactors | Med | Phase 5 only; prefer extract helpers; temporary `// swiftlint:disable:this function_body_length` with one-line reason only for pre-existing debt |
| Macro targets need constructs banned in production | Med | Path or nested-config exclude for macro **implementation** only if dry-run proves noise; never silently drop a production ban |
| Example thrash if excludes incomplete | Low | D7: exclude all known Example/ExampleModels trees in Phase 0/1 config prep; verify dry-run shows zero Example paths |

---

## Global Constraints

- Swift 6 strict concurrency — all types `Sendable` or explicitly isolated
- `-warnings-as-errors` on all targets — warnings are build failures
- No `Combine` — `async`/`await` only
- No force unwraps in production fixes unless pre-existing and out of phase scope
- No `@escaping` closures outside macro targets (see `coding-standards`)
- **No `Package.swift` dependency changes** without explicit user approval (this plan requires none)
- Zero SwiftLint violations on **included** paths at each phase gate that enables rules
- Example targets path-excluded for the duration of this plan’s ruleset (D7)
- Scripting-language policy unchanged (bash-5 / harness JS only)

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping — commit design spec | Design spec on branch |
| 1 | Dry-run baseline inventory | Recorded violation inventory; Example excludes confirmed |
| 2 | Evolution regex denylist | Evolution token rules + clean lint on included paths |
| 3 | Embedded/runtime denylist | Expanded token bans + clean lint |
| 4 | Tests: ban XCTest | Test-target XCTest bans + clean lint |
| 5 | Re-enable `function_body_length` | Coarse 40/60 body length + fixes |
| 6 | Tighten Tests `file_length` | Tests file_length 400/500 + fixes |
| 7 | Exports, Docs, CHANGELOG | Enforcement table, design status, CHANGELOG |
| 8 | Commit & Tag | Land-prep; version at land |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | YAML-only P1 (stock + regex) | Design P1 vs jumping to F3 | Full P2 native rules now; plugin first | YAML only; rigor via filters + fail-closed |
| D2 | No Package / plugin | Dependency policy | SwiftLintPlugins now | Deferred to later plan |
| D3 | Defer `legacy_objc_type` and `private_swiftui_state` | Interview | Enable both | Leave off |
| D4 | Coarse body length ≠ §2.1 | Stock line count vs executable lines | Leave disabled; F3 only | Re-enable warning 40 / error 60; document delta |
| D5 | Split phases / more commits | Reviewability | Single big lint commit | One concern per phase |
| D6 | Scoped `swiftlint:disable:this` only | Exceptions | Broad file disables | Prefer fix; one-line reason required |
| D7 | **Exclude all Example targets from SwiftLint** | Interview correction | Lint Examples and fix them; exclude only some | Path-exclude `Sources/*Examples*`, `Sources/ExampleModels`, and any nested Example trees |

### D1 — YAML-only P1

Ship the design’s low-hanging fruit without a custom SwiftLint build. Accept regex limits;
prefer `match_kinds` and path filters over false confidence. Native SwiftSyntax rules remain
the design’s P2.

### D2 — No Package / plugin

Homebrew (or CI-installed) `swiftlint` on PATH remains the runner. No `Package.swift` edit.

### D3 — Deferred stock rules

`legacy_objc_type` and `private_swiftui_state` stay disabled this plan.

### D4 — Coarse `function_body_length`

Thresholds: **warning 40 / error 60** at package root. Tests may keep a higher override if
needed after dry-run (document in Phase 5). This is **not** coding-standards §2.1
(20 executable lines excluding blanks/comments/braces). Executable-line counting remains a
future native-rule tier in the design spec; do not put that process label in source comments.

### D5 — Split phases

Order: design commit → baseline → Evolution → Embedded/runtime → XCTest → body length →
test file length → docs → land. Do not mix denylist noise with metric noise.

### D6 — Exceptions

```swift
// swiftlint:disable:this function_body_length — pre-existing debt; stock line count exceeds threshold
```

Prefer code fixes. File-level `disable` is a last resort and must name the rule and reason.

### D7 — Example path excludes

Demo/example targets are intentionally looser teaching surfaces and must not block production
lint law. Root `.swiftlint.yml` `excluded` (or equivalent path globs) **must** cover at least:

- `Sources/ExampleModels`
- `Sources/GADTExamples`
- `Sources/InductiveCasePathExamples`
- `Sources/InductiveKeyPathExamples`
- `Sources/KeyPathAlgebraExamples`

and any future `Sources/*Examples*` path discovered during baseline. Document the exclude list
in the design-spec enforcement table (Phase 7). Examples remain compiled by SwiftPM as today.

---

## Phase `0-housekeeping` — Housekeeping — commit design spec

### Goal

Get the P1 design document into version control on `wt/claude` so the plan has a committed
design anchor.

### Interfaces

- **Consumes:** untracked `docs/specs/2026-07-30-swiftlint-enforcement-of-swift-coding-standards.md`
- **Produces:** committed design spec (no Swift API)

### Prerequisites

Interview synthesis confirmed (this plan).

### Steps

1. Confirm branch via worktree preflight (`enforce-worktree-branch.sh --preflight`).
2. Stage only the design spec (and this plan file if co-committed per session practice —
   prefer design alone if the plan is registered in the same session after INDEX add).
3. Commit with message form:

   ```text
   Plan 2026-07-30-swiftlint-yaml-low-hanging-fruit-enforcement · Phase 0 — Housekeeping

   Commit the SwiftLint coding-standards enforcement design (P1 scope source).
   ```

4. Do not enable new rules yet.

### Checklist

- [x] Design spec tracked and committed
- [x] Working tree has no unintended leftovers from this phase
- [x] `swiftlint` still runs (baseline unchanged)
- [x] `code-review` / `markdown-review` as appropriate for the design commit if required by `git-commit`

---

## Phase `1-dry-run-baseline` — Dry-run baseline inventory

### Goal

Record current SwiftLint violations and confirm Example path excludes **before** enabling new
rules, so later phases have a known delta.

### Interfaces

- **Consumes:** current `.swiftlint.yml`, `Tests/.swiftlint.yml`
- **Produces:**
  - root `.swiftlint.yml` with D7 Example / ExampleModels paths under `excluded`
  - committed baseline inventory subsection appended to
    `docs/specs/2026-07-30-swiftlint-enforcement-of-swift-coding-standards.md`
    (counts by rule id + date; no separate annex file)

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Add D7 Example paths to `excluded` in root `.swiftlint.yml` (config-only; no new rules).
2. Run `swiftlint lint` (and note Tests nested config) on the repo; capture:
   - violation counts by rule id
   - files under `Sources/` (non-Example) and `Tests/`
3. Confirm no linted path is under an Example target directory.
4. Append a short **Baseline inventory** subsection to the design spec with counts by rule id
   and the capture date.
5. Commit excludes + baseline inventory in the design spec.

### Checklist

- [x] All known Example/ExampleModels trees listed under `excluded` in root `.swiftlint.yml`
- [x] Baseline inventory committed as a subsection of
      `docs/specs/2026-07-30-swiftlint-enforcement-of-swift-coding-standards.md` (counts by
      rule id; date)
- [x] Verified by — `swiftlint lint` output shows no paths under `Sources/*Examples*` /
      `ExampleModels`
- [x] No new `custom_rules` enabled yet (only excludes + inventory)
- [x] Pre-existing lint issues on included paths documented in the baseline subsection
- [x] `swiftformat .` run; reformatted files staged (N/A if no Swift — expect N/A)
- [x] `swiftlint` run completed (baseline may still list pre-existing violations)
- [x] `code-review` skill (low effort) on config/markdown changes

---

## Phase `2-evolution-denylist` — Evolution regex denylist

### Goal

Mechanically ban Evolution.md residue tokens (wrong imports, removed type names, flat GADT
constructor names, etc.) via `custom_rules` on included paths.

### Interfaces

- **Consumes:** `Evolution.md` symbol/import tables; Phase 1 baseline inventory subsection in
  the design spec; root `.swiftlint.yml` with D7 excludes
- **Produces:** new/extended Evolution `custom_rules` entries; clean Sources/Tests on those rules

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Derive a denylist from `Evolution.md` (imports and prohibited identifiers still
   greppable as text). At minimum cover known residues such as:
   - `import InductiveKeyPathMacros`
   - flat names `InductiveKeyPathLeaf` / `InductiveKeyPathBranch` /
     `InductiveCasePathLeaf` / `InductiveCasePathBranch`
   - `LensTypes`, `PrismTypes`, `OpticPathTypes`, `OpticTypes`
   - other still-textually-present residues confirmed by `rg` during implementation
2. Add regex `custom_rules` with `severity: error`, `excluded_match_kinds` for comment /
   doccomment / string where appropriate.
3. Fix any hits in included Sources/Tests (prefer real code fix over disable).
4. Run `swiftlint`; zero violations for new rules.
5. If Swift sources changed: build/test clean; format.

### Checklist

- [x] Evolution-derived rules present in `.swiftlint.yml` with clear messages citing Evolution
- [x] Verified by — `swiftlint lint` clean for new rule ids; `rg` for each denylisted token
      under included Sources returns empty (or only allowlisted disable sites)
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files (N/A if no Swift)
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings (N/A if no Swift);
      run `swift test` as well if Tests changed
- [x] `swiftformat .` run; reformatted files staged (N/A if no Swift)
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `3-embedded-runtime-denylist` — Embedded/runtime denylist

### Goal

Expand token bans for Embedded/runtime coding-standards prohibitions not already covered,
without claiming full Embedded semantic coverage.

### Interfaces

- **Consumes:** coding-standards `swift/embedded/**`, existing custom rules, Phase 2 rules
- **Produces:** additional Embedded/runtime `custom_rules`; clean lint

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Add or tighten regex rules (error unless noted), with match_kinds filters, for at least:
   - `Mirror(` / reflective `type(of:)` call shape
   - `@objc`, `NSObject` inheritance / type uses (token-level)
   - `#selector`
   - `@dynamicMemberLookup`, `@dynamicCallable`
   - `DispatchQueue`, `DispatchSemaphore`, `OperationQueue`, `NSLock`, `Thread.detach` /
     `Thread.` concurrency footguns (tune to avoid over-match)
   - `AnyHashable`, `AnySequence`, `AnyCollection`, `AnyIterator`
   - `\.tab\b` limited to macro/syntax paths via `included` path regex on the rule
2. Do **not** enable `legacy_objc_type` (D3).
3. If macro **implementation** targets light up badly, add path exclude or nested
   `.swiftlint.yml` **only for those targets**, document in phase notes — production rules
   stay strict.
4. Fix hits; full `swiftlint` clean on included paths.
5. Build/test if Swift changed.

### Checklist

- [x] New Embedded/runtime rules in config with messages pointing at `swift/embedded/` or
      quick-ref
- [x] Existing custom rules retained
- [x] Macro-target handling documented if any exclude/nested config added
- [x] Verified by — `swiftlint lint` zero violations on included paths
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files (N/A if no Swift)
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings (N/A if no Swift);
      run `swift test` as well if Tests changed
- [x] `swiftformat .` run; reformatted files staged (N/A if no Swift)
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `4-tests-ban-xctest` — Tests: ban XCTest

### Goal

Enforce Swift Testing as the only test framework on included test files.

### Interfaces

- **Consumes:** `Tests/.swiftlint.yml`, coding-standards `swift/testing/01-General.md`
- **Produces:** XCTest denylist rules (prefer Tests nested config); clean Tests lint

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. In `Tests/.swiftlint.yml` (or root rules with Tests-only `included`), add error rules for:
   - `import XCTest`
   - `XCTAssert` family identifiers
2. Optional rigor: flag `func test` XCTest-style names only if false-positive rate is
   acceptable after dry-run; otherwise defer naming rule to P2.
3. Fix any remaining XCTest usage (migrate to Swift Testing) or document an explicit bridge
   allow-list (none expected).
4. `swift test` green if sources changed.

### Checklist

- [x] XCTest import/assert bans active for Tests
- [x] Verified by — `swiftlint lint` on Tests clean; `rg 'import XCTest|XCTAssert' Tests`
      empty (except documented exceptions)
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files (N/A if no Swift)
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings (N/A if no Swift);
      run `swift test` as well if Tests changed
- [x] `swiftformat .` run; reformatted files staged (N/A if no Swift)
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `5-function-body-length` — Re-enable `function_body_length`

### Goal

Turn stock `function_body_length` back on as a coarse net (warning 40 / error 60), without
claiming §2.1 compliance.

### Interfaces

- **Consumes:** root `.swiftlint.yml` (`function_body_length` currently in `disabled_rules`);
  pre-existing `Tests/.swiftlint.yml` override (`warning: 200` / `error: 300`)
- **Produces:** root thresholds enabled; Tests override re-evaluated (removed, or kept with
  documented rationale); code splits or scoped disables

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Remove `function_body_length` from root `disabled_rules`.
2. Configure root:

   ```yaml
   function_body_length:
     warning: 40
     error: 60
   ```

3. **Re-evaluate the pre-existing Tests override** (`function_body_length` warning 200 /
   error 300 in `Tests/.swiftlint.yml`):
   - Prefer removing it so Tests inherit root 40/60, **or**
   - keep a documented higher Tests override only if dry-run shows absurd churn without it.
   - Either choice must be recorded in the design-spec enforcement table (Phase 7) and, if
     kept, as a one-line comment above the Tests override.
4. Fix violations by decomposition (coding-standards organization patterns) or D6 disable.
5. Document near the config or in the design enforcement table: “stock line count ≠ §2.1
   executable lines.”
6. Build/test if Swift changed.

### Checklist

- [x] Root `function_body_length` enabled at warning 40 / error 60
- [x] Pre-existing Tests 200/300 override removed **or** retained with documented reason
- [x] D4 delta documented in design enforcement table or config comment
- [x] Verified by — `swiftlint lint` zero violations
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files (N/A if no Swift)
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings (N/A if no Swift);
      run `swift test` as well if Tests changed
- [x] `swiftformat .` run; reformatted files staged (N/A if no Swift)
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `6-tests-file-length` — Tighten Tests `file_length`

### Goal

Align Tests file length with the testing standard’s ~400-line soft gate.

### Interfaces

- **Consumes:** `Tests/.swiftlint.yml` file_length override
- **Produces:** warning 400 / error 500; split test files if needed

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Set Tests `file_length` to warning **400** / error **500**.
2. Split oversized test files by suite/feature (coding-standards testing organization).
3. Do not change production `file_length` unless dry-run shows a related inconsistency worth
   a one-line note (out of scope to retune production unless blocking).
4. `swift test` green if Tests changed.

### Checklist

- [x] Tests `file_length` is 400/500
- [x] No test file over error threshold without split or D6 disable
- [x] Verified by — `swiftlint lint` zero violations; `swift test` green if Tests split
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files (N/A if no Swift)
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings (N/A if no Swift);
      run `swift test` as well if Tests changed
- [x] `swiftformat .` run; reformatted files staged (N/A if no Swift)
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `7-exports-docs-changelog` — Exports, Docs, CHANGELOG

### Goal

Record what P1 enforces mechanically, update the design status, and add CHANGELOG tooling
notes — no public API surface change.

### Interfaces

- **Consumes:** final `.swiftlint.yml` / `Tests/.swiftlint.yml`
- **Produces:** design-spec status + P1 enforcement table; light coding-standards pointer;
  CHANGELOG entries + Evolution series overall-progress row

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. Update design spec status to reflect **P1 landed** (YAML subset); keep P2–P4 deferred.
2. Add a **P1 enforcement table** (standard → `lint` / `review` / `compiler` / `excluded
   Examples`) covering rules added in Phases 2–6 and D7 excludes (including any Phase 5
   Tests `function_body_length` override decision).
3. Add a short pointer from `coding-standards` hub or `swift/core/01-QuickReference.md`
   that listed prohibitions may be enforced by root `.swiftlint.yml` (do not duplicate the
   full rule list).
4. CHANGELOG: tooling/meta notes per phase completed.
5. Update the **Evolution series — overall progress** table in `CHANGELOG.md` with this
   plan’s row (tooling/meta). **N/A for product Evolution migration row** — this plan adds
   no hard Swift migration construct to `Evolution.md`.
6. No new skills; no Vision/API DocC churn (no public API surface change). Confirm no stale
   skill references were introduced (none expected).
7. Run `/context-review` (or equivalent skill path); resolve all Must-fix items before
   proceeding. If the phase touches only design/CHANGELOG/coding-standards pointer markdown
   and review finds no context drift in scope, record N/A with that reason — still run the
   review.
8. Run markdown lint as required by `git-commit` non-Swift gate.

### Checklist

- [x] Design spec status + P1 enforcement table updated
- [x] coding-standards pointer added (minimal)
- [x] All new public symbols have DocC comments — **N/A** (no public API surface change)
- [x] Vision.md / CLAUDE.md overview reference docs reflect current API — **N/A** (no API
      change; no Vision churn)
- [x] New skills created (skill-creator); CLAUDE.md updated if needed — **N/A** (no new
      skills)
- [x] `/context-review` run; all Must-fix items resolved (or N/A documented with reason)
- [x] Stale skill references removed from CLAUDE.md — **N/A** if none introduced (confirm)
- [x] CHANGELOG entries added for this plan’s phases
- [x] Evolution series — overall progress table in `CHANGELOG.md` updated for this plan;
      product Evolution migration row **N/A** (tooling-only)
- [x] No `Package.swift` or public API changes
- [x] `swiftformat .` run; reformatted files staged (N/A if no Swift — expect N/A)
- [x] `swiftlint` reports zero violations
- [x] `markdown-review` or commit-gate markdown lint clean on touched docs
- [x] `code-review` skill (low effort) on doc/config diffs

---

## Phase `8-commit-and-tag` — Commit & Tag

### Goal

Finish the plan on the branch and prepare land (version tag computed at land from **patch**
release kind — do not hard-code a semver in this phase).

### Interfaces

- **Consumes:** all prior phases complete
- **Produces:** final commit(s) if any; PR/land via project land skills when requested

### Prerequisites

Phase 7 checklist all `[x]`.

### Steps

1. `git status` — working tree clean of unfinished phase work.
2. Confirm `swiftlint lint` zero violations; `BuildProject` (and tests) green if any Swift
   was touched in the plan.
3. Do **not** push to `master` or merge; use `land-branch` / maintainer merge when asked.
4. After maintainer merge, tag is assigned by the land-time tagger from release kind
   **patch** (not by this phase inventing `0.x.y`).

### Checklist

- [x] Working tree clean
- [x] All phase checklists `[x]`
- [x] `swiftlint` zero violations
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings if Swift changed
      anywhere in the plan (else N/A); tests green if Tests changed
- [x] Ready for `land-branch` / maintainer merge when asked (no premature local version tag)
- [x] No premature version tag invented on the worktree branch

---

## Open Questions

1. Exact Evolution denylist entries beyond the minimum list — finalize with `rg` against
   Sources during Phase 2 (may find zero hits if compiler already purged them; rules still
   ship as regression guards).
2. Whether Tests keep a `function_body_length` override above 40/60 after Phase 5 dry-run
   (pre-existing Tests config is 200/300 and must be re-evaluated in Phase 5).
3. Whether macro implementation targets require a nested `.swiftlint.yml` after Phase 3
   dry-run (prefer no).

---

## Implementation notes for agents

- Prefer `git-commit` skill after each phase.
- Grok/other non-Xcode harnesses: checklist names stay phase-gate verbatim
  (`BuildProject`, `XcodeRefreshCodeIssuesInFile`); at execution map them to `swift build`
  / targeted or full `swift build` and keep zero warnings.
- Do not enable rules from design P2–P4 “while you’re here.”
- Example excludes (D7) are **not** optional — do not “fix Examples instead” without a
  plan amendment.
