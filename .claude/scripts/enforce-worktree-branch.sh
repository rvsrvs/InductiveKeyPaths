#!/usr/bin/env bash
# when: the mandatory FIRST action of any work in a .worktrees/* tree — run --preflight (add
#   --rebase to also rebase onto origin/master) to prove the tree is on its assigned branch
#   before reading, editing, building, or committing; also the lefthook post-checkout guard.
# usage: enforce-worktree-branch.sh --preflight [--rebase]   (no args → preflight; hook mode takes git's checkout args)
# portability: any
# approved: yes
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
#   Add --rebase to ALSO rebase the worktree branch onto origin/master as part of the
#   start-of-work preflight (start-of-work entry points only — NEVER at commit time,
#   where the tree is intentionally dirty):
#       enforce-worktree-branch.sh --preflight --rebase
#   Requires a clean tree. On a dirty tree, a failed `git fetch`, or a rebase conflict it
#   aborts the rebase (restoring the tree) and halts with exit 1 — stop and await
#   instructions. This guarantees every work session starts from the latest master.
#
# In BOTH modes, when a linked worktree has drifted off its assigned branch: auto-revert
# if the tree is clean, or halt without mutating if there are uncommitted changes.
# Exit status: 0 = on the assigned branch (safe to proceed); non-zero = drifted (the
# caller must HALT and report, then re-run until it reports clean).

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
MODE="hook"
REBASE=0
for arg in "$@"; do
    case "$arg" in
        --preflight) MODE="preflight" ;;
        --rebase)    MODE="preflight"; REBASE=1 ;;   # --rebase implies preflight
    esac
done
[[ $# -eq 0 ]] && MODE="preflight"

if [[ "$MODE" == "hook" ]]; then
    # Hook mode: git/lefthook passes <prev> <new> <1|0>. Only branch checkouts matter.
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
        slot1)   EXPECTED="wt/slot1"   ;;
        slot2)   EXPECTED="wt/slot2"   ;;
        slot3)   EXPECTED="wt/slot3"   ;;
        slot4)   EXPECTED="wt/slot4"   ;;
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
if [[ "$CURRENT" != "$EXPECTED" ]]; then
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
fi

# On the assigned branch. Optionally rebase onto latest master before work begins.
if [[ "$MODE" == "preflight" && "$REBASE" == "1" ]]; then
    if [[ -n "$(git status --porcelain)" ]]; then
        echo "❌ HALT: $NAME has uncommitted changes — cannot rebase onto master." >&2
        echo "   Commit or stash, then re-run. Stop and await instructions." >&2
        exit 1
    fi
    if ! git fetch origin --quiet; then
        echo "❌ HALT: 'git fetch origin' failed — cannot rebase $NAME onto master." >&2
        echo "   Stop and await instructions." >&2
        exit 1
    fi
    if git rebase origin/master; then
        echo "✅ $NAME verified on '$EXPECTED' and rebased onto origin/master. Safe to proceed."
        exit 0
    fi
    # Capture the conflicting paths BEFORE aborting so the caller sees *why* the rebase
    # failed — a parallel merge to master editing the same file (CHANGELOG.md is the usual
    # culprit; see .gitattributes merge=union) surfaces here instead of as a confusing
    # "phase not committed" symptom downstream (bug a1fb24c).
    CONFLICTS=$(git diff --name-only --diff-filter=U 2>/dev/null | sort -u || true)
    git rebase --abort 2>/dev/null || true
    echo "❌ HALT: rebasing $NAME onto origin/master hit conflicts (aborted; tree restored)." >&2
    if [[ -n "$CONFLICTS" ]]; then
        echo "   Conflicting files:" >&2
        while IFS= read -r f; do echo "     - $f" >&2; done <<< "$CONFLICTS"
    fi
    echo "   Stop and await instructions." >&2
    exit 1
fi

[[ "$MODE" == "preflight" ]] && echo "✅ $NAME is on its assigned branch '$EXPECTED'. Safe to proceed."
exit 0
