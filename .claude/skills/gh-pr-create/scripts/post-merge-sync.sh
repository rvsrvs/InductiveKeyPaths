#!/opt/homebrew/bin/bash
set -euo pipefail
# post-merge-sync.sh — after a PR is squash-merged: squash the PR's commits,
# cherry-pick any newer commits back, rebase onto master, push.
#
# Usage: post-merge-sync.sh [PR_NUMBER]
#
#   PR_NUMBER  optional; if omitted, discovers the most recently merged PR for
#              the current branch via 'gh pr list --state merged'.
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

# ── Step 1: fetch ─────────────────────────────────────────────────────────────
git fetch origin

# ── Step 2: discover / verify the PR ─────────────────────────────────────────
if [[ -n "${1:-}" ]]; then
    PR_NUMBER="$1"
else
    PR_NUMBER="$(gh pr list --state merged --head "$BRANCH" --limit 1 \
                   --json number --jq '.[0].number // empty')"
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
# N_PR  = commits in the PR that are NOT yet on origin/master
#         (after fetch, origin/master has the squash; these are the originals)
# N_NEW = commits added to the branch AFTER the PR head (not part of the PR)
N_PR="$(git rev-list --count "origin/master..${PR_HEAD}")"
N_NEW="$(git rev-list --count "${PR_HEAD}..HEAD")"

if [[ "$N_PR" -eq 0 ]]; then
    echo "Info: PR commits already absent from branch history (origin/master contains them)." >&2
    # Nothing to squash; just rebase and push.
else
    # ── Step 4: squash only the PR's commits ─────────────────────────────────
    # Collect the SHAs of any newer commits (after PR_HEAD) in chronological order.
    NEW_COMMITS=()
    while IFS= read -r sha; do
        NEW_COMMITS+=("$sha")
    done < <(git rev-list --ancestry-path --reverse "${PR_HEAD}..HEAD")

    # Find the base: the point the PR diverged from master.
    PR_BASE="$(git merge-base origin/master "$PR_HEAD")"

    # Move branch tip back to the last PR commit (dropping new commits from the
    # branch; their SHAs are saved in NEW_COMMITS for cherry-pick below).
    git reset --hard "$PR_HEAD"

    # Collapse all PR commits into one.
    git reset --soft "$PR_BASE"
    git commit -m "$PR_TITLE"

    # Replay the newer commits on top.
    for sha in "${NEW_COMMITS[@]}"; do
        git cherry-pick "$sha"
    done
fi

# ── Step 5: rebase onto origin/master ────────────────────────────────────────
# The squashed PR commit matches the squash-merge on master by patch content;
# git rebase detects and drops it. New commits are replayed on top cleanly.
git rebase origin/master

# ── Step 6: push ─────────────────────────────────────────────────────────────
git push --force-with-lease origin "$BRANCH"

# ── Emit verdict ─────────────────────────────────────────────────────────────
NEW_HEAD="$(git rev-parse --short HEAD)"
echo "PR_NUMBER=${PR_NUMBER}"
echo "PR_HEAD=${PR_HEAD:0:12}"
echo "N_PR=${N_PR}"
echo "N_NEW=${N_NEW}"
echo "NEW_HEAD=${NEW_HEAD}"
echo "SYNC=ok"
