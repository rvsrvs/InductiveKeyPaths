#!/usr/bin/env bash
# Keeps each working tree locked to its assigned branch, so a directory's name always
# means what it is for. The primary clone is pinned to master; each linked worktree is
# pinned by its directory name.
#
# TWO MODES:
#
#   Hook mode (post-checkout) — invoked by lefthook with git's checkout args:
#       enforce-worktree-branch.sh <prev-HEAD> <new-HEAD> <1|0>
#   Reacts only to branch checkouts ($3==1). This is the reactive enforcement path.
#
#   Preflight mode — invoked manually as the FIRST action of ANY work in a worktree
#   (a plan, a phase, or ad-hoc changes), BEFORE reading, editing, building, or
#   committing:
#       enforce-worktree-branch.sh --preflight
#   The hook only fires on a `git checkout`, so it cannot catch a tree a previous
#   session already left detached or on the wrong branch. Preflight closes that gap.
#   In the primary clone the gate does not apply (reports N/A, exits 0), because the
#   primary clone may legitimately sit on a feature branch for normal PR work.
#
# In BOTH modes, when a linked worktree has drifted off its assigned branch: auto-revert
# if the tree is clean, or halt without mutating if there are uncommitted changes.
# Exit status: 0 = on the assigned branch (safe to proceed); non-zero = drifted (the
# caller must HALT and report, then re-run until it reports clean).

MODE="hook"
if [[ "${1:-}" == "--preflight" || $# -eq 0 ]]; then
    MODE="preflight"
else
    # Hook mode: only branch checkouts matter; ignore file checkouts.
    [[ "${3:-}" != "1" ]] && exit 0
fi

# Never interfere with git-driven multi-step operations. rebase / pull --rebase /
# merge / cherry-pick / revert / am / bisect move HEAD transiently and run their own
# checkouts; reacting here would corrupt them. Let them finish — enforcement resumes on
# the next direct checkout or preflight.
GIT_DIR_RAW=$(git rev-parse --git-dir)
for marker in rebase-merge rebase-apply MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD BISECT_LOG; do
    [[ -e "$GIT_DIR_RAW/$marker" ]] && exit 0
done

REPO=$(git rev-parse --show-toplevel)
GIT_DIR=$(cd "$GIT_DIR_RAW" && pwd -P)
GIT_COMMON=$(cd "$(git rev-parse --git-common-dir)" && pwd -P)

if [[ "$GIT_DIR" == "$GIT_COMMON" ]]; then
    # Primary clone (git dir == common dir).
    if [[ "$MODE" == "preflight" ]]; then
        echo "ℹ️  Primary clone (not a linked worktree) — branch-discipline gate N/A. Proceed."
        exit 0
    fi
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
        *)
            if [[ "$MODE" == "preflight" ]]; then
                echo "❌ HALT: '$(basename "$REPO")' is a linked worktree with no assigned branch in the map." >&2
                echo "   Cannot verify branch discipline. Stop and confirm with the user before any work." >&2
                exit 1
            fi
            exit 0 ;;
    esac
    NAME=".worktrees/$(basename "$REPO")"
fi

CURRENT=$(git branch --show-current)
if [[ "$CURRENT" == "$EXPECTED" ]]; then
    [[ "$MODE" == "preflight" ]] && echo "✅ $NAME is on its assigned branch '$EXPECTED'. Safe to proceed."
    exit 0
fi

# Drifted off the assigned branch. Only auto-revert when the tree is clean; otherwise
# warn and stop without mutating, so uncommitted work is never clobbered.
if [[ -n "$(git status --porcelain)" ]]; then
    echo "❌ $NAME is locked to '$EXPECTED' but is on '${CURRENT:-DETACHED HEAD}' with uncommitted changes." >&2
    echo "   Refusing to auto-revert. Commit or stash, then: git checkout $EXPECTED" >&2
    exit 1
fi

echo "❌ $NAME is locked to '$EXPECTED' — reverting checkout." >&2
git checkout "$EXPECTED" 2>/dev/null
exit 1
