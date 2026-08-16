#!/usr/bin/env bash
# when: you need to show, annotate, label, or close a specific bug in the git-bug store.
# usage: issue-review.sh --id <id>
#        issue-review.sh --id <id> --label-add <label>...
#        issue-review.sh --id <id> --label-rm  <label>...
#        issue-review.sh --id <id> --close
#        issue-review.sh --id <id> --comment <text>
# approved: yes
#
# Show or mutate a single git-bug entry (Decision D7, Plan
# 2026-08-03-git-bug-import-batching-and-issue-skill-foundation).
#
# One-mutation-per-call: --close is mutually exclusive with --label-add,
# --label-rm, and --comment. Each mutation is an independent agent decision;
# batching multiple ops per call would require a DSL and adds surface area
# without solving a real problem.
#
# All mutations run under with_gitbug_lock. The show path (no mutation flags)
# uses a single locked read.
#
# After --close, verify via plan-bug-enumerate.sh (refs path), NOT git bug ls
# (the bleve index may be stale under git-bug 0.10.1).
#
# git bug bug label rm syntax verified against 0.10.1:
#   git bug bug label rm [BUG_ID] LABEL... [flags]
# (from `git bug bug label rm --help`)
#
# Exit: 0 on success; 1 on bad arguments or a failed git-bug step.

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

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# The lock helper is `core`'s since B7, so it is reached by name (B10), memoized per process
# tree so a chain of scripts resolves it once.
LOCK_LIB="${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK

die() {
    echo "Error: $1" >&2
    exit 1
}

# Source the shared store-lock library (with_store_lock / with_gitbug_lock).
[[ -f "$LOCK_LIB" ]] || die "gitbug-store-lock.sh not found at '$LOCK_LIB'"
# shellcheck source-path=SCRIPTDIR source=../../../scripts/lib/gitbug-store-lock.sh
# shellcheck disable=SC1091
source "$LOCK_LIB"

# Parse arguments ------------------------------------------------------------
ID=""
LABELS_ADD=()
LABELS_RM=()
CLOSE=false
COMMENT=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --id)
            ID="${2:?}"
            shift 2
            ;;
        --label-add)
            LABELS_ADD+=("${2:?}")
            shift 2
            ;;
        --label-rm)
            LABELS_RM+=("${2:?}")
            shift 2
            ;;
        --close)
            CLOSE=true
            shift
            ;;
        --comment)
            COMMENT="${2:?}"
            shift 2
            ;;
        -h | --help)
            sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *)
            die "unknown argument: $1"
            ;;
    esac
done

[[ -n "$ID" ]] || die "--id is required"

# Mutual-exclusion enforcement (Decision D7) ---------------------------------
# --close must not be combined with any mutation flag.
if [[ "$CLOSE" == true ]]; then
    [[ ${#LABELS_ADD[@]} -eq 0 ]] ||
        die "--close is mutually exclusive with --label-add"
    [[ ${#LABELS_RM[@]} -eq 0 ]] ||
        die "--close is mutually exclusive with --label-rm"
    [[ -z "$COMMENT" ]] ||
        die "--close is mutually exclusive with --comment"
fi

# Dispatch -------------------------------------------------------------------
# show (no mutation flags)
if [[ "$CLOSE" == false && ${#LABELS_ADD[@]} -eq 0 && ${#LABELS_RM[@]} -eq 0 && -z "$COMMENT" ]]; then
    with_store_lock git bug bug show "$ID"
    exit 0
fi

# --label-add
if [[ ${#LABELS_ADD[@]} -gt 0 ]]; then
    with_gitbug_lock git bug bug label new "$ID" "${LABELS_ADD[@]}"
    exit 0
fi

# --label-rm
if [[ ${#LABELS_RM[@]} -gt 0 ]]; then
    with_gitbug_lock git bug bug label rm "$ID" "${LABELS_RM[@]}"
    exit 0
fi

# --comment
if [[ -n "$COMMENT" ]]; then
    with_gitbug_lock git bug bug comment new "$ID" --message "$COMMENT"
    exit 0
fi

# --close
if [[ "$CLOSE" == true ]]; then
    with_gitbug_lock git bug bug status close "$ID"
    exit 0
fi
