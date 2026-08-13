# Bash and Swift size-limit enforcement

> **Release:** patch
> **Landed:** 0.4.27
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

`coding-standards` documents hard size limits for both shell scripts and Swift code, but
neither is mechanically enforced today: bash scripts have no line/function-length gate at
all (only a qualitative "single responsibility" rule), and the Swift 20-line method rule is
explicitly "review-only until native rules land." This plan closes both gaps: a new
`check-bash-length.sh` gate (ported from a prior project's `lint-bash.sh` pattern, adapted to
this repo's single-purpose-script convention) enforces a 300-line file cap and 50-line
function cap on shell scripts, wired into `git-commit` and `script-review`. On the Swift side,
the existing coarse `function_body_length`/`file_length` SwiftLint thresholds are tightened
from their current loose values (40/60 and 500/700) to values that make them a genuine
backstop for the 20-line method rule and the 400/600-line file-split heuristic, per the
existing design doc's own recommendation (§6.1.2, graded "F3, partial F1").

### Delivered vs. deferred

| | Prior state | This plan's end state |
|---|---|---|
| Bash file/function length | No mechanical gate; qualitative "single responsibility" only | Hard gate: 300-line file cap, 50-line function cap, wired into `git-commit` + `script-review`; no grandfathering |
| Swift method/file length (coarse net) | `function_body_length` 40/60, `file_length` 500/700 — documented as a loose net, not equivalent to §2.1 | Tightened to `function_body_length` 20/25, `file_length` 400/600 — a real backstop for §2.1 and the 06-SyntaxTargetOrganization split heuristic |
| Swift method length (precise, executable-line count) | Not implemented | Still deferred — remains a future `SwiftProjectRules` F3 investment |
| §2.3/§2.4 native enforcement (no-parameter functions, top-level functions) | Review-only | Still review-only — out of scope |

### Unchanged behaviors

- `shellcheck --severity=style` and `shfmt -d -i 4 -ci` in `script-review` Step 1 — unchanged, the new length check is additive.
- All `custom_rules` in `.swiftlint.yml` (Evolution/Embedded bans, Combine/deinit/weak-self prohibitions) — unchanged.
- The public Swift API surface of `InductiveKeyPath`/`InductiveCasePath`/`InductiveTraversal` and all macros/operators — unchanged; every Swift-side fix in this plan is an internal decomposition of an existing function body, not a signature or symbol change.
- `cli-preflight.sh`'s "swiftlint reports zero violations → pass" semantics — unchanged, only the thresholds feeding that check get tighter.
- `check-scripting-language-policy.sh`'s scope and behavior — unchanged; the new script is a sibling, not a modification.

---

## Non-Goals

- The precise, executable-line-counting native AST rule for §2.1 (skipping blanks/comments/braces, matching coding-standards §2.2's definition exactly) — graded F3 in the existing design doc, explicitly deferred as a future `SwiftProjectRules` investment.
- Native enforcement of coding-standards §2.3 (no-parameter functions → computed properties) or §2.4 (top-level functions prohibited) — both remain review-only.
- Grandfathering, suppressing, or allow-listing any pre-existing bash or Swift violation — every offender either gets fixed in this plan (the 20 Swift files) or gets a tracked `git-bug` backlog entry (the bash files, 19 at drafting time).
- General bash-script quality cleanup beyond what's needed to satisfy the new length gate (no unrelated refactors).
- Any change to `Package.swift` dependencies.
- Any change to the public Swift API surface.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Refactoring the 20 Swift macro/syntax/test files shifts macro-expansion output, breaking snapshot tests or silently changing generated code shape | Med | Refactor one file at a time; run `RunAllTests` after each; for any macro whose expansion snapshot changes, manually diff the re-recorded snapshot for genuine equivalence before accepting (coding-standards swift/testing MacroTesting §10.5) — never blind-re-record. |
| The bash length checker's brace-depth counting mis-parses a function containing a heredoc with unbalanced literal `{`/`}` | Low | Phase 1 test-scans the known-offending files (19 at drafting time) for heredocs before the gate goes live in Phase 2; document the limitation in the script header and route any real false positive through the `governance/` exception process. |
| Filing near-simultaneous `git-bug` entries in Phase 4 (19 at drafting time) hits store contention (known deadlock-under-contention issue) | Low | Create bugs sequentially under the existing `with_gitbug_lock` flock discipline, not in a parallel loop. |
| Tightening `.swiftlint.yml` before all 20 Swift files are clean blocks every commit repo-wide (swiftlint lints the whole tree, not just staged files) | Med if sequenced wrong | Phase 5 explicitly refactors all 20 files first and verifies a clean `swiftlint` run _before_ committing the config change — the tightened config and the fixes land in the same phase, never separately. |

---

## Global Constraints

- Zero warnings mandatory — `Package.swift` treats warnings as errors; this is unaffected by this plan but must remain true throughout.
- Bash-5 only (`#!/opt/homebrew/bin/bash`) for the new script; no Python/Perl; JS remains harness-only.
- No `Package.swift` dependency changes.
- The bash length gate is a hard block with **no** grandfathering — it must fail on any staged `.sh` file that violates the caps, including pre-existing ones.
- The tightened `.swiftlint.yml` may only be committed once the full `Sources/`+`Tests/` tree lints clean under the new thresholds — never as a partially-blocking intermediate state.
- No public Swift API symbol is renamed, removed, or added by this plan.

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Brace-depth counting for bash function length | The ported source (`lint-bash.sh`) uses a cruder "first lone `}` on its own line ends the function" heuristic, which misfires on nested `{ }` command-grouping blocks | (a) copy the cruder heuristic verbatim; (b) brace-depth counting | (b) — more correct at equal implementation cost; documented heredoc-brace edge case as an accepted limitation |
| D2 | Land the coarse SwiftLint net now, defer the precise F3 rule | The existing design doc already grades §2.1 method length "F3 (partial F1)" and explicitly recommends re-enabling the stock rule at a low threshold as an interim step, not building the full AST rule immediately | (a) build the `SwiftProjectRules` executable-line-counting rule now; (b) tighten stock `function_body_length`/`file_length` as a coarse net, defer the precise rule | (b) — matches the pre-existing design doc's own recommendation and the user's explicit choice; avoids a large new AST-rule investment inside a patch-tooling plan |
| D3 | No grandfathering on either gate | The bash gate has 19 known offenders at drafting time, the Swift gate has 20; a suppression allow-list would let known violations persist indefinitely | (a) grandfather via allow-list/baseline snapshot; (b) fix everything before landing (Swift) / file tracked bugs for everything (bash) | (b) for both — explicit user decision; matches the ported project's own "violations addressed as encountered, not batched or deferred" policy |
| D4 | Swift config tightening and the 20-file refactor land in the same phase | `swiftlint` lints the whole `Sources/`+`Tests/` tree unconditionally on every invocation (unlike the bash gate, which is scoped to staged files by the calling skill) | (a) land the tightened config immediately and accept a repo-wide block until fixed; (b) land config and fixes together, sequenced so the repo is never in a blocking state | (b) — explicit user decision after the blast-radius difference was surfaced |

### D1 — Brace-depth counting for bash function length

The source project's `check_function_lengths()` treats any line matching `^[[:space:]]*\}$`
as the end of the current function, regardless of nesting — so a function containing an
inner `{ ... }` command-grouping block (or any block whose closing brace happens to sit alone
on a line) is truncated early, undercounting its true length. `check-bash-length.sh` instead
tracks a running brace-depth counter across the function body and only closes the function
when depth returns to zero, which correctly handles nested blocks at the cost of being
fooled only by a heredoc body containing unbalanced literal `{`/`}` — a rarer and
documented edge case.

```bash
# depth-tracking sketch (see Phase 1 for the full implementation)
n_open=$(grep -o '{' <<<"$line" | wc -l)
n_close=$(grep -o '}' <<<"$line" | wc -l)
depth=$((depth + n_open - n_close))
```

### D2 — Land the coarse SwiftLint net now, defer the precise F3 rule

`docs/specs/2026-07-30-swiftlint-enforcement-of-swift-coding-standards.md` §6.1.2 already
inventoried this exact standard and concluded: _"Stock `function_body_length` is disabled and
counts all lines, not executable-only. Re-enable with a low threshold only as a coarse net; a
custom rule that skips blanks/comments/braces matches the written standard."_ This plan
executes precisely that recommendation — tighten the existing stock thresholds — rather than
building the `SwiftProjectRules` AST rule that would count only executable lines. The spec
doc's status line is updated in Phase 6 to reflect that the coarse-net tier has now landed.

### D3 — No grandfathering on either gate

Both gates start from a nonzero baseline of known violations (19 bash files at drafting time,
20 Swift files as of plan-review). A baseline/allow-list approach would let those specific
violations persist indefinitely with no forcing function to fix them. Instead: the Swift
files are fixed inside this plan before the tightened config lands (Phase 5), and the bash
files get individually tracked `git-bug` entries (Phase 4) so a future touch of any of them
has a bug to close, not a silent gate failure with no paper trail.

### D4 — Swift config tightening and the file refactor land in the same phase

Unlike the bash gate — which `git-commit`/`script-review` invoke over the staged file set, so
only a commit that touches an offending file is blocked — `swiftlint` lints the entire
`included:` tree (`Sources/` + `Tests/`) on every invocation, with no staged-file scoping.
Committing the tightened thresholds before all 20 offending files are fixed would therefore
block every future commit in the repo, Swift or not, until someone fixes them. Phase 5 fixes
all 20 files and re-runs `swiftlint` to confirm a clean tree _before_ the `.swiftlint.yml`
edit is part of the staged commit.

---

## Architectural Notes

This plan introduces no new architectural constraints. It tightens existing numeric
thresholds and adds one new deterministic bash script following an established convention
(`check-scripting-language-policy.sh`'s args-optional pattern); it does not change how gates
are composed, how the plan/phase/git-bug tracking model works, or how the Swift package is
structured. The `SwiftProjectRules` F3 native-rule investment remains a separate future
architectural decision, not made here.

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Bash scripts have a mechanical file/function length gate | bash-length-script, bash-gate-wiring | Write `check-bash-length.sh`; wire into `git-commit` Step 7b and `script-review` Step 1 | `check-bash-length.bats` fixtures; a planted oversized file/function fails the gate |
| The 300/50 bash caps are documented as a standard, not just a script | bash-standards-doc | New §5.11 in `references/bash/01-ScriptDevelopment.md` + TOC entry | `markdown-review` / git-commit markdown gate |
| Pre-existing bash violations are tracked, not silently grandfathered | bash-backlog-bugs | One `git-bug` entry per offending file (19 at drafting time; re-audited at Phase 4 Step 1) | `plan-bug-enumerate.sh --kind bug` shows one new entry per re-audited offender, each with `Owner:`/`Resolution:`/`horizon:` |
| Swift's 20-line method rule and file-split heuristic have a native backstop | swift-refactor-and-thresholds | Refactor 20 files; tighten `.swiftlint.yml`/inherit in `Tests/.swiftlint.yml` | `swiftlint` reports zero violations repo-wide; `RunAllTests` green |
| Coding-standards docs reflect the new enforcement tier accurately | swift-standards-doc | Update `coding-standards` SKILL.md caveat, `02-CodeOrganization.md`, spec doc status line | `markdown-review`; manual read-through |

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-0 | [x] complete |
| phase-1 | [x] complete |
| phase-2 | [x] complete |
| phase-3 | [x] complete |
| phase-4 | [x] complete |
| phase-5 | [x] complete |
| phase-6 | [x] complete |
| phase-7 | [x] complete |
| phase-8 | [x] complete |

---

## Phase `phase-0` — [x]

> **Depends on:** _none (root)_

### Goal

Confirm a clean working tree before Phase 1 (no leftover work from the prior plan was found).

### Prerequisites

Prior plan (`2026-08-11-inductive-macro-dependent-hop-rewrite`, landed 0.4.22) fully complete.

> Judge: exempt — housekeeping phase has no testable unit.

### Steps

1. Run `git status` — confirm no modified/untracked files predate this plan.
2. If any are found, stage and commit them with a phase-0 message naming this plan's label.
3. Confirm the working tree is clean.

### Checklist

- [x] Working tree clean after this phase
- [x] No annotated release tag created in this phase

---

## Phase `phase-1` — [x]

> **Depends on:** phase-0

### Goal

Add `.claude/scripts/check-bash-length.sh`, enforcing a 300-line file cap and a 50-line
function cap on shell scripts, with a bats suite.

### Interfaces

- **Consumes:** the header/args-optional convention established by
  `.claude/scripts/check-scripting-language-policy.sh` (explicit file-list args for the
  gate/tests; no-args gates the tracked repo `.sh` set for ad hoc audits).
- **Produces:** `.claude/scripts/check-bash-length.sh`, `.claude/scripts/tests/check-bash-length.bats`.

### Prerequisites

Phase 0 checklist all `[x]`.

### Judge

- `check-bash-length.bats`: "a file over 300 lines fails" — plant a 301-line fixture with no
  functions, assert exit 1 and a `File Length Violation`-style message.
- `check-bash-length.bats`: "a function over 50 lines fails" — plant a fixture whose single
  function body is 51 lines, assert exit 1 naming the function.
- `check-bash-length.bats`: "a clean small real script passes" — run against
  `check-scripting-language-policy.sh` itself (a real, already-compliant file), assert exit 0.
- `check-bash-length.bats`: "a function containing a nested `{ }` command-grouping block is
  not truncated early" — regression test for the D1 brace-depth-counting choice.

> These must fail (RED) before the implementation steps begin and pass (GREEN) after.

### Steps

1. Write the header block (`# when:` / `# usage:` / `# approved: yes`) per
   `.claude/scripts/lib/executable-header.md`, mirroring
   `check-scripting-language-policy.sh`'s docstring shape.
2. Implement file-length checking: `wc -l` per file against `MAX_FILE_LINES` (default `300`,
   overridable via env var).
3. Implement function-length checking via brace-depth counting (see D1): scan for
   `name() {` / `function name {` starts, track brace depth line-by-line, close the function
   when depth returns to zero, compare the line span against `MAX_FUNC_LINES` (default `50`,
   overridable via env var).
4. Resolve the file set: explicit args when given (the gate/tests' contract); otherwise
   `git ls-files '*.sh'` for ad hoc full-repo audits — mirroring
   `check-scripting-language-policy.sh`'s resolution order exactly.
5. Accumulate failures with a `fail()` helper (consistent stderr message format,
   non-zero `rc`), matching the sibling script's pattern; exit non-zero if any violation was
   recorded.
6. Test-scan the known-offending files (19 at plan-drafting time; `session-context-growth.sh`
   et al.) for heredocs containing literal `{`/`}` to sanity-check the brace-depth heuristic
   against real content before Phase 2 wires the gate live; note any found false positive in
   the phase's steps and resolve it (narrower heuristic, or an inline skip comment) before
   proceeding.
7. Write the bats suite per the Judge section above.

### Checklist

- [x] `check-bash-length.sh` exists with a compliant header block
- [x] `check-bash-length.bats` — all four Judge cases pass
- [x] Heredoc sanity-scan against the known offending files complete; no unresolved false positive
- [x] Verified by — `.claude/scripts/tests/check-bash-length.bats`
- [x] `shellcheck --severity=style` clean on the new script
- [x] `shfmt -d -i 4 -ci` clean on the new script
- [x] `/script-review` run on the new script; violations fixed

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

### Goal

Make the new length check an always-on part of the commit gate and the ad hoc review skill.

### Interfaces

- **Consumes:** `check-bash-length.sh` (Phase 1).
- **Produces:** an updated `git-commit` Step (new, alongside the existing scripting-language
  policy step) and an updated `script-review` Step 1.

### Prerequisites

Phase 1 checklist all `[x]`.

> Judge: exempt — predicates are tested by Phase 1's `check-bash-length.bats`; this phase only
> wires an already-tested script into two skill documents.

### Steps

1. In `.claude/skills/git-commit/SKILL.md`, add a new always-on step (immediately alongside
   the existing "Scripting-language policy gate") that runs:

   ```bash
   mapfile -t staged_sh < <(git diff --cached --name-only --diff-filter=ACM | grep '\.sh$' || true)
   if [ "${#staged_sh[@]}" -gt 0 ]; then
     bash "$(git rev-parse --show-toplevel)/.claude/scripts/check-bash-length.sh" "${staged_sh[@]}"
   fi
   ```

   Filtering to the staged `.sh` subset first and skipping the invocation when that subset is
   empty is required: `check-bash-length.sh` (Phase 1 Step 4) falls back to a full-repo audit
   when called with no args, which would fail against the still-open bash backlog (Phase 4) on
   every commit that touches zero `.sh` files — contradicting the Global Constraint that scopes
   this gate to staged `.sh` files only. A non-zero exit aborts the commit — no grandfathering
   (Global Constraints, D3).
2. In `.claude/skills/script-review/SKILL.md` Step 1, add `check-bash-length.sh <file>` as a
   Must-fix check alongside the existing inline `shellcheck`/`shfmt` invocations.
3. Regenerate `.claude/scripts/INDEX.md`:

   ```bash
   bash "$(git rev-parse --show-toplevel)/.claude/scripts/build-executable-index.sh"
   ```

### Checklist

- [x] `git-commit` SKILL.md has the new always-on bash-length step
- [x] `script-review` SKILL.md Step 1 includes `check-bash-length.sh`
- [x] `.claude/scripts/INDEX.md` regenerated and includes the new script
- [x] `/markdown-review` run on the two edited SKILL.md files (doc-only change; `/script-review`
      is scoped to `.sh` files, not markdown prose); violations fixed

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

### Goal

Document the 300/50 caps as a numbered standard, not just implicit script behavior.

### Interfaces

- **Consumes:** `check-bash-length.sh` and its git-commit/script-review wiring (Phases 1–2).
- **Produces:** a new §5.11 in `.claude/skills/coding-standards/references/bash/01-ScriptDevelopment.md`.

### Prerequisites

Phase 2 checklist all `[x]`.

> Judge: exempt — documentation-only phase; the standard it documents is already mechanically
> enforced and tested by Phase 1's bats suite.

### Steps

1. Append a new `## 5.11. Script and Function Length Limits` section after the existing
   (currently untracked-in-TOC) §5.10, stating the 300-line file cap and 50-line function
   cap, the override env vars (`MAX_FILE_LINES`, `MAX_FUNC_LINES`), the no-grandfathering
   policy, and a pointer to `check-bash-length.sh` and its git-commit/script-review wiring.
2. Add a `5.11` row to the file's Table of Contents.

### Checklist

- [x] §5.11 added with TOC entry
- [x] `markdown-review` (or the git-commit markdown gate) run; violations fixed

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

### Goal

Track all pre-existing oversized bash files as individual `git-bug` entries so the new gate
has a paper trail instead of a silent block the first time each file is touched. (19 files were
over 300 lines at plan-drafting time; Step 1 re-audits for the authoritative current count.)

### Interfaces

- **Consumes:** the audit already performed (19 files over 300 lines at plan-drafting time;
  `session-context-growth.sh` at 1366 lines and `_subagent_summary()` at 216 lines are the worst
  offenders); Step 1's re-audit supersedes this count if the repo has drifted.
- **Produces:** one new `kind:bug` git-bug entry per file in the re-audited offender list.

### Prerequisites

Phase 3 checklist all `[x]`.

### Judge

- `plan-bug-enumerate.sh --kind bug` count increases by exactly the re-audited offender count
  from Step 1 (RED: none of the offending-file bugs exist beforehand; GREEN: all exist
  afterward).
- Each new bug's body contains an `Owner:` line, a `Resolution:` line, and a `horizon:` label
  (actionability compliance, per `issue-triage`/`issue-compliance-check`).

### Steps

1. Re-run the file-length audit (`check-bash-length.sh` in no-args mode, or the equivalent
   `wc -l` sweep) to get the authoritative current list — file sizes may have drifted since
   this plan was drafted.
2. For each offending file, file one `kind:bug` entry sequentially under
   `with_gitbug_lock` (never in a parallel loop — D-risk mitigation), citing: the file path,
   current line count (and/or offending function name(s) and their line counts), the new
   300/50 caps, and a `Resolution:` describing the expected fix (split into a driver +
   `lib/` helpers, or decompose the oversized function).
3. Label each with a `horizon:` value selected per the severity criteria in the `issue-triage` skill.

### Checklist

- [x] One new `kind:bug` entry filed per offending file in the re-audited list (Step 1)
- [x] Each entry has `Owner:`, `Resolution:`, and a `horizon:` label
- [x] Verified by — `plan-bug-enumerate.sh --kind bug`

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

### Goal

Bring all 20 currently-offending Swift files under the new `function_body_length`
(20/25)/`file_length` (400/600) thresholds, then land the tightened `.swiftlint.yml` in the
same commit so the repo is never in a blocking state.

### Interfaces

- **Consumes:** the existing macro/syntax implementations in `Sources/OpticsMacros/`,
  `Sources/InductiveCasePathSyntax/`, `Sources/GADTMacroPasses/`,
  `Sources/InductiveKeyPathSyntax/ExprSyntax+InductiveKeyPath.swift`,
  `Tests/KeyPathAlgebraTests/RuntimeTests.swift`, `Tests/InductiveKeyPathTests/KeyPathTests.swift`,
  and `Tests/InductiveMacroTests/MacroExpansionTests.swift`.
- **Produces:** no new public symbols — internal decomposition only (private helper
  functions/initializers per coding-standards §2.1/§2.4's init/computed-var pattern); an
  updated `.swiftlint.yml` (`function_body_length: 20/25`, `file_length: 400/600`).

### Prerequisites

Phase 4 checklist all `[x]`.

### Judge

- `swiftlint` reports zero violations against the _tightened_ thresholds, repo-wide (RED:
  26 errors / 14 warnings across 20 files under the tightened config today; GREEN: zero after
  this phase).
- `RunAllTests` reports zero failures after every file's refactor.
- Every macro whose expansion snapshot changes has its snapshot manually diffed for
  genuine equivalence, not blind-re-recorded (MacroTesting §10.5).

> These must fail (RED) before the implementation steps begin and pass (GREEN) after.

### Steps

1. Temporarily apply the tightened thresholds locally (not yet committed) to get the
   authoritative current violation list; confirm it still matches the 20 files identified
   during plan-review (26 errors / 14 warnings — re-run: files may have drifted further).
2. For each of the 20 files (including `Tests/InductiveKeyPathTests/KeyPathTests.swift` and
   `Tests/InductiveMacroTests/MacroExpansionTests.swift`), decompose the offending function(s)
   using the init/computed-var equivalence pattern (coding-standards §2.1/§2.4) — extract
   cohesive sub-steps into private helper functions or initializers on the type being built,
   keeping any protocol-required entry point's signature (e.g. `expansion(of:in:context:)`)
   unchanged.
3. After each file's refactor, run `RunAllTests`; for macro-implementation files, re-record
   and manually diff any changed snapshot before accepting.
4. Once all 20 files are clean, edit `.swiftlint.yml`:
   - `function_body_length: warning 20 / error 25` (was 40/60), with a comment noting
     SwiftLint counts total body lines, not coding-standards §2.2's executable-line count,
     hence the small buffer above 20.
   - `file_length: warning 400 / error 600` (was 500/700), with a comment citing
     `06-SyntaxTargetOrganization.md` §13.2.1's existing soft heuristic.
5. Confirm `Tests/.swiftlint.yml`'s inherited `function_body_length` (no override — inherits
   root) picks up the new 20/25 automatically; its existing `file_length: 400/500` override
   is already tighter than the new root default and needs no change.
6. Run `swiftlint` once more, repo-wide, to confirm zero violations before staging.

### Checklist

- [x] All 20 files refactored; no protocol-required signature changed
- [x] `.swiftlint.yml` thresholds tightened (`function_body_length` 20/25, `file_length` 400/600)
- [x] `Tests/.swiftlint.yml` inheritance confirmed correct (no redundant override added)
- [x] Verified by — `swiftlint` (repo-wide, zero violations) and `RunAllTests`
- [x] `XcodeRefreshCodeIssuesInFile` clean on all changed files
- [x] BUILD CHECK — `BuildProject` reports zero errors and zero warnings
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

### Goal

Update the coding-standards documents that currently describe §2.1 method length and the
file-split heuristic as review-only, now that a native backstop exists.

### Interfaces

- **Consumes:** the landed thresholds from Phase 5.
- **Produces:** updated prose in `coding-standards` SKILL.md, `02-CodeOrganization.md`, and the
  spec doc's status line.

### Prerequisites

Phase 5 checklist all `[x]`.

> Judge: exempt — documentation-only phase; the enforcement it describes is already
> mechanically verified by Phase 5's `swiftlint` check.

### Steps

1. In `.claude/skills/coding-standards/SKILL.md`, soften the caveat "structural standards
   remain review-only until native rules (design P2) land" to state that §2.1 method length
   and the file-split heuristic now have a native coarse-net backstop
   (`function_body_length`/`file_length`), while the precise executable-line count (§2.2) and
   §2.3/§2.4 remain review-only.
2. In `.claude/skills/coding-standards/references/swift/core/02-CodeOrganization.md` §2.1, add
   a sentence stating that a native SwiftLint backstop now exists at 20/25 lines (coarser than
   the 20-executable-line definition, but catching the same class of violation in practice).
3. In `docs/specs/2026-07-30-swiftlint-enforcement-of-swift-coding-standards.md`, update the
   §2.1 row's status from "disabled ... coarse net only" to note the coarse net landed via
   this plan's label, with the precise F3 rule still listed as future work.

### Checklist

- [x] `coding-standards` SKILL.md caveat updated
- [x] `02-CodeOrganization.md` §2.1 updated
- [x] Spec doc status line updated
- [x] `markdown-review` (or the git-commit markdown gate) run; violations fixed

---

## Phase `phase-7` — [x]

> **Depends on:** phase-6

### Goal

Finalize documentation and record the CHANGELOG entry; there is no public API surface to audit
for `public` visibility since this plan adds none.

### Prerequisites

Phase 6 checklist all `[x]`.

> Judge: exempt — documentation and export phase.

### Steps

1. Confirm no `Sources/` symbol needs a visibility change (this plan adds none).
2. Confirm `Vision.md` needs no update (no API-facing change).
3. No new skills are introduced by this plan (Phases 1–6 only extend `check-bash-length.sh`
   into two existing skills' documents) — skip skill-creator invocation.
4. Confirm CLAUDE.md needs no update: this plan edits existing `git-commit`/`script-review`
   SKILL.md content and adds no new skill, so no stale skill reference is introduced or removed.
5. Run `/context-review`; resolve all Must-fix items before proceeding.
6. Verify a CHANGELOG entry exists for every prior phase (0–6), backfilling any missing entry;
   then add or update the plan-level summary entry covering: the bash length gate (script +
   wiring + doc), the filed backlog bugs, and the Swift threshold tightening + file refactor.
7. Update the CHANGELOG.md "Evolution series — overall progress" table for this plan's version.

### Checklist

- [x] Confirmed no public symbol visibility changes needed
- [x] Confirmed no Vision.md update needed
- [x] Confirmed no new skills introduced; CLAUDE.md needs no skill-creator update
- [x] Confirmed no stale skill references to remove from CLAUDE.md
- [x] `/context-review` run; all Must-fix items resolved
- [x] CHANGELOG entries verified for all prior phases; any missing entry backfilled
- [x] CHANGELOG "Evolution series — overall progress" table updated for this plan's version
- [x] `swiftformat .` run; reformatted files staged
- [x] `swiftlint` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase `phase-8` — [x]

> **Depends on:** phase-7

### Goal

Create the plan-final commit on the feature branch. The annotated release tag is not created
here — it is computed at land from the header `Release:` kind and origin's max tag.

### Prerequisites

Phase 7 checklist all `[x]`.

> Judge: exempt — commit-and-tag phase has no testable unit.

### Steps

1. `git status` — confirm working tree is clean or only intentional final files remain.
2. Stage any remaining files.
3. Commit with message naming the plan label:

   ```text
   Plan 2026-08-12-bash-and-swift-size-limit-enforcement · Phase 8 — Commit & Tag

   Ports a bash file/function length gate (300/50 lines) into git-commit and script-review,
   files tracked backlog bugs for pre-existing offenders, and tightens native SwiftLint
   function_body_length/file_length thresholds to a real backstop for coding-standards §2.1,
   refactoring the 20 Swift files needed to land clean.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do not run `git tag -a` on the feature branch.

### Checklist

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---

## Open Questions

None outstanding — all Group A–G interview items were resolved during plan-create (see the
synthesis confirmed by the user before
`plans/2026-08-12-bash-and-swift-size-limit-enforcement.md` was written).
