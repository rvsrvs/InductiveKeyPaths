#!/opt/homebrew/bin/bash
# when: a wt/* branch tip is wrong after a messy rebase/squash (mislabeled commits,
#   lost cherry-picks, ahead/behind noise) and you must realign onto origin/master
#   then re-apply known good commits from reflog SHAs — not a plain rebase.
# usage: recover-worktree-branch.sh [--base master] [--remote origin]
#          [--cherry-pick <sha>]… [--reflog-grep <pattern>] [--dry-run]
#          [--push-force-with-lease]
# approved: yes
# recover-worktree-branch.sh — reset wt/* onto origin/<base> and cherry-pick commits.
#
# THE PROBLEM (session 0.3.25 land-prep-gates recovery):
#   After a botched interactive/squash rebase, HEAD can sit on a mislabeled commit
#   (e.g. "INDEX fill …") while the real work still exists as an orphaned SHA in
#   the reflog. Plain rebase onto master does not restore that work cleanly.
#
# THE FIX:
#   1. Require clean tree + branch is wt/* (never master/main).
#   2. fetch origin/<base>
#   3. git reset --hard origin/<base>
#   4. cherry-pick each --cherry-pick SHA (and/or the newest reflog commit matching
#      --reflog-grep)
#   5. Optionally --push-force-with-lease (only for wt/*; never base).
#
# SAFETY:
#   * Refuses detached HEAD and base branch names.
#   * Refuses dirty tree.
#   * Does not force-push unless --push-force-with-lease is passed.
#   * --dry-run prints the plan and exits 0 without mutating.
set -euo pipefail

REMOTE="origin"
BASE="master"
DRY_RUN=false
DO_PUSH=false
CHERRY_PICKS=()
REFLOG_GREP=""

usage() {
    echo "Usage: recover-worktree-branch.sh [--base master] [--remote origin]" >&2
    echo "         [--cherry-pick <sha>]… [--reflog-grep <pattern>] [--dry-run]" >&2
    echo "         [--push-force-with-lease]" >&2
    exit 2
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --base)
            BASE="${2:-}"
            shift 2
            ;;
        --remote)
            REMOTE="${2:-}"
            shift 2
            ;;
        --cherry-pick)
            [[ -n "${2:-}" ]] || usage
            CHERRY_PICKS+=("$2")
            shift 2
            ;;
        --reflog-grep)
            REFLOG_GREP="${2:-}"
            shift 2
            ;;
        --dry-run)
            DRY_RUN=true
            shift
            ;;
        --push-force-with-lease)
            DO_PUSH=true
            shift
            ;;
        -h | --help)
            usage
            ;;
        *)
            echo "Unknown arg: $1" >&2
            usage
            ;;
    esac
done

REPO="$(git rev-parse --show-toplevel 2>/dev/null)" || {
    echo "Error: not inside a git repository" >&2
    exit 1
}
cd "$REPO"

BRANCH="$(git rev-parse --abbrev-ref HEAD)"
if [[ "$BRANCH" == "HEAD" ]]; then
    echo "Error: detached HEAD — checkout a wt/* branch first" >&2
    exit 1
fi
if [[ "$BRANCH" == "master" || "$BRANCH" == "main" || "$BRANCH" == "$BASE" ]]; then
    echo "Error: refusing to recover base branch '$BRANCH' (never rewrite master/main)" >&2
    exit 1
fi
if [[ "$BRANCH" != wt/* ]]; then
    echo "Error: recover-worktree-branch is only for wt/* worktree branches (got '$BRANCH')" >&2
    exit 1
fi

if [[ -n "$(git status --porcelain)" ]]; then
    echo "Error: working tree is dirty — commit or stash first" >&2
    git status --short >&2
    exit 1
fi

# Resolve cherry-picks from reflog if requested.
if [[ -n "$REFLOG_GREP" ]]; then
    # Newest matching first-parent reflog commit SHA.
    sha="$(
        git reflog --format='%H %gs' |
            grep -F "$REFLOG_GREP" |
            head -n1 |
            awk '{print $1}'
    )" || true
    if [[ -z "$sha" ]]; then
        echo "Error: no reflog entry matching '$REFLOG_GREP'" >&2
        exit 1
    fi
    CHERRY_PICKS+=("$sha")
    echo "REFLOG_MATCH=$sha"
fi

if [[ ${#CHERRY_PICKS[@]} -eq 0 ]]; then
    echo "Error: provide at least one --cherry-pick <sha> or --reflog-grep <pattern>" >&2
    exit 2
fi

# Validate SHAs exist.
for sha in "${CHERRY_PICKS[@]}"; do
    git cat-file -e "${sha}^{commit}" 2>/dev/null || {
        echo "Error: not a commit: $sha" >&2
        exit 1
    }
done

echo "BRANCH=$BRANCH"
echo "BASE=${REMOTE}/${BASE}"
echo "CHERRY_PICKS=${CHERRY_PICKS[*]}"
echo "PUSH_FORCE_WITH_LEASE=$DO_PUSH"

if $DRY_RUN; then
    echo "DRY_RUN=true"
    echo "PLAN=fetch ${REMOTE}/${BASE}; reset --hard; cherry-pick ${CHERRY_PICKS[*]}"
    $DO_PUSH && echo "PLAN_PUSH=git push --force-with-lease ${REMOTE} ${BRANCH}"
    exit 0
fi

git fetch --quiet "$REMOTE" "$BASE"
base_ref="${REMOTE}/${BASE}"
git rev-parse --verify --quiet "$base_ref" >/dev/null || {
    echo "Error: missing $base_ref after fetch" >&2
    exit 1
}

git reset --hard "$base_ref"
echo "RESET_TO=$(git rev-parse --short HEAD)"

for sha in "${CHERRY_PICKS[@]}"; do
    echo "CHERRY_PICK=$sha"
    if ! git cherry-pick "$sha"; then
        echo "Error: cherry-pick $sha failed — resolve conflicts, then continue manually" >&2
        exit 1
    fi
done

echo "HEAD=$(git rev-parse HEAD)"
echo "HEAD_SUBJECT=$(git log -1 --format=%s)"

if $DO_PUSH; then
    git push --force-with-lease "$REMOTE" "$BRANCH"
    echo "PUSHED=${BRANCH}@$(git rev-parse --short HEAD)"
else
    echo "PUSHED=false"
    echo "HINT=git push --force-with-lease ${REMOTE} ${BRANCH}   # after review; wt/* only"
fi

echo "STATUS=recovered"
exit 0
