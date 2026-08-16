#!/usr/bin/env bash
# Re-exec under bash 5+ if PATH resolved an older bash (hooks/MCP can carry a stripped PATH).
if ((BASH_VERSINFO[0] < 5)); then
    # shellcheck disable=SC2016  # ${BASH_VERSINFO[0]} expands in the probed shell, not here.
    for _b in $(command -v -a bash 2>/dev/null) /opt/homebrew/bin/bash /usr/local/bin/bash; do
        [ -x "$_b" ] || continue
        _v=$("$_b" -c 'echo ${BASH_VERSINFO[0]}' 2>/dev/null) || continue
        [ "${_v:-0}" -ge 5 ] && exec "$_b" "$0" "$@"
    done
    echo "requires bash 5+ (found $BASH_VERSION; none on PATH or either Homebrew prefix)" >&2
    exit 78
fi
set -euo pipefail
# pr-preflight.sh — the deterministic derivation behind gh-pr-create Steps 2–5.
#
# Extracted from gh-pr-create SKILL.md (bug 18eb94a): Steps 2–5 were a contiguous run of raw
# git+gh query mechanism (confirm-pushed / detect-base / check-existing-PR / summarise-commits)
# re-executed one command at a time. This script runs that derivation ONCE and emits a
# machine-readable verdict plus the commit material the agent drafts from. The judgment —
# drafting the PR title and body — stays in the skill; this script only reports the facts the
# skill's gates and drafting act on. It never pushes, rebases, or opens a PR.
#
# Behavior-preserving notes vs. the old prose:
#   * Step 3's "if the branch looks unrebased, stop" eyeball check becomes the deterministic
#     BEHIND_BASE count (commits in the base not yet in HEAD; >0 ⇒ a rebase is needed).
#   * Worktree branches (wt/*) pin BASE to master, exactly as the prose stated; otherwise BASE
#     is the gh default branch, falling back to main when gh is unavailable or errors.
#
# Output (stdout). A KEY=value verdict block, a blank line, then delimited commit material:
#   BRANCH=<current branch>
#   REMOTE_EXISTS=true|false         # does origin/<branch> exist?
#   UNPUSHED=<n>                     # commits ahead of origin/<branch> (0 when REMOTE_EXISTS=false)
#   BASE=<base branch>
#   BASE_REF=<origin/base|base>      # the ref used for base comparisons (origin/ when present)
#   BEHIND_BASE=<n>                  # commits in BASE_REF not in HEAD (>0 ⇒ rebase first)
#   CONTENT_EMPTY=true|false         # true when commits exist but diff vs base is empty (already on master via prior squash)
#   EXISTING_PR=true|false           # true only when an OPEN PR exists for this head
#   EXISTING_PR_URL=<url>            # present only when EXISTING_PR=true
#   EXISTING_PR_STATE=<state>        # present only when EXISTING_PR=true (always OPEN then)
#   COMMIT_COUNT=<n>                 # commits in BASE_REF..HEAD to summarise
#
#   ===COMMITS (oneline, BASE_REF..HEAD)===
#   <git log --oneline>
#   ===MESSAGES (full, BASE_REF..HEAD)===
#   <git log --format=%B>
#   ===RECENT BASE (style reference)===
#   <git log --oneline -5 BASE_REF>
#
# The skill consumes the verdict to run its stop-gates (unpushed → run /git-push; behind base →
# rebase; existing OPEN PR → report and stop) and drafts the title/body from the commit material.
# MERGED/CLOSED PRs on long-lived wt/* branches do NOT set EXISTING_PR (they are not duplicates).
#
# Exit codes:
#   0  — derivation emitted (whatever the gate verdicts say)
#   1  — not in a git repository, or a required git command failed

usage() {
    echo "Usage: pr-preflight.sh            # derive gh-pr-create Steps 2–5 for the current branch" >&2
    exit 1
}

[[ $# -eq 0 ]] || usage

REPO="$(git rev-parse --show-toplevel 2>/dev/null)" || {
    echo "Error: not inside a git repository." >&2
    exit 1
}
cd "$REPO"

BRANCH="$(git rev-parse --abbrev-ref HEAD)"

# --- Step 2: is the branch pushed? ---
if git rev-parse --verify --quiet "origin/${BRANCH}" >/dev/null; then
    REMOTE_EXISTS="true"
    UNPUSHED="$(git rev-list --count "origin/${BRANCH}..HEAD")"
else
    REMOTE_EXISTS="false"
    UNPUSHED="0"
fi

# --- Step 3: detect the base branch ---
# Worktree branches (wt/*) always target master. Otherwise use the gh default branch, falling
# back to main when gh is missing or the query fails (mirrors the prose default).
if [[ "$BRANCH" == wt/* ]]; then
    BASE="master"
elif command -v gh >/dev/null 2>&1 &&
    BASE="$(gh repo view --json defaultBranchRef --jq '.defaultBranchRef.name' 2>/dev/null)" &&
    [[ -n "$BASE" ]]; then
    :
else
    BASE="main"
fi

# Prefer the remote base ref for comparisons; fall back to a local branch of that name.
if git rev-parse --verify --quiet "origin/${BASE}" >/dev/null; then
    BASE_REF="origin/${BASE}"
elif git rev-parse --verify --quiet "$BASE" >/dev/null; then
    BASE_REF="$BASE"
else
    BASE_REF="origin/${BASE}"
fi

# --- Step 3: rebase-freshness (deterministic replacement for the eyeball check) ---
if git rev-parse --verify --quiet "$BASE_REF" >/dev/null; then
    BEHIND_BASE="$(git rev-list --count "HEAD..${BASE_REF}")"
    COMMIT_COUNT="$(git rev-list --count "${BASE_REF}..HEAD")"
else
    BEHIND_BASE="0"
    COMMIT_COUNT="0"
fi

# Content-empty guard: COMMIT_COUNT>0 but the diff vs base is empty means all patches
# are already on master (squash-merged via a prior PR). Opening a PR would be a no-op.
CONTENT_EMPTY="false"
if [[ "$COMMIT_COUNT" -gt 0 && "$BEHIND_BASE" -eq 0 ]]; then
    # BASE_REF already verified at line 92; 2>/dev/null is safe here
    if [[ -z "$(git diff "${BASE_REF}..HEAD" -- 2>/dev/null | head -c 1)" ]]; then
        CONTENT_EMPTY="true"
    fi
fi

# --- Step 4: existing OPEN PR for this branch? ---
# `gh pr view` (no number) returns the PR associated with the head branch, including
# MERGED/CLOSED history on long-lived worktree branches. Only OPEN is a create-blocker.
EXISTING_PR="false"
EXISTING_PR_URL=""
EXISTING_PR_STATE=""
if command -v gh >/dev/null 2>&1; then
    if pr_json="$(gh pr view --json url,state 2>/dev/null)" && [[ -n "$pr_json" ]]; then
        pr_url="$(printf '%s' "$pr_json" | jq -r '.url // empty')"
        pr_state="$(printf '%s' "$pr_json" | jq -r '.state // empty')"
        if [[ -n "$pr_url" && "$pr_state" == "OPEN" ]]; then
            EXISTING_PR="true"
            EXISTING_PR_URL="$pr_url"
            EXISTING_PR_STATE="$pr_state"
        fi
    fi
fi

# --- Emit the verdict ---
echo "BRANCH=${BRANCH}"
echo "REMOTE_EXISTS=${REMOTE_EXISTS}"
echo "UNPUSHED=${UNPUSHED}"
echo "BASE=${BASE}"
echo "BASE_REF=${BASE_REF}"
echo "BEHIND_BASE=${BEHIND_BASE}"
echo "CONTENT_EMPTY=${CONTENT_EMPTY}"
echo "EXISTING_PR=${EXISTING_PR}"
if [[ "$EXISTING_PR" == "true" ]]; then
    echo "EXISTING_PR_URL=${EXISTING_PR_URL}"
    echo "EXISTING_PR_STATE=${EXISTING_PR_STATE}"
fi
echo "COMMIT_COUNT=${COMMIT_COUNT}"

# --- Step 5: commit material for drafting (the queries; the drafting stays judgment) ---
echo
echo "===COMMITS (oneline, ${BASE_REF}..HEAD)==="
git log --oneline "${BASE_REF}..HEAD" 2>/dev/null || true
echo "===MESSAGES (full, ${BASE_REF}..HEAD)==="
git log --format="%B" "${BASE_REF}..HEAD" 2>/dev/null || true
echo "===RECENT BASE (style reference)==="
git log --oneline -5 "$BASE_REF" 2>/dev/null || true
