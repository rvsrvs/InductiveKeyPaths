# P1/P2 Bug Fix Sweep

> **Release:** patch
> **Landed:** 0.4.3
> **Depends on:** 0.4.2 (2026-08-07-zero-heap-string-layer-removal)

---

## Overview

Twelve bugs were confirmed closed by the 2026-08-07 bug-DB triage sweep (8 stale stop-triage
tickets + 4 already-resolved in code). This plan fixes the 8 remaining confirmed-open
actionable bugs: two P1s (push-wiki data-loss risk, plan-review stall) and six P2s
(plan-review stale path, plan-labels API gap, wiki health verification, CLAUDE.md sync
drift, and three planning-process documentation gaps). No library types or public Swift
API are changed.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| Library API | zero-heap stack-only optics (0.4.2) | **unchanged** |
| plan-review.js | stale `PROJECT.md` refs; potential run-#2 stall | README.md refs ✓; stall guard ✓ |
| push-wiki.sh | plain force-push, no divergence guard (P1) | pre-push divergence check ✓ |
| plan-labels.sh | no public `parse-plan-phases` subcommand | public `parse-plan-phases` ✓ |
| wiki verification | none | `check-wiki-health.sh` + verify pre-flight ✓ |
| Planning docs | gaps: pre-landed check, hotfix scaffold, plan-before-code | notes added to relevant skills ✓ |

### Unchanged behaviors

- All existing `plan-labels.sh` subcommands (`cmd_emit`, `cmd_validate_label`, `cmd_header`,
  `cmd_parse_header`, `cmd_validate_comment`) and their interfaces
- `push-wiki.sh` behaviour on a clean push (no divergent commits) is identical to before
- `plan-review.js` review logic and output format — only the file-path reference and a
  budget guard are changed
- All Swift sources, public API, and test targets — untouched

---

## Non-Goals

- Deferred bugs (`deferred` / `out-of-scope` labels in git-bug) **that are not actively fixed in this plan** — those stay open; bugs `7075742` and `e17caef` carry those labels but are explicitly addressed in Phase 1 and are closed there
- session-audit, skill-optimize, Swift hierarchy, NoTopLevelFuncRule, workflow-IR spike —
  all explicitly deferred; not addressed here
- `wiki-create` skill (depends on `80874ee` path-discovery design, separate plan)
- Root-cause diagnosis of `aecd3af` plan-review stall — Phase 3 adds a guard; diagnosis
  is a follow-on bug
- Any `Package.swift` dependency changes

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Phase 2 push-wiki guard causes false-positive abort on a valid first-push (no remote master yet) | Low | Guard checks if remote ref exists before comparing; exits 0 (no abort) if remote is empty |
| Phase 3 stall guard doesn't prevent all stall scenarios (root cause unknown) | Med | Guard is defensive only (budget cap + periodic diagnostic log); bug `aecd3af` stays open until root cause diagnosed |
| Phase 5 wiki health check fails in CI where wiki worktree is absent | Low | Script gates on worktree presence; exits 0 with a warning if `.worktrees/wiki` is absent |
| Phase 6 CLAUDE.md drift audit misses a new section added after this plan | Low | Guard uses grep over section headers; adding new headers is a forward-looking risk documented in bug `cdd786f` |

---

## Global Constraints

- Bash-5 only (`#!/opt/homebrew/bin/bash`); no `mapfile`/`readarray` in raw tool shell
- JS workflow files: `node --check` must pass; no TypeScript
- No `Package.swift` changes
- No Swift source changes — this plan touches only scripts, workflows, and skill docs
- No direct push to `master`; land via merge-ready PR

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Close P3 false-positive stop bug `9633fc4` |
| 1 | plan-review.js: fix stale PROJECT.md refs | `7075742`, `e17caef` closed |
| 2 | push-wiki.sh: divergence guard | `b21302a` closed (P1 data-loss risk eliminated) |
| 3 | plan-review.js: run-#2 stall guard | `aecd3af` partially addressed (guard added) |
| 4 | plan-labels.sh: `parse-plan-phases` subcommand | `ffcf8f7` closed |
| 5 | Wiki: `check-wiki-health.sh` + verify pre-flight | `d62f6a2` closed |
| 6 | check-agents-claude-sync.sh: re-audit watched sections | `cdd786f` closed |
| 7 | Planning-process docs: pre-landed check, hotfix scaffold, plan-before-code | `38b2179`, `96ec5d5`, `af0250d` closed |
| 8 | Exports, Docs, CHANGELOG | CHANGELOG, skill updates, context-review clean |
| 9 | Commit & Tag | Plan commit; release kind recorded; **version tag at land** |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Phase ordering: P1s first | Two P1 bugs carry real risk (data-loss, workflow stall) | P1s last vs. P1s first | P1s in Phases 2–3; P2s follow |
| D2 | Stall guard: inline in plan-review.js vs. external script | `workflow-budget.sh` referenced in bug `aecd3af` doesn't exist | Create new script vs. inline guard | Inline — plan-review.js already controls the agent dispatch; no external script needed |
| D3 | wiki health: new script vs. inline verify step | verify skill needs a hook point | Add to verify's pre-flight list vs. standalone script | Standalone `check-wiki-health.sh` wired via verify pre-flight — composable, independently testable |

### D1 — Phase ordering: P1s first

The push-wiki force-push risk (`b21302a`) can silently destroy wiki commits if triggered
before the guard lands. The plan-review stall (`aecd3af`) is a hard workflow block for
anyone who triggers run #2. Both are more urgent than the P2 tooling gaps, so they land
in Phases 2–3 while the simpler P2 fixes follow in 4–7.

### D2 — Stall guard: inline vs. external script

The bug `aecd3af` mentions a `scripts/workflow-budget.sh` that does not exist. Creating
it would add a new script file that needs headers, tests, and INDEX registration — scope
creep for a guard that is a two-line change to `plan-review.js`. The guard (a `MAX_RUNS`
counter or budget cap on the agent-dispatch loop) lives inline where the stall occurs.

### D3 — Wiki health: standalone script vs. inline verify step

`check-wiki-health.sh` is independently invocable (useful outside verify), does not
require Swift tooling, and follows the same pattern as `check-doc-links.sh`. Wiring it
into the verify skill's pre-flight is a one-line addition to `verify/SKILL.md`. This
gives both standalone use and automatic verify integration without touching the verify
skill's core logic.

---

## Architectural Notes

No library types, public Swift API, or Swift source files are changed. All modifications
are confined to scripts, workflows, and skill docs:

- `.claude/workflows/plan-review.js` — Phases 1, 3, 7
- `.claude/skills/wiki-maintenance/scripts/push-wiki.sh` — Phase 2
- `.claude/scripts/plan-labels.sh` — Phase 4
- `.claude/scripts/check-wiki-health.sh` — Phase 5 (new script)
- `.claude/scripts/check-agents-claude-sync.sh` — Phase 6
- `.claude/skills/plan-create/references/hotfix-plan-template.md` — Phase 7 (new file)
- `.claude/skills/git-commit/SKILL.md` — Phase 7
- `.claude/workflows/plan-implement.js` — Phase 7

`Package.swift` is unchanged. No `InductiveKeyPath` module ABI is affected.

---

## Traceability

| Goal / requirement | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Fix P1 data-loss risk in push-wiki.sh | 2 | Add fetch + `rev-list` guard | Manual: run push-wiki.sh against a test remote with divergent commits; confirm abort |
| Fix P1 plan-review stall | 3 | Add budget cap + periodic log in plan-review.js | `node --check .claude/workflows/plan-review.js` |
| Fix stale PROJECT.md refs in plan-review.js | 1 | One-line path change; verify no `PROJECT.md` refs remain | `grep -r PROJECT.md .claude/workflows/plan-review.js` returns empty |
| Expose `parse-plan-phases` as public subcommand | 4 | Add `cmd_parse_plan_phases` to plan-labels.sh dispatch | `plan-labels.sh parse-plan-phases --help` exits 0 |
| Add wiki repo verification | 5 | Write check-wiki-health.sh; add to verify pre-flight | `bash check-wiki-health.sh` exits 0 in a clean worktree |
| Audit CLAUDE.md sync markers | 6 | Update hard-coded section names in check-agents-claude-sync.sh | `bash check-agents-claude-sync.sh` exits 0 |
| Document pre-landed check, hotfix scaffold, plan-before-code | 7 | Edit plan-review.js prompts, plan-create references, git-commit SKILL.md | `markdown-review` skill on changed files |
| Bugs `7075742`, `e17caef`, `b21302a`, `aecd3af`, `ffcf8f7`, `d62f6a2`, `cdd786f`, `38b2179`, `96ec5d5`, `af0250d` closed | 0–7 | Per-phase | Bug status = closed after each phase |

---

## Phase 0 — Housekeeping

### Goal

Close the P3 false-positive stop-triage bug `9633fc4` that fired on a phase which had
actually completed successfully. While Phase 0 is typically used to commit leftover work
from the prior plan, the prior plan (0.4.2) is fully landed with a clean tree — no code
leftovers remain. This Phase 0 performs git-bug store housekeeping: removing the
false-positive entry establishes a correct baseline before the plan's other phases add
further bug operations to the store.

### Prerequisites

Prior plan (`2026-08-07-zero-heap-string-layer-removal`, 0.4.2) all phases `[x]`.

### Steps

1. Close bug `9633fc4` with a note:

   ```bash
   git bug bug status close 9633fc4
   git bug bug comment new 9633fc4 -m "Closing: false positive. The handoff for plan-implement STOP: 2026-08-07-subagent-session-audit Phase commit-and-tag explicitly confirms successful completion (SHA recorded, working tree clean, plan checklist updated). Stop-triage fired incorrectly."
   ```

2. Verify the working tree is clean (`git status`).

### Checklist

- [x] `9633fc4` status = closed
- [x] Working tree clean
- [x] No annotated release tag created in this phase

---

## Phase 1 — plan-review.js: Fix Stale PROJECT.md References

### Goal

Remove both stale `<ROOT>/.claude/PROJECT.md` references from `plan-review.js` (line 97)
and replace with `README.md`, so the versioning check no longer silently no-ops.

### Interfaces

- **Consumes:** `.claude/workflows/plan-review.js` (existing)
- **Produces:** `.claude/workflows/plan-review.js` with `PROJECT.md` → `README.md`

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Read `.claude/workflows/plan-review.js` and locate all references to `PROJECT.md`.

2. Replace **all** occurrences of `PROJECT.md` in `plan-review.js` — both the path-form
   reference (`<ROOT>/.claude/PROJECT.md` → `<ROOT>/README.md`) **and** any prose token
   (`PROJECT.md versioning scheme` → `README.md versioning scheme`) that appears in
   reviewer prompts. The acceptance-criterion grep in Step 3 checks for any remaining
   occurrence regardless of form, so all instances must be replaced.

3. Verify no `PROJECT.md` references remain:

   ```bash
   grep -n "PROJECT.md" "$(git rev-parse --show-toplevel)/.claude/workflows/plan-review.js"
   # expect: no output
   ```

4. Close bugs `7075742` and `e17caef`:

   ```bash
   git bug bug status close 7075742
   git bug bug comment new 7075742 -m "Fixed: plan-review.js now references README.md. Versioning check will no longer silently skip."
   git bug bug status close e17caef
   git bug bug comment new e17caef -m "Fixed: stale PROJECT.md ref updated to README.md in plan-review.js."
   ```

5. Stage and commit:

   ```text
   plan-implement 2026-08-08-p1-p2-bug-fix-sweep · Phase 1 — plan-review.js stale PROJECT.md refs
   ```

### Checklist

- [x] Zero `PROJECT.md` references remain in `plan-review.js`
- [x] `node --check "$(git rev-parse --show-toplevel)/.claude/workflows/plan-review.js"` exits 0
- [x] Bugs `7075742` and `e17caef` closed
- [x] `script-review` skill run on changed workflow; violations fixed
- [x] `markdown-review` skill run on any changed markdown; violations fixed
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 2 — push-wiki.sh: Pre-Push Divergence Guard

### Goal

Eliminate the silent-clobber P1 risk in `push-wiki.sh` by fetching the remote branch and
aborting if divergent commits would be overwritten.

### Interfaces

- **Consumes:** `.claude/skills/wiki-maintenance/scripts/push-wiki.sh` (existing)
- **Produces:** Same script with a `git fetch` + `rev-list` guard before the push

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Read `.claude/skills/wiki-maintenance/scripts/push-wiki.sh` to understand the current
   push logic.

2. Before the `git push wiki-github HEAD:master` line, insert:

   ```bash
   # Divergence guard: abort if the remote has commits not in our local branch
   git fetch wiki-github master 2>/dev/null || true
   REMOTE_REF=$(git ls-remote wiki-github refs/heads/master 2>/dev/null | awk '{print $1}')
   if [[ -n "$REMOTE_REF" ]]; then
     DIVERGED=$(git rev-list HEAD..wiki-github/master 2>/dev/null | wc -l | tr -d ' ')
     if [[ "$DIVERGED" -gt 0 ]]; then
       echo "ERROR: wiki-github/master has ${DIVERGED} commit(s) not in local HEAD:" >&2
       git log --oneline HEAD..wiki-github/master >&2
       echo "Resolve divergence before pushing. Aborting." >&2
       exit 1
     fi
   fi
   ```

3. Test manually (or describe the expected manual test):
   - A clean push (remote up-to-date or empty) must proceed without error.
   - A divergent push (remote has commits ahead) must abort with a descriptive error.

4. Close bug `b21302a`:

   ```bash
   git bug bug status close b21302a
   git bug bug comment new b21302a -m "Fixed: push-wiki.sh now fetches wiki-github/master and aborts with a descriptive error if the remote has divergent commits. Silent-clobber risk eliminated."
   ```

5. Stage and commit:

   ```text
   plan-implement 2026-08-08-p1-p2-bug-fix-sweep · Phase 2 — push-wiki.sh divergence guard
   ```

### Checklist

- [x] `push-wiki.sh` fetches and compares remote before pushing
- [x] Guard exits 0 when remote is empty or up-to-date
- [x] Guard exits non-zero with descriptive message when remote has divergent commits
- [x] Bug `b21302a` closed
- [x] `script-review` skill run on `push-wiki.sh`; violations fixed
- [x] `shellcheck` reports zero violations on `push-wiki.sh`
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 3 — plan-review.js: Run-#2 Stall Guard

### Goal

Prevent `plan-review.js` from spinning silently forever on a second invocation by adding
a defensive budget cap and periodic diagnostic log output.

### Interfaces

- **Consumes:** `.claude/workflows/plan-review.js` (from Phase 1)
- **Produces:** Same workflow with a `MAX_VERIFY_AGENTS` cap slicing the verify-pass input array before `parallel()`, and an updated verify-pass `log()` call referencing `cappedMustFix.length`

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Read `.claude/workflows/plan-review.js` to understand the agent-dispatch structure
   (how many agent calls are made and where they loop).

2. Add a `MAX_VERIFY_AGENTS` constant and slice the `mustFix` array before passing it to
   the verify `parallel()` call. `plan-review.js` dispatches agents via
   `parallel(mustFix.map(...))` — there is no loop, so a `break` is not valid. The cap
   is applied by slicing the input array before the `parallel()` call:

   ```javascript
   const MAX_VERIFY_AGENTS = 12  // defensive cap; prevents hang on very large finding sets
   if (mustFix.length > MAX_VERIFY_AGENTS) {
     log(`plan-review: ${mustFix.length} Must-fix findings; capping verify pass to first ${MAX_VERIFY_AGENTS} — re-run to verify remainder`)
   }
   const cappedMustFix = mustFix.slice(0, MAX_VERIFY_AGENTS)
   ```

   Then replace every reference to `mustFix` inside the verify-pass `parallel()` call
   with `cappedMustFix` (including the `.map(...)` input and the existing count variables).

3. Update the existing `log()` call immediately before the verify `parallel()` (currently
   `log(\`Adversarially verifying ${mustFix.length} Must-fix findings…\`)`) to reference
   `cappedMustFix.length` so the progress message reflects the capped count:

   ```javascript
   log(`Adversarially verifying ${cappedMustFix.length} Must-fix finding${cappedMustFix.length === 1 ? '' : 's'}…`)
   ```

4. `node --check` must still pass after the change:

   ```bash
   node --check "$(git rev-parse --show-toplevel)/.claude/workflows/plan-review.js"
   ```

5. Note in the bug: root cause undiagnosed; guard is defensive. Bug `aecd3af` remains open
   until root cause (git-bug lock contention / API retry loop) is confirmed and fixed.
   Add a label `partial-fix`:

   ```bash
   git bug bug label new aecd3af partial-fix
   git bug bug comment new aecd3af -m "Partial fix: plan-review.js now has a MAX_VERIFY_AGENTS cap slicing the verify-pass mustFix array. Run-#2 stall surfaces as a capped partial result rather than silent 0-byte output. Root cause (git-bug lock contention or API retry loop) remains undiagnosed — bug stays open."
   ```

6. Stage and commit:

   ```text
   plan-implement 2026-08-08-p1-p2-bug-fix-sweep · Phase 3 — plan-review.js stall guard
   ```

### Checklist

- [x] `MAX_VERIFY_AGENTS` constant declared; `mustFix.slice(0, MAX_VERIFY_AGENTS)` produces `cappedMustFix` before the verify `parallel()` call
- [x] Verify-pass `log()` updated to reference `cappedMustFix.length`
- [x] `node --check .claude/workflows/plan-review.js` exits 0
- [x] Bug `aecd3af` labelled `partial-fix`; comment added; bug stays open
- [x] `script-review` skill run on plan-review.js; violations fixed
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 4 — plan-labels.sh: Public `parse-plan-phases` Subcommand

### Goal

Add a public `parse-plan-phases` subcommand to `plan-labels.sh` so callers do not need
to source `plan-import.sh` internals.

### Interfaces

- **Consumes:** `.claude/scripts/plan-labels.sh` (existing); `plan-import.sh` internal
  phase-parsing logic (read-only reference)
- **Produces:** `plan-labels.sh` with new `parse-plan-phases` subcommand (external kebab-case dispatch name; internal bash function `cmd_parse_plan_phases` retains underscores)

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Read `.claude/scripts/plan-labels.sh` to understand the dispatch pattern and the
   existing subcommands. Read `.claude/scripts/plan-import.sh` to understand the internal
   phase-parsing logic that should be wrapped.

2. Add a `cmd_parse_plan_phases` function to `plan-labels.sh`:
   - Accepts a plan file path as `$1`
   - Prints one line per phase: `<phase-number> <phase-title>`
   - Delegates to the existing internal logic from `plan-import.sh` (via sourcing or
     calling the script) — do not duplicate the parsing logic

3. Add `parse-plan-phases` to the dispatch table and the `--help` output. The external
   dispatch name uses kebab-case to match existing conventions (`validate-label`,
   `parse-header`, `validate-comment`); the internal bash function may use
   `cmd_parse_plan_phases` (underscores are fine in function names).

4. Verify:

   ```bash
   ROOT=$(git rev-parse --show-toplevel)
   /opt/homebrew/bin/bash "$ROOT/.claude/scripts/plan-labels.sh" parse-plan-phases \
     "$ROOT/plans/2026-08-08-p1-p2-bug-fix-sweep.md"
   # expect: numbered phase list from this plan
   ```

5. Close bug `ffcf8f7`:

   ```bash
   git bug bug status close ffcf8f7
   git bug bug comment new ffcf8f7 -m "Fixed: plan-labels.sh now exposes parse-plan-phases as a public subcommand (kebab-case, matching existing conventions). Callers no longer need to source plan-import.sh internals."
   ```

6. Stage and commit:

   ```text
   plan-implement 2026-08-08-p1-p2-bug-fix-sweep · Phase 4 — plan-labels.sh parse-plan-phases
   ```

### Checklist

- [x] `plan-labels.sh parse-plan-phases <plan-file>` exits 0 and prints phase list
- [x] `plan-labels.sh parse-plan-phases --help` prints usage
- [x] Existing subcommands (`cmd_emit`, `cmd_validate_label`, etc.) unchanged
- [x] Bug `ffcf8f7` closed
- [x] `script-review` skill run on `plan-labels.sh`; violations fixed
- [x] `shellcheck` reports zero violations on `plan-labels.sh`
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 5 — Wiki: `check-wiki-health.sh` + Verify Pre-Flight

### Goal

Add a `check-wiki-health.sh` script that verifies the wiki worktree is present and
healthy, and wire it into the verify skill's pre-flight checklist.

### Interfaces

- **Consumes:** `.worktrees/wiki` worktree (existence check); `.claude/skills/verify/SKILL.md`
- **Produces:** `.claude/scripts/check-wiki-health.sh` (new); updated `verify/SKILL.md`

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Create `.claude/scripts/check-wiki-health.sh` with the standard three-field header.
   The script must:
   - Exit 0 silently if `.worktrees/wiki` does not exist (CI / non-wiki environment)
   - Verify the wiki worktree is on branch `wt/wiki` (`git -C .worktrees/wiki branch --show-current`)
   - Check that at least one `.md` file exists in `.worktrees/wiki`
   - Exit 1 with a descriptive message if any check fails

   ```bash
   #!/opt/homebrew/bin/bash
   # when: verifying wiki worktree health before a wiki-dependent operation, or as part of verify skill pre-flight
   # usage: check-wiki-health.sh
   # approved: yes
   set -euo pipefail
   ROOT=$(git rev-parse --show-toplevel)
   WIKI_PATH="$ROOT/.worktrees/wiki"

   if [[ ! -d "$WIKI_PATH" ]]; then
     echo "check-wiki-health: .worktrees/wiki absent — skipping (not an error)" >&2
     exit 0
   fi

   BRANCH=$(git -C "$WIKI_PATH" branch --show-current 2>/dev/null || echo "unknown")
   if [[ "$BRANCH" != "wt/wiki" ]]; then
     echo "ERROR: wiki worktree is on branch '$BRANCH', expected 'wt/wiki'" >&2
     exit 1
   fi

   MD_COUNT=$(find "$WIKI_PATH" -maxdepth 3 -name "*.md" | wc -l | tr -d ' ')
   if [[ "$MD_COUNT" -eq 0 ]]; then
     echo "ERROR: no .md files found in wiki worktree" >&2
     exit 1
   fi

   echo "check-wiki-health: OK (branch=wt/wiki, ${MD_COUNT} .md files found)"
   ```

2. Add `check-wiki-health.sh` to `.claude/scripts/INDEX.md` under the wiki section.

3. Add a step to `.claude/skills/verify/SKILL.md` pre-flight checklist:

   ```markdown
   - Run `bash "$(git rev-parse --show-toplevel)/.claude/scripts/check-wiki-health.sh"` — exits 0 if wiki worktree absent (not an error); fails if wiki branch is wrong or worktree is empty
   ```

4. Close bug `d62f6a2`:

   ```bash
   git bug bug status close d62f6a2
   git bug bug comment new d62f6a2 -m "Fixed: check-wiki-health.sh added to .claude/scripts/ and wired into verify skill pre-flight. Verifies wiki worktree presence, branch, and non-empty content."
   ```

5. Stage and commit:

   ```text
   plan-implement 2026-08-08-p1-p2-bug-fix-sweep · Phase 5 — check-wiki-health.sh
   ```

### Checklist

- [x] `check-wiki-health.sh` exits 0 with correct wiki worktree present
- [x] `check-wiki-health.sh` exits 0 (with warning) when `.worktrees/wiki` is absent
- [x] `check-wiki-health.sh` exits 1 when wiki is on wrong branch
- [x] `check-wiki-health.sh` added to `scripts/INDEX.md`
- [x] `verify/SKILL.md` pre-flight includes the health-check step
- [x] `markdown-review` skill run on `verify/SKILL.md`; violations fixed
- [x] Bug `d62f6a2` closed
- [x] `script-review` skill run on `check-wiki-health.sh`; violations fixed
- [x] `shellcheck` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 6 — check-agents-claude-sync.sh: Re-Audit Watched Sections

### Goal

Update the hard-coded section markers in `check-agents-claude-sync.sh` to reflect the
current CLAUDE.md structure after the readme-as-project-hub (0.3.39) and wiki (0.3.44)
plans restructured it.

### Interfaces

- **Consumes:** `.claude/scripts/check-agents-claude-sync.sh` (existing); `CLAUDE.md` (current)
- **Produces:** Updated `check-agents-claude-sync.sh` with correct section markers

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Read `CLAUDE.md` and list all top-level section headers (lines starting with `##`).

2. Read `.claude/scripts/check-agents-claude-sync.sh` and list the currently hard-coded
   section markers.

3. For each section marker in the script: verify it still matches a section header in
   the current `CLAUDE.md`. Update any that have drifted. Add markers for any new critical
   sections (e.g. sections added by the readme-as-project-hub or wiki plans).

4. Verify the script runs without error:

   ```bash
   ROOT=$(git rev-parse --show-toplevel)
   /opt/homebrew/bin/bash "$ROOT/.claude/scripts/check-agents-claude-sync.sh" 2>&1
   # expect: clean output, exit 0
   ```

5. Close bug `cdd786f`:

   ```bash
   git bug bug status close cdd786f
   git bug bug comment new cdd786f -m "Fixed: check-agents-claude-sync.sh watched sections audited against current CLAUDE.md structure (post readme-as-project-hub 0.3.39, wiki 0.3.44). All markers updated."
   ```

6. Stage and commit:

   ```text
   plan-implement 2026-08-08-p1-p2-bug-fix-sweep · Phase 6 — check-agents-claude-sync.sh audit
   ```

### Checklist

- [x] All watched section markers match current `CLAUDE.md` headings
- [x] `check-agents-claude-sync.sh` exits 0 on current repo
- [x] Bug `cdd786f` closed
- [x] `script-review` skill run on `check-agents-claude-sync.sh`; violations fixed
- [x] `shellcheck` reports zero violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 7 — Planning-Process Documentation Fixes

### Goal

Close three planning-process gaps by adding notes and a hotfix scaffold: pre-landed
deliverable check in plan-review, hotfix plan template, and plan-before-code guidance
in git-commit.

### Interfaces

- **Consumes:** `.claude/workflows/plan-review.js`; `.claude/workflows/plan-implement.js`; `.claude/skills/plan-create/references/`; `.claude/skills/git-commit/SKILL.md`
- **Produces:** Updated prompts in plan-review.js; updated `plan-implement.js` with plan-before-code reminder; new `hotfix-plan-template.md` in plan-create references; updated git-commit SKILL.md

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. **bug `38b2179`** — Pre-landed deliverables check in plan-review.js:

   In `.claude/workflows/plan-review.js`, add an instruction to the reviewer agent
   prompts: _"Cross-check proposed deliverables against `plans/INDEX.md` — if an
   equivalent deliverable was landed in a prior plan (status=complete), flag it as
   pre-landed and recommend removing it from scope."_

2. **bug `96ec5d5`** — Hotfix scaffold:

   Create `.claude/skills/plan-create/references/hotfix-plan-template.md` — a short
   variant of the plan template for commit-push-immediately plans:
   - Single phase: "Implement & Commit" (no Exports/CHANGELOG phase)
   - Note in header: `> **Release:** patch (hotfix)`
   - Explicit note: "Use this template when the entire plan is a single squash-commit
     pushed directly after implementation, with no review cycle between phases."

   Add a reference to it in `plan-create/references/label-and-args.md` under a
   "Scaffold variants" section.

3. **bug `af0250d`** — Plan-before-code note:

   In `.claude/skills/git-commit/SKILL.md`, add at the top of the Steps section:

   > **Plan-before-code rule:** If a plan file for the current work has not yet been
   > committed, commit the plan file first (as a standalone commit) before committing any
   > implementation files. Committing implementation alongside the plan in the same commit
   > creates misleading checklist states.

   Add the same note as a reminder in `.claude/workflows/plan-implement.js` at the point
   where the impl agent is dispatched.

4. Close all three bugs:

   ```bash
   git bug bug status close 38b2179
   git bug bug comment new 38b2179 -m "Fixed: plan-review.js reviewer prompts now include a cross-check against plans/INDEX.md for pre-landed deliverables."
   git bug bug status close 96ec5d5
   git bug bug comment new 96ec5d5 -m "Fixed: hotfix-plan-template.md added to plan-create/references/. label-and-args.md references it as a scaffold variant."
   git bug bug status close af0250d
   git bug bug comment new af0250d -m "Fixed: git-commit SKILL.md and plan-implement.js now include a plan-before-code rule reminder."
   ```

5. Stage and commit:

   ```text
   plan-implement 2026-08-08-p1-p2-bug-fix-sweep · Phase 7 — planning-process docs
   ```

### Checklist

- [x] `plan-review.js` reviewer prompts include pre-landed deliverables cross-check
- [x] `hotfix-plan-template.md` created in `plan-create/references/`
- [x] `label-and-args.md` references the hotfix scaffold variant
- [x] `git-commit/SKILL.md` has plan-before-code rule
- [x] `plan-implement.js` has plan-before-code reminder at dispatch point
- [x] Bugs `38b2179`, `96ec5d5`, `af0250d` closed
- [x] `node --check .claude/workflows/plan-review.js` exits 0
- [x] `node --check .claude/workflows/plan-implement.js` exits 0
- [x] `markdown-review` skill run on all changed `.md` files; violations fixed
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 8 — Exports, Docs, CHANGELOG

### Goal

Finalise documentation, update CHANGELOG, and run context-review.

### Prerequisites

Phase 7 checklist all `[x]`.

### Steps

1. Add a CHANGELOG entry for this plan under the next patch version heading. Reference all
   11 bug IDs touched across phases 0–7 by ID: `9633fc4` (Phase 0, closed); `7075742`
   and `e17caef` (Phase 1, closed); `b21302a` (Phase 2, closed); `aecd3af` (Phase 3,
   partial-fix — stays open); `ffcf8f7` (Phase 4, closed); `d62f6a2` (Phase 5, closed);
   `cdd786f` (Phase 6, closed); `38b2179`, `96ec5d5`, `af0250d` (Phase 7, closed).
   Also note the 12 bugs closed in the pre-plan triage sweep.
   Verify per-phase CHANGELOG entries are present for each phase that modifies a file;
   add any missing entries.

2. Run `/context-review`; resolve all Must-fix items.
   - CLAUDE.md must remain a map (≤ 100 lines, no duplicated skill procedures).

3. Verify `check-wiki-health.sh` appears in `scripts/INDEX.md`.

4. Update `hotfix-plan-template.md` reference in plan-create's README or skill overview
   if one exists.

5. Run `markdown-review` on all changed `.md` files; fix any violations.

### Checklist

- [x] CHANGELOG entry added for this plan (all 11 bug IDs referenced explicitly)
- [x] CHANGELOG per-phase entries verified; missing entries for phases 0–7 added
- [x] Evolution-series overall-progress table in CHANGELOG.md updated
- [x] `/context-review` run; all Must-fix items resolved
- [x] `check-wiki-health.sh` in `scripts/INDEX.md`
- [x] CLAUDE.md overview/tools section updated for `check-wiki-health.sh` and `hotfix-plan-template.md` (or explicit N/A if neither warrants a top-level entry)
- [x] Stale skill references removed from CLAUDE.md (or N/A if this plan added none)
- [x] SwiftLint / SwiftFormat — N/A per Global Constraints (no Swift source changes)
- [x] `markdown-review` on all changed files; no violations
- [x] `code-review` skill (low effort) run; violations fixed

---

## Phase 9 — Commit & Tag

### Goal

Create the plan-final commit on `wt/slot3`.

### Prerequisites

Phase 8 checklist all `[x]`.

### Steps

1. `git status` — confirm working tree is clean.
2. Stage any files not yet committed.
3. Commit:

   ```text
   Plan 2026-08-08-p1-p2-bug-fix-sweep · Phase 9 — Commit & Tag

   Closed 12 bugs in pre-plan triage (8 stale stop-triage + 4 already-fixed-in-code).
   Fixed 8 remaining actionable bugs: push-wiki divergence guard (P1), plan-review stall
   guard (P1), stale PROJECT.md refs, plan-labels parse-plan-phases, wiki health check,
   CLAUDE.md sync audit, hotfix plan scaffold, and planning-process documentation.
   Release kind: patch (concrete version assigned at land)
   ```

4. Do **not** run `git tag -a` on this branch.

### Checklist

- [x] Working tree clean after final commit
- [x] Commit message names plan label and release kind
- [x] No release annotated tag created on this branch
- [x] Header still has `> **Release:** patch` and `> **Landed:** _assigned at land_`

---

## Open Questions

- **aecd3af root cause:** The plan-review stall guard (Phase 3) is defensive; the actual
  root cause (git-bug lock contention vs. API retry loop vs. harness bug) remains
  undiagnosed. A follow-on investigation is needed before this bug can be fully closed.
- **`check-agents-claude-sync.sh` forward maintenance:** Phase 6 audits the current state,
  but the sync script will drift again as CLAUDE.md evolves. Consider whether the section
  markers should be generated from CLAUDE.md rather than hard-coded (separate design bug
  or follow-on to `cdd786f`).

---

## Implementation History

- `da7532c3` Plan 2026-08-08-p1-p2-bug-fix-sweep · Phase 0 — Housekeeping
- `9bd5a599` Plan 2026-08-08-p1-p2-bug-fix-sweep · Phase 9 — Commit & Tag
