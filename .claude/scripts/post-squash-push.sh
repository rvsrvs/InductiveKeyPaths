#!/usr/bin/env bash
# when: a wt/* branch was squash-committed by plan-land-prep and the remote tracking ref
#   still carries pre-squash phase commits — the rebase in git-push Step 6 would conflict
#   on those stale commits; use this to detect the post-squash state and push
#   --force-with-lease instead of attempting the rebase.
# usage: post-squash-push.sh [--detect-only]
#   --detect-only  emit SQUASH_PUSH=true|false and exit without pushing
#   default        detect; if SQUASH_PUSH=true push and emit PUSH_STATUS=ok
# note: when called standalone (not from git-push), run 'git fetch origin' first — the
#   divergence check reads the remote tracking ref which may be stale without a fetch.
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

BRANCH=$(git rev-parse --abbrev-ref HEAD)
DETECT_ONLY=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --detect-only)
            DETECT_ONLY=true
            shift
            ;;
        *)
            printf 'post-squash-push: unknown argument: %s\n' "$1" >&2
            exit 1
            ;;
    esac
done

# Only applies to wt/* branches
if [[ ! "$BRANCH" =~ ^wt/ ]]; then
    echo "SQUASH_PUSH=false"
    echo "REASON=not a wt/* branch"
    exit 0
fi

# Remote tracking ref must exist
if ! git ls-remote --exit-code --heads origin "$BRANCH" >/dev/null 2>&1; then
    echo "SQUASH_PUSH=false"
    echo "REASON=no remote tracking ref"
    exit 0
fi

# Compute divergence vs remote tracking ref
COUNTS=$(git rev-list --left-right --count "HEAD...origin/${BRANCH}")
AHEAD=$(echo "$COUNTS" | awk '{print $1}')
BEHIND=$(echo "$COUNTS" | awk '{print $2}')

if [[ "$BEHIND" -eq 0 ]]; then
    echo "SQUASH_PUSH=false"
    echo "REASON=remote is not ahead (no squash divergence)"
    exit 0
fi

if [[ "$AHEAD" -eq 0 ]]; then
    echo "SQUASH_PUSH=false"
    echo "REASON=no local commits to push"
    exit 0
fi

# Local HEAD must be a land-prep squash commit (canonical subject: "Plan … · Phase … — land X.Y.Z")
HEAD_SUBJECT=$(git log -1 --format="%s" HEAD)
if [[ ! "$HEAD_SUBJECT" =~ ^Plan\ .+·\ Phase\ .+—\ land\ [0-9] ]]; then
    echo "SQUASH_PUSH=false"
    echo "REASON=HEAD subject does not match land-prep squash pattern"
    exit 0
fi

echo "SQUASH_PUSH=true"
echo "AHEAD=${AHEAD}"
echo "BEHIND=${BEHIND}"

if [[ "$DETECT_ONLY" == true ]]; then
    exit 0
fi

git push --force-with-lease origin "$BRANCH"
echo "PUSH_STATUS=ok"
