#!/usr/bin/env bash
# post-checkout hook: keeps each working tree locked to its assigned branch, so a
# directory's name always means what it is for. The primary clone is pinned to
# master; each linked worktree is pinned by its directory name.
# Args: $1=prev-HEAD $2=new-HEAD $3=1(branch-checkout)|0(file-checkout)

IS_BRANCH="$3"
[[ "$IS_BRANCH" != "1" ]] && exit 0

# Never interfere with git-driven multi-step operations. rebase / pull --rebase /
# merge / cherry-pick / revert / am / bisect move HEAD transiently and run their
# own checkouts; reacting here would corrupt them (e.g. "cannot rebase: index
# contains uncommitted changes"). Let them finish — enforcement resumes on the
# next direct checkout.
GIT_DIR=$(git rev-parse --git-dir)
for marker in rebase-merge rebase-apply MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD BISECT_LOG; do
    [[ -e "$GIT_DIR/$marker" ]] && exit 0
done

REPO=$(git rev-parse --show-toplevel)
if [[ "$GIT_DIR" == "$(git rev-parse --git-common-dir)" ]]; then
    # Primary clone (git dir == common dir) — must never drift off master.
    EXPECTED="master"
    NAME="$(basename "$REPO") (primary clone)"
else
    # Linked worktree — pinned by directory name.
    case "$(basename "$REPO")" in
        claude)  EXPECTED="wt/claude"  ;;
        wiki)    EXPECTED="wt/wiki"    ;;
        docc)    EXPECTED="wt/docc"    ;;
        vision)  EXPECTED="wt/vision"  ;;
        scratch) EXPECTED="wt/scratch" ;;
        *)       exit 0 ;;
    esac
    NAME=".worktrees/$(basename "$REPO")"
fi

CURRENT=$(git branch --show-current)
[[ "$CURRENT" == "$EXPECTED" ]] && exit 0

# A genuine direct branch switch drifted this working tree off its assigned
# branch. Only auto-revert when the tree is clean; otherwise warn and stop
# without mutating, so uncommitted work is never clobbered.
if [[ -n "$(git status --porcelain)" ]]; then
    echo "❌ $NAME is locked to '$EXPECTED' but is on '$CURRENT' with uncommitted changes." >&2
    echo "   Refusing to auto-revert. Commit or stash, then: git checkout $EXPECTED" >&2
    exit 1
fi

echo "❌ $NAME is locked to '$EXPECTED' — reverting checkout." >&2
git checkout "$EXPECTED" 2>/dev/null
exit 1
