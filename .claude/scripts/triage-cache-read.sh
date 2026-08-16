#!/usr/bin/env bash
# when: you need to read a persisted triage priority for a kind:bug entry —
#   JSONL-cache-first with fallback to git-bug priority:P* labels.
# usage: triage-cache-read.sh <bug-id>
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
# triage-cache-read.sh — hybrid read path for persisted triage decisions
# (Plan 2026-08-09-issue-triage-persistence-design, Phase 3).
#
# Reads the priority decision for <bug-id> from two stores in order:
#   1. JSONL cache (.claude/triage-cache.jsonl) — O(1) per-line jq lookup; fast.
#   2. git-bug priority:P* label — canonical store; used on cache miss.
#
# On a cache miss that resolves via git-bug, this script calls
# triage-cache-write.sh (if present) to refresh the cache line so the next
# read hits the fast path.
#
# Exits:
#   0 — priority found and printed to stdout (P0, P1, P2, or P3).
#   1 — bug has no persisted triage decision in either store.
#
# Usage:
#   triage-cache-read.sh <bug-id>
#   → prints priority (P0–P3) to stdout; exits 0.
#   → exits 1 with no output if not yet triaged.

REPO="$(git rev-parse --show-toplevel)"
CACHE_FILE="$REPO/.claude/triage-cache.jsonl"

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck disable=SC1091
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK

die() {
    echo "Error: $1" >&2
    exit 1
}

usage_and_exit() {
    sed -n '2,4p' "$0" | sed 's/^# \{0,1\}//'
    exit 1
}

[[ $# -ge 1 ]] || usage_and_exit
BUG_ID="${1:-}"
[[ -n "$BUG_ID" ]] || die "bug ID is required as the first argument"

# --- Fast path: JSONL cache ------------------------------------------------
if [[ -f "$CACHE_FILE" ]]; then
    cache_priority="$(jq -r --arg id "$BUG_ID" \
        'select(.id == $id) | .priority' "$CACHE_FILE" 2>/dev/null | head -1)"
    if [[ -n "$cache_priority" && "$cache_priority" != "null" ]]; then
        echo "$cache_priority"
        exit 0
    fi
fi

# --- Fallback: git-bug priority:P* labels ----------------------------------
gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

gitbug_available || die "git-bug not available (install via brew install git-bug)"

labels="$(with_store_lock git bug bug show --field labels "$BUG_ID" 2>/dev/null)" || {
    # Bug not found — treat as not triaged (exit 1) rather than a hard error.
    exit 1
}

priority_label="$(printf '%s\n' "$labels" | grep -o 'priority:P[0-3]' | head -1)"
if [[ -z "$priority_label" ]]; then
    exit 1
fi

priority="${priority_label#priority:}"
echo "$priority"

# Refresh JSONL cache — best-effort; non-fatal if triage-cache-write.sh is absent
# (Phase 2 deliverable) or fails (e.g., concurrent lock contention).
if [[ -x "$DIR/triage-cache-write.sh" ]]; then
    "$DIR/triage-cache-write.sh" "$BUG_ID" "$priority" 2>/dev/null || true
fi

exit 0
