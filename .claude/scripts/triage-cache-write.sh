#!/usr/bin/env bash
# when: you need to persist a triage priority decision to the JSONL write-through
#   cache after plan-bug-set-priority.sh writes the canonical git-bug label — called
#   by issue-triage.js after each successful label write.
# usage: triage-cache-write.sh <bug-id> <priority> [<title>]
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
# triage-cache-write.sh — write one JSONL line to the triage write-through cache.
#
# Writes or updates the cache entry for <bug-id> with the given priority (P0–P3).
# The canonical store is git-bug priority:P* labels; this cache is advisory and can
# be deleted without data loss (triage-cache-read.sh falls back to git-bug on miss).
#
# Concurrency: uses flock on .claude/triage-cache.lock to serialize writers.
#
# Exits:
#   0 — cache line written.
#   1 — usage error or invalid priority.

REPO="$(git rev-parse --show-toplevel)"
CACHE_FILE="$REPO/.claude/triage-cache.jsonl"
LOCK_FILE="$REPO/.claude/triage-cache.lock"

die() {
    echo "Error: $1" >&2
    exit 1
}

usage_and_exit() {
    sed -n '2,4p' "$0" | sed 's/^# \{0,1\}//'
    exit 1
}

[[ $# -ge 2 ]] || usage_and_exit

BUG_ID="${1:-}"
PRIORITY="${2:-}"
TITLE="${3:-}"

[[ -n "$BUG_ID" ]] || die "bug ID is required as the first argument"
[[ -n "$PRIORITY" ]] || die "priority is required as the second argument"
[[ "$PRIORITY" =~ ^P[0-3]$ ]] || die "priority must be P0-P3, got: $PRIORITY"

DECIDED_AT="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"

mkdir -p "$(dirname "$CACHE_FILE")"

(
    flock -x 200
    # Remove any existing entry for this bug ID so the new one is the only record.
    if [[ -f "$CACHE_FILE" ]]; then
        TMP="$(mktemp)"
        jq -c --arg id "$BUG_ID" 'select(.id != $id)' "$CACHE_FILE" >"$TMP"
        mv "$TMP" "$CACHE_FILE"
    fi
    # Append the updated entry; jq -Rs . safely JSON-encodes the title string.
    printf '{"id":"%s","priority":"%s","title":%s,"decided_at":"%s"}\n' \
        "$BUG_ID" "$PRIORITY" "$(printf '%s' "$TITLE" | jq -Rs .)" "$DECIDED_AT" >>"$CACHE_FILE"
) 200>"$LOCK_FILE"

exit 0
