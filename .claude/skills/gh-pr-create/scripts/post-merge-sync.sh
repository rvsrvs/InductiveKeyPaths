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
# post-merge-sync.sh — after a PR is squash-merged: squash the PR's commits,
# cherry-pick any newer commits back, rebase onto master, push.
#
# Usage: post-merge-sync.sh [PR_NUMBER]
#
#   PR_NUMBER  optional; if omitted, discovers the most recently merged PR for
#              the current branch via 'gh pr list --state merged'.
#
# Why not resync-worktree-after-squash.sh?
#   resync-worktree-after-squash.sh assumes the caller already knows the PR
#   is merged and the branch is ready. This script adds three capabilities:
#   (1) PR_NUMBER discovery + MERGED state verification via gh pr view,
#   (2) distinguishes N_PR (PR commits) vs N_NEW (post-PR commits) so only
#       the PR's commits are squashed and newer commits are preserved, and
#   (3) emits a machine-readable KEY=value verdict block for the skill gate.
#
# Output (stdout) — KEY=value verdict block:
#   PR_NUMBER=<n>
#   PR_HEAD=<short sha>    last commit that was in the PR
#   N_PR=<n>               PR commits squashed (>1 means a squash was performed)
#   N_NEW=<n>              commits after the PR that were preserved
#   NEW_HEAD=<short sha>   branch tip after sync
#   SYNC=ok
#
# Errors are written to stderr; the script exits non-zero.
#
# Invariant: the branch is rebased onto origin/master and pushed with
# --force-with-lease. The branch ref is NEVER reset to master's SHA directly.

REPO="$(git rev-parse --show-toplevel 2>/dev/null)" || {
    echo "Error: not inside a git repository." >&2; exit 1
}
# cd to main repo root so git operations see .git/ directly (worktree-safe).
cd "$REPO"

BRANCH="$(git rev-parse --abbrev-ref HEAD)"

# Refuse to run on a detached HEAD.
if [[ "$BRANCH" == "HEAD" ]]; then
    echo "Error: HEAD is detached. Check out the branch first." >&2; exit 1
fi

# Refuse to run with uncommitted changes (reset --hard below is destructive).
if ! git diff --quiet || ! git diff --cached --quiet; then
    echo "Error: working tree has uncommitted changes. Stash or commit first." >&2; exit 1
fi

# Save the original tip so any failure can restore the branch to a known state.
ORIG_HEAD="$(git rev-parse HEAD)"

# ── Step 1: fetch ─────────────────────────────────────────────────────────────
git fetch origin

# ── Step 2: discover / verify the PR ─────────────────────────────────────────
if [[ -n "${1:-}" ]]; then
    PR_NUMBER="$1"
else
    # Fetch with mergedAt and sort in jq — gh pr list default is creation order,
    # which gives the wrong PR on long-lived wt/* branches with multiple past PRs.
    PR_NUMBER="$(gh pr list --state merged --head "$BRANCH" --limit 100 \
                   --json number,mergedAt \
                   --jq 'sort_by(.mergedAt) | reverse | .[0].number // empty')"
    if [[ -z "$PR_NUMBER" ]]; then
        echo "Error: no merged PR found for branch '${BRANCH}'." >&2; exit 1
    fi
fi

PR_JSON="$(gh pr view "$PR_NUMBER" --json state,headRefOid,title)"
PR_STATE="$(printf '%s' "$PR_JSON" | jq -r '.state')"
PR_HEAD="$(printf '%s' "$PR_JSON" | jq -r '.headRefOid')"
PR_TITLE="$(printf '%s' "$PR_JSON" | jq -r '.title')"

if [[ "$PR_STATE" != "MERGED" ]]; then
    echo "Error: PR #${PR_NUMBER} state is '${PR_STATE}', not MERGED. Aborting." >&2; exit 1
fi

# Verify PR_HEAD is reachable from the current branch.
if ! git merge-base --is-ancestor "$PR_HEAD" HEAD 2>/dev/null; then
    echo "Error: PR head '${PR_HEAD:0:12}' is not in the branch history." \
         "Cannot determine which commits to squash." >&2; exit 1
fi

# ── Step 3: compute commit counts ────────────────────────────────────────────
# N_PR  = commits in the PR that are NOT yet on origin/master.
#         After fetch, git merge-base origin/master PR_HEAD returns the
#         pre-merge fork point (M0), so N_PR = commits from M0 to PR_HEAD.
# N_NEW = commits added to the branch AFTER PR_HEAD (not part of the PR).
N_PR="$(git rev-list --count "origin/master..${PR_HEAD}")"
N_NEW="$(git rev-list --count "${PR_HEAD}..HEAD")"

if [[ "$N_PR" -eq 0 ]]; then
    echo "Info: PR commits already absent from branch history (origin/master contains them)." >&2
    # Nothing to squash; fall through to rebase and push.
else
    # ── Step 4: squash only the PR's commits ─────────────────────────────────
    # Collect the SHAs of any newer commits (after PR_HEAD) in chronological
    # order before moving HEAD — these will be cherry-picked back afterwards.
    NEW_COMMITS=()
    while IFS= read -r sha; do
        NEW_COMMITS+=("$sha")
    done < <(git rev-list --ancestry-path --reverse "${PR_HEAD}..HEAD")

    # Find the base: the common ancestor of origin/master and PR_HEAD.
    # After a squash-merge this correctly resolves to the pre-merge fork point.
    PR_BASE="$(git merge-base origin/master "$PR_HEAD")"

    # Move branch tip back to the last PR commit (dropping new commits from the
    # branch; their SHAs are saved in NEW_COMMITS for cherry-pick below).
    # On any failure from here forward, restore to ORIG_HEAD.
    restore_on_failure() {
        echo "Error: sync failed. Restoring branch to ${ORIG_HEAD:0:12}." >&2
        git cherry-pick --abort 2>/dev/null || true
        git rebase --abort 2>/dev/null || true
        git reset --hard "$ORIG_HEAD" 2>/dev/null || true
    }
    trap restore_on_failure ERR

    git reset --hard "$PR_HEAD"

    # Collapse all PR commits into one.
    git reset --soft "$PR_BASE"
    git commit -m "$(cat <<EOF
$PR_TITLE

Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
EOF
)"

    # Replay the newer commits on top.
    for sha in "${NEW_COMMITS[@]}"; do
        git cherry-pick "$sha" || {
            git cherry-pick --abort 2>/dev/null || true
            echo "Error: cherry-pick of ${sha:0:12} failed. Restoring branch." >&2
            git reset --hard "$ORIG_HEAD"
            exit 1
        }
    done

    trap - ERR
fi

# ── Step 5: rebase onto origin/master ────────────────────────────────────────
# The squashed PR commit matches the squash-merge on master by patch content;
# git rebase detects and drops it. New commits are replayed on top cleanly.
git rebase origin/master || {
    git rebase --abort 2>/dev/null || true
    echo "Error: rebase onto origin/master failed. Branch restored to pre-rebase state." >&2
    exit 1
}

# ── Step 6: push ─────────────────────────────────────────────────────────────
git push --force-with-lease origin "$BRANCH"

# ── Emit verdict ─────────────────────────────────────────────────────────────
NEW_HEAD="$(git rev-parse --short HEAD)"
echo "PR_NUMBER=${PR_NUMBER}"
echo "PR_HEAD=${PR_HEAD:0:7}"
echo "N_PR=${N_PR}"
echo "N_NEW=${N_NEW}"
echo "NEW_HEAD=${NEW_HEAD}"
echo "SYNC=ok"
