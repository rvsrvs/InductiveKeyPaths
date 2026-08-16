#!/usr/bin/env bash
# when: a worktree branch's PR was squash-merged and a plain rebase onto origin/master conflicts
#   on the intermediate commits — use this to safely realign the branch onto the squashed base
#   (force-with-lease only when fully contained), instead of hand-resolving the replay conflicts.
# usage: resync-worktree-after-squash.sh [--remote origin] [--base master]
# portability: any
# approved: yes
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
# resync-worktree-after-squash.sh — realign a worktree branch onto origin/master
# after its PR has been squash-merged.
#
# THE PROBLEM this solves:
#   `gh pr merge --squash` folds a branch's N commits into ONE new commit on master.
#   That squash commit is NOT an ancestor of the branch's originals, so a plain
#   `git rebase origin/master` replays the N commits one-by-one and conflicts on the
#   intermediate states (e.g. commit A adds a row, commit B marks it done — each
#   collides with master's already-combined result). enforce-worktree-branch.sh
#   --rebase hits exactly this and aborts.
#
# THE FIX (the "squash the worktree first" recipe):
#   Squash the branch's own commits (merge-base..HEAD) into a single commit BEFORE
#   rebasing. That one commit's net patch equals the squash's net change, so the
#   3-way rebase applies it as already-present (empty) and drops it, landing the
#   branch exactly on origin/master. Then force-push the realigned branch.
#
# SAFETY:
#   * Refuses to act on the base branch itself (never force-pushes master/main).
#   * Requires a clean tree.
#   * Only force-pushes when the branch is FULLY CONTAINED in the squashed base
#     (after squash+rebase, HEAD == origin/base). If the branch still carries
#     unique content, the original tip is restored and the script halts — no data
#     is discarded and no surprise commit is force-pushed.
#   * Uses --force-with-lease so a concurrent remote update aborts the push.
#
# Usage:
#   resync-worktree-after-squash.sh [--remote origin] [--base master]
#
# Exit codes:
#   0  — branch realigned and force-pushed (or already in sync / not applicable)
#   1  — halted: dirty tree, detached HEAD, fetch failure, rebase conflict, or the
#        branch carries commits not contained in the squashed base

REMOTE="origin"
BASE="master"
while [[ $# -gt 0 ]]; do
    case "$1" in
        --remote)
            REMOTE="$2"
            shift 2
            ;;
        --base)
            BASE="$2"
            shift 2
            ;;
        *)
            echo "resync: unknown argument '$1'" >&2
            exit 1
            ;;
    esac
done

REPO="$(git rev-parse --show-toplevel)"
cd "$REPO"

CURRENT="$(git branch --show-current)"
if [[ -z "$CURRENT" ]]; then
    echo "❌ HALT: detached HEAD — cannot resync. Check out the worktree branch first." >&2
    exit 1
fi

# Never force-push the base branch. On the base branch there is nothing to resync
# (the primary clone fast-forwards master directly), so this is a no-op, not an error.
if [[ "$CURRENT" == "$BASE" || "$CURRENT" == "main" || "$CURRENT" == "master" ]]; then
    echo "ℹ️  On base branch '$CURRENT' — resync N/A (fast-forward the base directly instead)."
    exit 0
fi

if [[ -n "$(git status --porcelain)" ]]; then
    echo "❌ HALT: '$CURRENT' has uncommitted changes — commit or stash, then re-run." >&2
    exit 1
fi

if ! git fetch "$REMOTE" --quiet; then
    echo "❌ HALT: 'git fetch $REMOTE' failed — cannot resync '$CURRENT'." >&2
    exit 1
fi

UPSTREAM="$REMOTE/$BASE"
ORIG="$(git rev-parse HEAD)"
UP="$(git rev-parse "$UPSTREAM")"

if [[ "$ORIG" == "$UP" ]]; then
    echo "✅ '$CURRENT' is already in sync with $UPSTREAM ($(git rev-parse --short "$UP")). Nothing to do."
    exit 0
fi

MB="$(git merge-base HEAD "$UPSTREAM")"

if [[ "$MB" == "$ORIG" ]]; then
    # No unique commits on the branch — it is strictly behind. Align to upstream.
    git reset --hard "$UPSTREAM" >/dev/null
else
    # Squash the branch's own commits into one, so the rebase applies a single net
    # patch that the squash already contains.
    git reset --soft "$MB"
    git commit --no-verify -q -m "resync: squash '$CURRENT' onto $BASE"
    if ! git rebase "$UPSTREAM" >/dev/null 2>&1; then
        git rebase --abort 2>/dev/null || true
        git reset --hard "$ORIG" >/dev/null
        echo "❌ HALT: rebasing squashed '$CURRENT' onto $UPSTREAM hit conflicts (restored to ${ORIG:0:7})." >&2
        exit 1
    fi
fi

# Full-containment guard: after squash+rebase the branch must land exactly on the
# squashed base. If a real commit remains, the branch had content not in the merge —
# restore and halt rather than force-push a surprise.
if [[ "$(git rev-parse HEAD)" != "$UP" ]]; then
    git reset --hard "$ORIG" >/dev/null
    echo "❌ HALT: '$CURRENT' carries commits not contained in $UPSTREAM after squash+rebase." >&2
    echo "   Restored to ${ORIG:0:7}. Resolve manually — this is not a plain post-merge resync." >&2
    exit 1
fi

git push --force-with-lease "$REMOTE" "$CURRENT"
echo "✅ Resynced '$CURRENT' onto $UPSTREAM ($(git rev-parse --short "$UP")) and force-pushed."
exit 0
