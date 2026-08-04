# Tooling Patch Sweep — plan-resolve Routing, plan-import Spec: Guard, Land/Merge Fixes

**Date:** 2026-08-04
**Release kind:** patch
**Type:** tooling
**Bugs closed (new code):** af7d8bc (P0), 3591127 (P1), 0941778, 593ddcd, 600e6d2, 2b8176c, 99a8e8b
**Bugs closed (already fixed by 0.3.36):** 31d15d4, c0488ae
**Deferred:** df8e73a (wiki-ingest forest write roots — separate wiki plan)
**Editorial (in stopped plan):** 0b2cd8c (skill-review-criteria-split phase ordering — Phase 0 of that plan once af7d8bc is fixed)

---

## Background

A triage session on 2026-08-04 identified nine `.claude/`-only bugs. The most urgent
(`af7d8bc`) actively stops `plan-implement` on the current `2026-08-04-skill-review-
criteria-split-design` plan: `check-plan-file.sh` hardcodes the old Dewey path
`plans/Plan${PLAN}.md` but all plan files are now date-slug form. The fix is a
one-line change.

Two performance bugs (`31d15d4`, `c0488ae`) were resolved by the 0.3.36 batching plan
(`2026-08-03-git-bug-import-batching-and-issue-skill-foundation`) but were never closed.
This plan closes them as housekeeping.

The remaining bugs span two subsystems: `plan-import.sh`/`plan-project.sh` (Spec: header
guard) and the land/merge script suite (post-merge-sync.sh, plan-tag-on-merge.sh,
check-post-tag-leftovers.sh).

No Swift source changes. No Package.swift changes.

---

## Delivered vs. Deferred

| | Prior state | This plan end state |
|---|---|---|
| check-plan-file.sh plan resolution | Hardcoded `Plan${PLAN}.md` (Dewey-only, broken) | Uses `plan-resolve.sh` (dual-form) |
| plan-import.sh Spec: field | Unknown behavior on unrecognized field | Recognized, documented, intentionally not imported |
| plan template | No `Spec:` field shown | `Spec:` documented as optional navigational field |
| post-merge-sync.sh SHA lengths | PR_HEAD=12 chars, NEW_HEAD=7 chars (inconsistent) | Both normalized to 7 chars (--short default) |
| post-merge-sync.sh worktree comment | Silent `cd "$REPO"` in worktree context | One-line comment explaining the cd target |
| plan-tag-on-merge.sh | Requires `--plan <label>` (no ad-hoc mode) | `--no-plan` flag enables planless tagging with `--release <kind>` |
| check-post-tag-leftovers.sh false positive | Fires on squash-merge branches (commits already squash-merged) | Uses `git cherry` patch-equivalence to filter squashed commits |
| check-post-tag-leftovers.sh header comment | `# Exit:` out of order | Moved to correct position after `# approved:` |
| 31d15d4 / c0488ae git-bug perf bugs | Open (root cause fixed by 0.3.36) | Closed as resolved |
| wiki-ingest forest write roots (df8e73a) | Open | Deferred — separate wiki plan |

---

## Design Decisions

### D1 — check-plan-file.sh: use plan-resolve.sh (af7d8bc)

**File:** `.claude/skills/phase-implement/scripts/check-plan-file.sh`

**Root cause:** the script constructs the plan path as `$REPO/plans/Plan${PLAN}.md`. The
Dewey form (`PlanN.md`) was deprecated and all files were migrated to date-slug form in
Plan 3.8. `plan-resolve.sh` (at `.claude/scripts/plan-resolve.sh`) already handles both
forms via dual-form regex; `check-plan-file.sh` was not updated when the resolver was
introduced.

**Fix:**

```bash
# Before
PLAN_FILE="$REPO/plans/Plan${PLAN}.md"
if [[ -f "$PLAN_FILE" ]]; then
    echo "$PLAN_FILE"
else
    echo "MISSING: plans/Plan${PLAN}.md ..." >&2
    exit 1
fi

# After
resolve="$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-resolve.sh" "$PLAN" 2>&1)" || {
    echo "MISSING: could not resolve plan '$PLAN' — wrong branch or plan not yet created" >&2
    exit 1
}
PLAN_FILE="$REPO/plans/$(sed -n 's/^PLAN_FILE=//p' <<< "$resolve")"
echo "$PLAN_FILE"
```

**Delivery:** Phase 1. Commit and push immediately after this phase so `plan-implement`
can resume on the stopped plan without waiting for the full PR.

---

### D2 — plan-import.sh + plan-project.sh: guard Spec: header (3591127)

**Files:** `.claude/scripts/plan-import.sh`, `.claude/scripts/plan-project.sh`,
`.claude/skills/plan-create/references/plan-template.md`

**Root cause:** `2026-08-03-wiki-as-wt-wiki-orphan-branch-with-archival-pipeline`
introduced `> **Spec:** docs/specs/2026-08-03-wiki-worktree-archival-design.md` in its
plan header. `plan-import.sh` uses targeted `sed` patterns for the fields it knows about
(`Release:`, `Landed:`); an unrecognized `> **Keyword:**` line is silently ignored.
There is no current phantom-value risk, but the field is undocumented, making it unclear
whether future import changes might accidentally pick it up.

**Fix (YAGNI):** `Spec:` is a navigational field (human-readable pointer to a design
doc); it has no meaning in the git-bug store. The correct resolution is:

1. Add an explicit comment in `plan-import.sh` near the header-parsing block:
   `# Spec: is a recognized navigational field; intentionally not imported into git-bug.`
2. Add `> **Spec:** <optional: path to design doc>` to `plan-template.md` with a comment
   that it is optional and git-bug-store-invisible.

No parser code changes needed. No new git-bug labels or fields.

**Bats test:** add one fixture to `plan-import.bats` (if it exists) or a comment in the
script: a plan file with a `Spec:` header still produces the correct `release`, `title`,
and `slug` extraction results.

---

### D3 — post-merge-sync.sh: normalize SHA lengths (0941778)

**File:** `.claude/skills/gh-pr-create/scripts/post-merge-sync.sh`

The verdict block emits `PR_HEAD=${PR_HEAD:0:12}` (12 chars) and
`NEW_HEAD=$(git rev-parse --short HEAD)` (7 chars, git default). Both should be 7 chars
to match `git log --oneline` output and make the verdict block consistent for any script
that diffs them.

**Fix:** change `PR_HEAD=${PR_HEAD:0:12}` → `PR_HEAD=${PR_HEAD:0:7}` in the verdict
`echo` block at the bottom of the script.

---

### D4 — post-merge-sync.sh: worktree cd comment (2b8176c)

**File:** `.claude/skills/gh-pr-create/scripts/post-merge-sync.sh`

The line `cd "$REPO"` at line 21 silently changes the working directory from the
`.worktrees/slot*/` tree to the main repo root. In a worktree this is non-obvious and
has confused reviewers.

**Fix:** add one comment line before the `cd`:

```bash
# cd to main repo root so git operations see .git/ directly (worktree-safe).
cd "$REPO"
```

---

### D5 — plan-tag-on-merge.sh: --no-plan mode (593ddcd)

**File:** `.claude/scripts/plan-tag-on-merge.sh`

**Use case:** ad-hoc patch tags for commits that correct bot identity, CI config, or
tooling without a formal plan file (e.g. the 0.3.14 manual tag correction after the
version-stamp override). Currently `--plan <label>` is required and plan-resolve.sh must
find a real plan file.

**New flag:** `--no-plan`

When `--no-plan` is set:

| Behavior | With `--plan` | With `--no-plan` |
|---|---|---|
| Plan resolution | `plan-resolve.sh` | Skipped |
| Plan file validation | Required | Skipped |
| `--release <kind>` | Optional (read from plan file) | **Required** |
| `--prospective <X.Y.Z>` | Required | Required |
| Plan-bug close (`finish_plan_bug_at_land`) | Runs | Skipped |
| `plan:` trailer in annotated tag message | `plan: <label>` | `plan:none` |
| Tag write + post-tag assertion | Unchanged | Unchanged |
| PR merge verification | Unchanged | Unchanged |

`--plan` and `--no-plan` are mutually exclusive; the arg parser exits 1 if both are
given. When `--no-plan` is set and `--release` is absent, exits 1 with an error message.

**Tag message** in `--no-plan` mode: `"Ad-hoc ${RELEASE} patch — no associated plan"` (the
plan-file summary extraction is skipped). The `plan:` trailer in the annotated tag body
is set to `plan:none` rather than a label.

Output adds one line: `NO_PLAN=true` in the verdict block so callers can detect the mode.

---

### D6 — check-post-tag-leftovers.sh: squash-merge false positive (600e6d2)

**File:** `.claude/scripts/check-post-tag-leftovers.sh`

**Root cause:** after a GitHub squash-merge, the PR branch still carries the original
un-squashed commits. `git log "${TAG}..${BRANCH}"` reports these as leftovers because
the squash commit S is a *new* commit — the original PR commits are not ancestors of S
even though their patches are already in S. `--not origin/master` would not help here:
the original PR commits are also not reachable from `origin/master` by ancestry; only
their *patch content* is present (via the squash).

**Fix:** replace the ancestry-range check with a `git cherry`-based patch-equivalence
check. `git cherry origin/master <sha>` outputs `- <sha>` if the patch is already
applied to origin/master, `+ <sha>` if not. Only `+` commits are genuine leftovers.

```bash
# Phase 1: collect commits in the tag-to-branch range (unchanged)
in_range=$(git rev-list "${TAG}..${BRANCH}" 2>/dev/null || true)

# Phase 2: of those, keep only commits whose patches are NOT yet on origin/master
leftovers=()
while IFS= read -r sha; do
    [[ -n "$sha" ]] || continue
    cherry="$(git cherry origin/master "$sha" 2>/dev/null | head -1 || true)"
    [[ "$cherry" == "+"* ]] || continue
    leftovers+=("$(git log --oneline -1 "$sha" 2>/dev/null)")
done <<< "$in_range"
```

Squashed PR commits are marked `-` (patch already on master) and are excluded.
Genuine post-PR commits are marked `+` and are reported.

**Prerequisite:** the script already calls `git fetch origin --tags --quiet` before the
check, so `origin/master` and the tag are current.

---

### D7 — check-post-tag-leftovers.sh: header comment order (99a8e8b)

**File:** `.claude/scripts/check-post-tag-leftovers.sh`

The standard script header block order is: `# when`, `# usage`, `# approved`, `# Exit`.
The current file has `# Exit` before `# approved`. Swap the two lines.

---

## Phase Structure

| Phase | Deliverable | Bugs closed | Special |
|---|---|---|---|
| 0 | Close 31d15d4 + c0488ae via issue-review | 31d15d4, c0488ae | No code changes |
| 1 | Fix check-plan-file.sh (D1) | af7d8bc | **Commit + push immediately** |
| 2 | plan-import.sh + plan-project.sh Spec: guard (D2) | 3591127 | |
| 3 | post-merge-sync.sh fixes (D3 + D4) | 0941778, 2b8176c | |
| 4 | plan-tag-on-merge.sh --no-plan mode (D5) | 593ddcd | |
| 5 | check-post-tag-leftovers.sh fixes (D6 + D7) | 600e6d2, 99a8e8b | |

---

## Risks and Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| plan-resolve.sh exits non-zero on a valid plan label in edge cases | Low | check-plan-file.sh propagates stderr from plan-resolve.sh; Phase 1 includes a manual smoke test against the stopped plan's label |
| `git cherry` reports `+` for a commit whose patch is already squash-merged (false positive) | Very low | git cherry compares patch diff, not ancestry; a squash commit incorporating a patch marks it `-`; the scenario would require an identical patch applied twice on different branches |
| `--no-plan` mode used accidentally when a plan exists (skips plan-bug close) | Low | Mutually exclusive with `--plan`; documented in usage() |
| Spec: guard bats test doesn't exist (no plan-import.bats) | Med | Fallback: add inline comment in script + note in phase checklist to verify manually |

---

## Non-Goals

- wiki-ingest forest write roots (df8e73a) — separate plan
- skill-review-criteria-split phase ordering (0b2cd8c) — Phase 0 of that plan
- Any Swift source or Package.swift changes
- Upgrading git-bug or changing the lock contract
- Auto-pruning draft plan-bug pollution (251d036 — accepted residual)
