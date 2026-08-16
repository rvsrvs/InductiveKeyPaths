#!/usr/bin/env bash
# when: a bug must be commented and closed as one unit and the close must be PROVEN to have
#   taken effect — the sequence the issue-fix workflow used to hand an agent as prose (comment,
#   then close, then verify through the refs path, then retry once).
# usage: issue-close.sh --id <id> [--comment <text> | --comment-stdin] [--no-retry]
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
# issue-close.sh — comment, close, verify, retry once (A5).
#
# WHAT IT REPLACES. issue-fix.js spent four agent calls on this, twice over (once on the
# close-stale path and once on the fixed path): "run these two commands in sequence, the
# one-mutation-per-call rule requires separate calls", "wait for each to succeed", "run
# plan-bug-enumerate.sh … | grep -c '^<id>' and return closed:true if the output is 1", and "the
# previous --close did not take effect, run it again". Sequencing, a grep, a count and a retry —
# mechanism end to end, and eight model turns per closed bug to perform it.
#
# WHY THE VERIFY EXISTS AT ALL. `git bug ls` reads a bleve index that is stale under git-bug
# 0.10.1, so a close can appear to have happened and not have. The refs path
# (plan-bug-enumerate.sh) is authoritative, and this script trusts nothing else.
#
# The comment is optional: a bug can be closed without one. When it is given, it is added FIRST,
# so a close that fails still leaves the rationale on the bug.
#
# Output — one JSON object:
#   { "id": …, "commented": true|false, "closed": true|false, "attempts": n }
#
# `closed` is the verified state, not the exit status of `git bug`. Exit is 0 whenever the object
# could be printed — a bug that would not close is a fact for the caller to act on, not a crash.
#
# Exit codes:
#   0 — object printed
#   1 — bad arguments, or the comment step failed

ID=""
COMMENT=""
COMMENT_STDIN=false
RETRY=true

while [[ $# -gt 0 ]]; do
    case "$1" in
        --id)
            ID="${2:?--id requires a value}"
            shift 2
            ;;
        --comment)
            COMMENT="${2:?--comment requires a value}"
            shift 2
            ;;
        --comment-stdin)
            COMMENT_STDIN=true
            shift
            ;;
        --no-retry)
            RETRY=false
            shift
            ;;
        *)
            echo "issue-close: unknown argument: $1" >&2
            exit 1
            ;;
    esac
done

[[ -n "$ID" ]] || {
    echo "issue-close: --id is required" >&2
    exit 1
}
command -v yq >/dev/null 2>&1 || {
    echo "issue-close: yq is not installed (brew install yq)" >&2
    exit 1
}

if [[ "$COMMENT_STDIN" == true ]]; then
    [[ -z "$COMMENT" ]] || {
        echo "issue-close: --comment-stdin is mutually exclusive with --comment" >&2
        exit 1
    }
    COMMENT="$(cat)"
fi

# Is this bug in the closed set, per the refs path? Never `git bug ls`.
is_closed() {
    harness exec plan-bug-enumerate.sh --kind bug --status closed 2>/dev/null |
        grep -qE "^${ID}" && return 0
    return 1
}

commented=false
if [[ -n "${COMMENT//[[:space:]]/}" ]]; then
    printf '%s' "$COMMENT" | harness exec issue-review.sh --id "$ID" --comment-stdin >/dev/null
    commented=true
fi

attempts=0
closed=false
while :; do
    attempts=$((attempts + 1))
    harness exec issue-review.sh --id "$ID" --close >/dev/null 2>&1 || true
    if is_closed; then
        closed=true
        break
    fi
    [[ "$RETRY" == true && "$attempts" -lt 2 ]] || break
done

IC_ID="$ID" IC_COMMENTED="$commented" IC_CLOSED="$closed" IC_ATTEMPTS="$attempts" \
    yq -n -o=json \
    '.id = strenv(IC_ID)
     | .commented = (strenv(IC_COMMENTED) == "true")
     | .closed = (strenv(IC_CLOSED) == "true")
     | .attempts = (strenv(IC_ATTEMPTS) | tonumber)'
