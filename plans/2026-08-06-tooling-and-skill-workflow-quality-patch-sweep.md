# Tooling and Skill/Workflow Quality Patch Sweep

> **Release:** patch
> **Landed:** 0.3.50
> **Spec:** docs/specs/2026-08-04-tooling-patch-sweep-design.md · docs/specs/2026-08-03-group-e-skill-workflow-quality-design.md
> **Depends on:** _none_

---

## Overview

Clears nine `.claude/`-only bugs from two triage sessions (2026-08-03 and 2026-08-04) in a
single ten-phase plan. The two groups have zero file overlap: the tooling-patch-sweep group
(Phases 1–5) fixes `check-plan-file.sh`, `plan-import.sh`, `post-merge-sync.sh`,
`plan-tag-on-merge.sh`, and `check-post-tag-leftovers.sh`; the skill/workflow-quality group
(Phases 6–8) adds `AGENT_DETERMINISM_HINTS` tests to `skill-signals.bats`, adds a
`PROSE_BRANCH_COUNT ≥ 8` routing-table rule to `rules/complexity.md`, and
promotes `detect-deterministic-llm.sh` from a skill-local script to the shared
`.claude/scripts/` surface. Phase 1 is commit-and-push-immediately so the stopped
`skill-review-criteria-split` plan (blocked on `af7d8bc`) can resume.

> **Note:** Phases 0, 6, 7, and 8 are pre-completed: all referenced bugs were closed and
> the implementation work was done in ancestor commits before this plan file was committed
> (commit 8789e338). Their checklists are pre-marked `[x]`. Phases 1–5 and Phase 9
> (Exports, Docs, CHANGELOG) remain to be implemented.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| `check-plan-file.sh` plan resolution | Hardcoded `Plan${PLAN}.md` (Dewey-only, broken for date-slug plans) | Uses `plan-resolve.sh` (dual-form) |
| `plan-import.sh` `Spec:` field | Silently ignored, undocumented | Explicit comment: intentionally not imported; documented in `plan-template.md` |
| `post-merge-sync.sh` SHA lengths | PR_HEAD=12 chars, NEW_HEAD=7 chars (inconsistent) | Both normalized to 7 chars |
| `plan-tag-on-merge.sh` planless tagging | Requires `--plan <label>` (no ad-hoc mode) | `--no-plan` flag for planless tags with `--release <kind>` |
| `check-post-tag-leftovers.sh` squash-merge | False positive: un-squashed PR commits reported as leftovers | `git cherry` patch-equivalence filter eliminates false positives |
| `AGENT_DETERMINISM_HINTS` test coverage | Signal code present; no bats test | Two tests added to `skill-signals.bats` _(pre-done)_ |
| `PROSE_BRANCH_COUNT` threshold rule | No threshold; no script-extract link | `≥ 8` gate with conditional-vs-contextual distinction in `rules/complexity.md` _(pre-done)_ |
| `detect-deterministic-llm.sh` location | Skill-local in `session-audit/scripts/`; not in `INDEX.md` | Promoted to `.claude/scripts/`; `INDEX.md` regenerated _(pre-done)_ |
| 31d15d4 / c0488ae git-bug perf bugs | Open (fixed by 0.3.36) | Closed as resolved _(pre-done)_ |
| 9fdcf81 / 61c3e59 Group D/creator bugs | Open (content verified present) | Closed as verified _(pre-done)_ |

### Unchanged behaviors

- All existing `plan-import.sh` import semantics for `Release:`, `Landed:`, `title`, and `slug` fields
- `plan-tag-on-merge.sh --plan <label>` behavior (no change to existing code path)
- `session-audit` bats tests (path update only; behavior unchanged)
- `skill-signals.sh` signal logic (tests added, no script changes)
- All Swift source, `Package.swift`, and public InductiveKeyPath API

---

## Non-Goals

- wiki-ingest forest write roots (df8e73a) — separate wiki plan
- skill-review-criteria-split phase ordering (0b2cd8c) — Phase 0 of that plan (unblocked by Phase 1 here)
- Rigorous workflow testing (f38d50b) — future plan
- Any Swift source or Package.swift changes
- Upgrading git-bug or changing the lock contract
- Auto-pruning draft plan-bug pollution (251d036 — accepted residual)

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `plan-resolve.sh` exits non-zero on a valid plan label in edge cases | Low | `check-plan-file.sh` propagates stderr; Phase 1 smoke-tests against the stopped plan's label |
| `git cherry` reports `+` for a squash-merged commit (false positive) | Very low | `git cherry` compares patch diff, not ancestry; squash-incorporated patches are marked `-` |
| `--no-plan` mode used accidentally when a plan exists (skips plan-bug close) | Low | Mutually exclusive with `--plan`; `usage()` documents it |
| `Spec:` bats fixture doesn't exist in `plan-import.bats` | Medium | Fallback: inline comment in script + manual verification note in Phase 2 checklist |

---

## Global Constraints

- No Swift source changes; no `Package.swift` changes
- All shell scripts must use `#!/opt/homebrew/bin/bash` shebang (bash-5)
- No Python/Perl; no non-harness JS
- Zero markdownlint violations on changed `.md` files
- Zero `vale` error-level findings on changed `.md` files
- Never push to `master`; never merge

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Close already-fixed bugs 31d15d4, c0488ae, 9fdcf81, 61c3e59 _(pre-done)_ |
| 1 | `check-plan-file.sh` Routing Fix | Use `plan-resolve.sh`; **commit+push immediately** (af7d8bc) |
| 2 | `plan-import.sh` `Spec:` Guard | Comment + `plan-template.md` update (3591127) |
| 3 | `post-merge-sync.sh` Fixes | SHA normalization + cd comment (0941778, 2b8176c) |
| 4 | `plan-tag-on-merge.sh` `--no-plan` Mode | Ad-hoc planless tagging (593ddcd) |
| 5 | `check-post-tag-leftovers.sh` Squash Fix | `git cherry` filter + header order (600e6d2, 99a8e8b) |
| 6 | `AGENT_DETERMINISM_HINTS` Tests | Two bats tests in `skill-signals.bats` (aef966f) _(pre-done)_ |
| 7 | `PROSE_BRANCH_COUNT` Rule | Threshold rule in `rules/complexity.md` (817dce7) _(pre-done)_ |
| 8 | `detect-deterministic-llm.sh` Promotion | Move to `.claude/scripts/`; update dependents; regen INDEX (a24bc1c) _(pre-done)_ |
| 9 | Exports, Docs, CHANGELOG | CHANGELOG entries; context-review; markdown gate; lint/code-review |
| 10 | Commit & Tag | Plan commit; release kind recorded; version tag at land |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Combine two triage specs into one plan | Zero file overlap; separate plans add PR overhead | One plan each vs. combined | Combined into one patch |
| D2 | Phase 1 commit+push immediately | `skill-review-criteria-split` plan is stopped on af7d8bc; fix must be live before rest of plan | Wait for full PR vs. push Phase 1 standalone | Push Phase 1 immediately |
| D3 | YAGNI on `Spec:` parser (no code change) | `Spec:` is navigational only; no git-bug field needed | Add parser support vs. document as intentionally ignored | Document as intentionally ignored |
| D4 | `git cherry` for squash-merge detection | Ancestry-range check gives false positives on squash-merged branches | `--not origin/master` (insufficient) vs. `git cherry` (patch-equivalence) | `git cherry` 3-argument form: `git cherry origin/master "$sha" "${sha}^"` |
| D5 | `PROSE_BRANCH_COUNT ≥ 8` threshold | `git-commit/SKILL.md` at 14 fired no recommendation; need a threshold | 5 / 8 / 10 | 8 (half of the prototype false-negative; catches clear cases) |

### D1 — Combine two triage specs into one plan

Both triage sessions (2026-08-03 Group E and 2026-08-04 tooling-patch-sweep) are
`.claude/`-only with zero file overlap. Running them as separate plans would produce two
consecutive PRs that differ only in bookkeeping overhead. A single combined plan is one PR,
one tag, one INDEX row.

### D2 — Phase 1 commit+push immediately

`check-plan-file.sh` hardcodes `Plan${PLAN}.md` (the Dewey form). All plan files are now
date-slug. The `skill-review-criteria-split` plan is currently stopped because
`plan-implement` runs `check-plan-file.sh` at the start of every phase — it cannot find the
plan file and halts. Phase 1's single-line fix must be pushed so that stopped plan can resume
without waiting for this plan's full PR.

### D3 — YAGNI on `Spec:` parser

`Spec:` is a human-readable navigational pointer to a design document. It has no meaning in
the git-bug store. The risk is that a future change to `plan-import.sh` accidentally picks it
up; the mitigation is an explicit comment, not a parser feature. Adding a parser would invite
questions about what to do with the value once imported.

### D4 — `git cherry` for squash-merge detection

After a GitHub squash-merge, the PR branch carries the original un-squashed commits. A
range check (`TAG..BRANCH`) reports them as leftovers because the squash commit is a new
SHA — the originals are not ancestors of it. `git cherry origin/master <sha>` emits
`- <sha>` when the patch is already applied to `origin/master` regardless of ancestry, which
is exactly what is needed. The correct invocation is `git cherry origin/master "$sha" "${sha}^"`
(3-argument: upstream, head, limit) so only the single commit is evaluated rather than the
full `origin/master..$sha` range; without the limit argument, `head -1` reads the oldest
ancestor's marker rather than `$sha`'s, potentially masking genuine leftovers.

### D5 — `PROSE_BRANCH_COUNT ≥ 8` threshold

The prototype false-negative is `git-commit/SKILL.md` at `PROSE_BRANCH_COUNT=14`. A
threshold of 8 is half that value, catching clear routing-table skills without firing on
skills that have 4–6 well-reasoned conditional clauses. The rule distinguishes
_conditional gate-selection_ (extractable, "Should fix") from _contextual reasoning_
(judgment, informational) to avoid over-triggering on legitimately complex skills.

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Fix plan-implement STOP on date-slug plans | 1 | Update `check-plan-file.sh` | Smoke: `check-plan-file.sh <stopped-plan-label>` exits 0 |
| Document `Spec:` as non-imported navigational field | 2 | Comment in `plan-import.sh`; update `plan-template.md` | Manual: `plan-import.sh` on a plan with `Spec:` produces correct fields |
| Normalize SHA lengths in verdict block | 3 | `post-merge-sync.sh` SHA slice | Manual inspection of verdict output |
| Enable planless ad-hoc tagging | 4 | `plan-tag-on-merge.sh --no-plan` | `plan-tag-on-merge.sh --no-plan --prospective 0.0.0 --release patch` dry-run |
| Eliminate squash-merge false positives | 5 | `git cherry` 3-argument filter | Manual: run against a branch with squashed commits |
| Test `AGENT_DETERMINISM_HINTS` signal | 6 | Two bats tests _(pre-done)_ | `skill-signals.bats` passes |
| Gate `PROSE_BRANCH_COUNT` routing tables | 7 | Rule in `rules/complexity.md` _(pre-done)_ | `skill-review` on `git-commit/SKILL.md` produces Should-fix |
| Promote `detect-deterministic-llm.sh` | 8 | Move + update dependents + regen INDEX _(pre-done)_ | `detect-deterministic-llm.bats` passes; `INDEX.md --check` exits 0 |

---

## Architectural Notes

The Decision Log serves as the architectural notes for this plan. Key design decisions are
captured in D1–D5 above. No additional architectural context is required: this is a
`.claude/`-only tooling patch plan with no public API changes, no Swift source changes, and
no new abstractions.

---

## Phase 0 — Housekeeping

> **Status: Pre-completed.** All four bugs were closed in ancestor commits before this plan
> file was committed. Checklist items are pre-marked `[x]` for traceability.

### Goal

Close four bugs that are already resolved (two fixed by 0.3.36, two verified present in prior
commits) and leave a clean tree before Phase 1.

### Prerequisites

None — this is the first phase.

### Steps

1. Run `issue-review` on bugs 31d15d4 and c0488ae; close both as resolved by 0.3.36
   (`2026-08-03-git-bug-import-batching-and-issue-skill-foundation`).
2. Verify bug 9fdcf81 (Group D brief agent-task determinism sub-check): read
   `.claude/skills/skill-review/references/rules/graphy-ness.md` and confirm the
   AGENT_DETERMINISM section is present. Close as verified.
3. Verify bug 61c3e59 (skill-creator judgment-audit step): read
   `.claude/skills/skill-creator/SKILL.md` and confirm the judgment-audit step is present.
   Close as verified.
4. Confirm working tree is clean.

### Checklist

- [x] 31d15d4 closed (resolved by 0.3.36)
- [x] c0488ae closed (resolved by 0.3.36)
- [x] 9fdcf81 verified and closed
- [x] 61c3e59 verified and closed
- [x] Working tree clean

---

## Phase 1 — `check-plan-file.sh` Routing Fix

### Goal

Replace the Dewey-hardcoded plan path lookup with a call to `plan-resolve.sh` so
`check-plan-file.sh` works with date-slug plan labels. **Commit and push immediately after
this phase** so the stopped `skill-review-criteria-split` plan can resume.

### Interfaces

- **Consumes:** `.claude/scripts/plan-resolve.sh` (existing dual-form resolver)
- **Produces:** updated `.claude/skills/phase-implement/scripts/check-plan-file.sh`

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Read `.claude/skills/phase-implement/scripts/check-plan-file.sh`. The current file uses a
   dual-form Dewey + slug lookup with `-f` guards; replace the entire plan-file resolution
   block with a `plan-resolve.sh`-based lookup. Run only under `/opt/homebrew/bin/bash`
   (bash-5 — the here-string `<<<` is bash-5 syntax, not valid in zsh or stock bash 3.2):

   ```bash
   resolve="$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-resolve.sh" "$PLAN" 2>&1)" || {
       echo "MISSING: could not resolve plan '$PLAN' — wrong branch or plan not yet created" >&2
       exit 1
   }
   PLAN_FILE="$REPO/plans/$(sed -n 's/^PLAN_FILE=//p' <<< "$resolve")"
   [[ -f "$PLAN_FILE" ]] || {
       echo "MISSING: plan file not found at '$PLAN_FILE'" >&2
       exit 1
   }
   echo "$PLAN_FILE"
   ```

2. Smoke-test: run `check-plan-file.sh <label-of-stopped-skill-review-criteria-split-plan>`
   and confirm it exits 0 and prints the correct path.
3. Run `/script-review` on the changed file; fix any Must-fix findings.
4. Stage `check-plan-file.sh`, commit, and **push immediately** to `wt/slot3`.

### Checklist

- [x] `check-plan-file.sh` uses `plan-resolve.sh`; Dewey hardcode removed
- [x] File-existence guard present after `plan-resolve.sh` call
- [x] Smoke test passes for the stopped plan's label
- [x] `/script-review` run; zero Must-fix findings
- [x] `check-scripting-language-policy.sh` passes
- [x] Committed and **pushed to `wt/slot3`** — af7d8bc closed
- [x] `code-review` skill (low effort) run; violations fixed
- [x] N/A — XcodeRefreshCodeIssuesInFile / BuildProject / swiftformat / swiftlint: no Swift source changes in this plan

---

## Phase 2 — `plan-import.sh` `Spec:` Guard

### Goal

Document `Spec:` as a recognized navigational field that is intentionally not imported into
the git-bug store, and add `> **Spec:**` to `plan-template.md`.

### Interfaces

- **Consumes:** `.claude/scripts/plan-import.sh`, `.claude/skills/plan-create/references/plan-template.md`
- **Produces:** updated `plan-import.sh` and `plan-template.md`

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. In `.claude/scripts/plan-import.sh`, locate the header-parsing block (near `Release:` and
   `Landed:` sed patterns) and add the comment:

   ```bash
   # Spec: is a recognized navigational field (pointer to design doc);
   # intentionally not imported into the git-bug store.
   ```

2. In `.claude/skills/plan-create/references/plan-template.md`, add
   `> **Spec:** <!-- optional: path to design doc -->` to the header block (after
   `> **Landed:**`) with a note that it is optional and git-bug-store-invisible.
3. If `.claude/scripts/plan-import.bats` exists, add a fixture: a plan file containing a
   `Spec:` header must still produce correct `release`, `title`, and `slug` extraction.
   If the bats file does not exist, add a verification comment to `plan-import.sh` instead.
4. Run `/script-review` on all changed `.sh` files.
5. Run `markdown-gate.sh` on changed `.md` files.

### Checklist

- [x] `plan-import.sh` has explicit `Spec:` comment near header-parsing block
- [x] `plan-template.md` has `> **Spec:** <optional>` in header
- [x] Bats fixture added (or inline comment if bats file absent); 3591127 closed
- [x] `/script-review` run on changed `.sh` files; zero Must-fix findings
- [x] `markdown-gate.sh` passes on changed `.md` files
- [x] `check-scripting-language-policy.sh` passes
- [x] `code-review` skill (low effort) run; violations fixed
- [x] N/A — XcodeRefreshCodeIssuesInFile / BuildProject / swiftformat / swiftlint: no Swift source changes in this plan

---

## Phase 3 — `post-merge-sync.sh` Fixes

### Goal

Normalize the SHA length in the verdict block to 7 chars and add a comment explaining the
`cd "$REPO"` line in worktree context.

> **Note (informational):** Confirm `${PR_HEAD:0:12}` still exists in the verdict block
> before editing — it may already read `0:7`. Three error-message strings at lines 81, 113,
> and 135 also use `${PR_HEAD:0:12}`; these are out of scope for this plan but noted as a
> follow-up.

### Interfaces

- **Consumes:** `.claude/skills/gh-pr-create/scripts/post-merge-sync.sh`
- **Produces:** updated `post-merge-sync.sh`

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Read `post-merge-sync.sh`.
2. In the verdict echo block, change `PR_HEAD=${PR_HEAD:0:12}` → `PR_HEAD=${PR_HEAD:0:7}`.
   If it already reads `0:7`, skip this step.
3. Before the `cd "$REPO"` line, add:

   ```bash
   # cd to main repo root so git operations see .git/ directly (worktree-safe).
   ```

4. Run `/script-review` on the changed file.

### Checklist

- [x] `PR_HEAD` slice is `0:7` (was `0:12`) in the verdict block
- [x] Comment present before `cd "$REPO"`
- [x] `/script-review` run; zero Must-fix findings
- [x] `check-scripting-language-policy.sh` passes
- [x] 0941778 and 2b8176c closed
- [x] `code-review` skill (low effort) run; violations fixed
- [x] N/A — XcodeRefreshCodeIssuesInFile / BuildProject / swiftformat / swiftlint: no Swift source changes in this plan

---

## Phase 4 — `plan-tag-on-merge.sh` `--no-plan` Mode

### Goal

Add a `--no-plan` flag to `plan-tag-on-merge.sh` that enables planless ad-hoc tagging
(for correction commits without a formal plan file) when paired with `--release <kind>`.

### Interfaces

- **Consumes:** `.claude/scripts/plan-tag-on-merge.sh`
- **Produces:** updated `plan-tag-on-merge.sh` with `--no-plan` flag

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Read `plan-tag-on-merge.sh`.
2. Add `--no-plan` to the arg parser; make it mutually exclusive with `--plan`
   (exit 1 if both are given).
3. When `--no-plan` is set:
   - Skip `plan-resolve.sh` and plan-file validation
   - Require `--release <kind>` (exit 1 if absent with a clear error)
   - Skip `finish_plan_bug_at_land`
   - Set tag message to `"Ad-hoc ${RELEASE} patch — no associated plan"`
   - Set `plan:` trailer in tag body to `plan:none`
   - Emit `NO_PLAN=true` in the verdict block
4. Run `/script-review` on the changed file.
5. Smoke: invoke the new `--no-plan` path with a deliberate error (e.g. omit `--release`)
   and confirm it exits 1 with a clear message.

### Checklist

- [x] `--no-plan` flag added; mutually exclusive with `--plan`
- [x] `--release` required when `--no-plan` set; exits 1 with clear error if absent
- [x] Plan-bug close skipped in `--no-plan` mode
- [x] Tag message and `plan:` trailer correct in `--no-plan` mode
- [x] `NO_PLAN=true` in verdict block
- [x] `/script-review` run; zero Must-fix findings
- [x] `check-scripting-language-policy.sh` passes
- [x] 593ddcd closed
- [x] `code-review` skill (low effort) run; violations fixed
- [x] N/A — XcodeRefreshCodeIssuesInFile / BuildProject / swiftformat / swiftlint: no Swift source changes in this plan

---

## Phase 5 — `check-post-tag-leftovers.sh` Squash Fix

### Goal

Replace the ancestry-range leftover check with a `git cherry` patch-equivalence check to
eliminate false positives on squash-merged PR branches. Also fix the header comment order.

### Interfaces

- **Consumes:** `.claude/scripts/check-post-tag-leftovers.sh`
- **Produces:** updated `check-post-tag-leftovers.sh`

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Read `check-post-tag-leftovers.sh`.
2. Replace the leftover-detection block with the `git cherry`-based filter (array + for loop;
   3-argument `git cherry` per Decision D4):

   ```bash
   # Collect commits in the tag-to-branch range
   in_range=()
   while IFS= read -r sha; do
       [[ -n "$sha" ]] || continue
       in_range+=("$sha")
   done < <(git rev-list "${TAG}..${BRANCH}" 2>/dev/null || true)

   # Keep only commits whose patches are NOT yet on origin/master
   leftovers=()
   for sha in "${in_range[@]}"; do
       cherry="$(git cherry origin/master "$sha" "${sha}^" 2>/dev/null | head -1 || true)"
       [[ "$cherry" == "+"* ]] || continue
       leftovers+=("$(git log --oneline -1 "$sha" 2>/dev/null)")
   done
   ```

3. Fix the header comment order: move `# Exit:` to after `# approved:`.
4. Run `/script-review` on the changed file.

### Checklist

- [x] `git cherry` filter in place; ancestry-range-only check removed
- [x] `git cherry` uses 3-argument form `git cherry origin/master "$sha" "${sha}^"`
- [x] Array + for loop used (no here-string on the range collection); safe under bash-5
- [x] Header comment order corrected (`# approved:` before `# Exit:`)
- [x] `/script-review` run; zero Must-fix findings
- [x] `check-scripting-language-policy.sh` passes
- [x] 600e6d2 and 99a8e8b closed
- [x] `code-review` skill (low effort) run; violations fixed
- [x] N/A — XcodeRefreshCodeIssuesInFile / BuildProject / swiftformat / swiftlint: no Swift source changes in this plan

---

## Phase 6 — `AGENT_DETERMINISM_HINTS` Tests

> **Status: Pre-completed.** Both `AGENT_DETERMINISM_HINTS` `@test` cases and required
> fixtures are already present in `skill-signals.bats` and `tests/fixtures/` (commit
> 8789e338). Checklist items are pre-marked `[x]` for traceability; verify before treating
> as done.

### Goal

Add two bats tests for the `AGENT_DETERMINISM_HINTS` signal in `skill-signals.bats` to
close the test-coverage gap left when the signal was added.

### Interfaces

- **Consumes:** `.claude/skills/skill-review/tests/skill-signals.bats`
- **Produces:** updated `skill-signals.bats` with two new `@test` cases

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Read `skill-signals.bats` to verify both `AGENT_DETERMINISM_HINTS` `@test` cases are
   present (det-positive and det-negative fixtures).
2. Run `/opt/homebrew/bin/bash .claude/skills/skill-review/tests/run-tests.sh` and confirm
   zero failures.

### Checklist

- [x] Two `AGENT_DETERMINISM_HINTS` `@test` cases present in `skill-signals.bats`
- [x] Positive test: deterministic-only dispatch → score ≥ 1
- [x] Negative test: judgment keyword present → score = 0
- [x] `run-tests.sh` passes (zero failures)
- [x] `check-scripting-language-policy.sh` passes
- [x] aef966f closed
- [x] `code-review` skill (low effort) run; violations fixed
- [x] N/A — XcodeRefreshCodeIssuesInFile / BuildProject / swiftformat / swiftlint: no Swift source changes in this plan

---

## Phase 7 — `PROSE_BRANCH_COUNT` Rule

> **Status: Pre-completed.** The `PROSE_BRANCH_COUNT ≥ 8` rule was added to
> `.claude/skills/skill-review/references/rules/complexity.md` in commit 8789e338. Checklist
> items are pre-marked `[x]` for traceability; verify before treating as done.

### Goal

Add a `PROSE_BRANCH_COUNT ≥ 8` routing-table gate to `rules/complexity.md`,
distinguishing conditional gate-selection (extractable, "Should fix") from contextual
reasoning (judgment, informational).

### Interfaces

- **Consumes:** `.claude/skills/skill-review/references/rules/complexity.md`
- **Produces:** updated `rules/complexity.md`

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. Verify the `PROSE_BRANCH_COUNT ≥ 8` rule is present in
   `.claude/skills/skill-review/references/rules/complexity.md`. If not, add the following
   rule:

   > **`PROSE_BRANCH_COUNT` gate.** When `PROSE_BRANCH_COUNT ≥ 8`, inspect the branch
   > language in the body:
   >
   > - **Conditional gate-selection** (e.g. `if file is .sh → shellcheck; if .md →
   >   markdownlint`) — a routing table the agent re-derives identically each invocation.
   >   Severity: **Should fix** — "N branch points form a routing table; extract to a
   >   script (`/script-extract`)."
   > - **Contextual reasoning** (e.g. `if the user intends X / depending on what the agent
   >   observes`) — judgment not extractable. Severity: **Informational** — report count as
   >   a decomposition cue.

2. Verify the rule distinguishes **conditional gate-selection** (routing table, "Should fix")
   from **contextual reasoning** (judgment, informational) — see Decision D5.
3. Run `markdown-gate.sh` on any changed `.md` files.
4. Acceptance check: run `skill-review` on `git-commit/SKILL.md` (which has
   `PROSE_BRANCH_COUNT=14`) and confirm a Should-fix routing-table finding is produced.

### Checklist

- [x] `PROSE_BRANCH_COUNT ≥ 8` rule present in `rules/complexity.md`
- [x] Rule distinguishes conditional gate-selection vs. contextual reasoning
- [x] `markdown-gate.sh` passes on changed files
- [x] Acceptance: `skill-review` on `git-commit/SKILL.md` produces Should-fix routing-table finding
- [x] 817dce7 closed
- [x] `code-review` skill (low effort) run; violations fixed
- [x] N/A — XcodeRefreshCodeIssuesInFile / BuildProject / swiftformat / swiftlint: no Swift source changes in this plan

---

## Phase 8 — `detect-deterministic-llm.sh` Promotion

> **Status: Pre-completed.** `detect-deterministic-llm.sh` is already at
> `.claude/scripts/detect-deterministic-llm.sh`, `test-utils.bash` already uses the
> repo-root-relative path, and `session-audit/SKILL.md` Step 5 already references the
> `.claude/scripts/` path (commit 8789e338). Checklist items are pre-marked `[x]` for
> traceability; verify before treating as done.

### Goal

Move `detect-deterministic-llm.sh` from the skill-local `session-audit/scripts/` to the
shared `.claude/scripts/` surface; update all dependents and regenerate `INDEX.md`.

### Interfaces

- **Consumes:** `.claude/scripts/detect-deterministic-llm.sh` (already promoted from `session-audit/scripts/`)
- **Produces:** `.claude/scripts/detect-deterministic-llm.sh` (already present), updated `test-utils.bash`, updated `session-audit/SKILL.md`, updated `.claude/scripts/INDEX.md`

### Prerequisites

Phase 7 checklist all `[x]`.

### Steps

1. Verify `.claude/scripts/detect-deterministic-llm.sh` is present with the correct
   three-field header (`when:`, `usage:`, `approved:`).
2. Verify `.claude/skills/session-audit/scripts/detect-deterministic-llm.sh` is deleted.
3. Verify `test-utils.bash` uses the repo-root-relative path via `git rev-parse`.
4. Verify `session-audit/SKILL.md` Step 5 references the `.claude/scripts/` path.
5. Verify `INDEX.md` contains the entry and `--check` exits 0.
6. Run `/opt/homebrew/bin/bash .claude/skills/session-audit/tests/run-tests.sh` and confirm
   zero failures.

### Checklist

- [x] `.claude/scripts/detect-deterministic-llm.sh` present with correct three-field header
- [x] `session-audit/scripts/detect-deterministic-llm.sh` deleted
- [x] `test-utils.bash` uses repo-root-relative path via `git rev-parse`
- [x] `session-audit/SKILL.md` Step 5 references `.claude/scripts/` path
- [x] `INDEX.md` regenerated; new entry present and `--check` exits 0
- [x] Session-audit test suite passes (zero failures)
- [x] `/script-review` run on new script; zero Must-fix findings
- [x] `check-scripting-language-policy.sh` passes
- [x] a24bc1c closed
- [x] `code-review` skill (low effort) run; violations fixed
- [x] N/A — XcodeRefreshCodeIssuesInFile / BuildProject / swiftformat / swiftlint: no Swift source changes in this plan

---

## Phase 9 — Exports, Docs, CHANGELOG

### Goal

Final bookkeeping before commit: CHANGELOG entries for all phases, context-review,
markdown gate, format/lint/code-review gate.

> **N/A — public symbol exports / DocC / Vision.md:** `.claude/`-only plan; no public API
> changes and no Swift source changes.

### Interfaces

- **Consumes:** All files changed in Phases 1–5
- **Produces:** Updated `CHANGELOG.md`; clean lint + review pass

### Prerequisites

Phase 8 checklist all `[x]`.

### Steps

1. Run `/context-review` on all CLAUDE.md, skill body, and hook files changed in this
   session; resolve any Must-fix items before proceeding.
2. Add CHANGELOG entries for all phases (1–5 implemented; 0/6/7/8 pre-completed):
   - Phase 1: `check-plan-file.sh` dual-form resolver (af7d8bc)
   - Phase 2: `plan-import.sh` Spec: guard + `plan-template.md` update (3591127)
   - Phase 3: `post-merge-sync.sh` SHA normalization (0941778, 2b8176c)
   - Phase 4: `plan-tag-on-merge.sh` `--no-plan` mode (593ddcd)
   - Phase 5: `check-post-tag-leftovers.sh` git cherry filter (600e6d2, 99a8e8b)
   - Phase 6: `AGENT_DETERMINISM_HINTS` tests — pre-done (aef966f)
   - Phase 7: `PROSE_BRANCH_COUNT ≥ 8` rule in `rules/complexity.md` — pre-done (817dce7)
   - Phase 8: `detect-deterministic-llm.sh` promotion — pre-done (a24bc1c)
3. Check CLAUDE.md for any stale skill references introduced or affected by this plan.
4. Run `markdown-gate.sh` on all changed `.md` files.
5. Run `run-linters.sh` on all changed files; fix any violations.
6. Run `/code-review` (low effort) on all changed files; fix any Must-fix findings.

### Checklist

- [x] `/context-review` run; all Must-fix items resolved
- [x] CHANGELOG entries present for all phases 1–8
- [x] CLAUDE.md stale-reference check clean
- [x] `markdown-gate.sh` passes on changed `.md` files
- [x] Format/lint gate passes (`run-linters.sh`)
- [x] `/code-review` (low effort) run; violations fixed
- [x] N/A — XcodeRefreshCodeIssuesInFile / BuildProject / swiftformat / swiftlint: no Swift source changes in this plan
- [x] N/A — public symbol exports / DocC / Vision.md: no public API changes

---

## Phase 10 — Commit & Tag

### Goal

Create the plan-final commit on `wt/slot3`. The annotated release tag is computed at land.

### Prerequisites

Phase 9 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree is clean (or only intentional final files).
2. Stage any files not yet committed.
3. Commit with:

   ```text
   Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep · Phase 10 — Commit & Tag

   Clears nine .claude/-only bugs across tooling-patch-sweep and Group E
   skill/workflow-quality triage sessions. Fixes check-plan-file.sh Dewey
   path, plan-import.sh Spec: guard, post-merge-sync.sh SHA normalization,
   plan-tag-on-merge.sh --no-plan mode, check-post-tag-leftovers.sh squash
   false-positive, AGENT_DETERMINISM_HINTS bats coverage, PROSE_BRANCH_COUNT
   routing-table rule, and detect-deterministic-llm.sh promotion.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on the feature branch.

### Checklist

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---

## Open Questions

_None at time of writing. All design decisions from both source specs are resolved._

---

## Implementation History

- `6f5914d2` Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep · Phase 1 — check-plan-file.sh Routing Fix
- `6987aa7f` Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep · Phase 2 — plan-import.sh Spec: Guard
- `30d543c9` Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep · Phase 3 — post-merge-sync.sh Fixes
- `31d1078a` Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep · Phase 4 — plan-tag-on-merge.sh --no-plan Mode
- `baaad638` Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep · Phase 5 — check-post-tag-leftovers.sh Squash Fix
- `ab1b91d2` Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep · Phase 9 — Exports, Docs, CHANGELOG
- `af765462` Plan 2026-08-06-tooling-and-skill-workflow-quality-patch-sweep · Phase 10 — Commit & Tag
