#!/usr/bin/env bash
# gitbug-snapshot.sh — fetch the full git-bug store ONCE per session; serve all
# subsequent reads from the cached snapshot so every read-path script pays the
# ~90ms git-bug startup cost at most once (vs 165ms × N-bugs per-ref loop).
#
# Pattern:
#   source "$DIR/lib/gitbug-snapshot.sh"
#   all_json="$(gitbug_snapshot_all)"        # first call: ~90ms fetch; rest: O(1)
#   printf '%s' "$all_json" | jq -r '...'   # work on the snapshot
#   # after any plan-bug.sh write:
#   gitbug_snapshot_invalidate               # forces re-fetch on next read
#
# Session scope: the snapshot lives in /tmp/gitbug-snap-<key>.json, keyed to the
# git common-dir path so all worktrees of one clone share the same file.
# Callers may override with GITBUG_SNAPSHOT_FILE.
#
# Concurrency: the fetch runs under with_store_lock (same serialisation point as
# all other git-bug reads/writes). The write to the temp file uses an atomic
# rename (write-to-tmp, mv) so a concurrent reader never sees a partial file.
# A concurrent write to the store invalidates the snapshot via
# gitbug_snapshot_invalidate before the mutation and after — ensuring the next
# reader re-fetches post-write state.

# Idempotent source guard.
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
[[ -n "${GITBUG_SNAPSHOT_LIB_SOURCED:-}" ]] && return 0
GITBUG_SNAPSHOT_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test-isolation.sh"
require_test_isolation "gitbug-snapshot.sh" || {
    unset GITBUG_SNAPSHOT_LIB_SOURCED
    return 1
}

# Bring in with_store_lock (required for the fetch). Idempotent re-source is a no-op.
# shellcheck source=gitbug-store-lock.sh disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/gitbug-store-lock.sh"

# die — local fallback; sourcing scripts typically define their own.
if ! declare -F die >/dev/null 2>&1; then
    die() {
        echo "Error: $1" >&2
        exit 1
    }
fi

# _gitbug_snapshot_default_file — the default snapshot path, keyed to the git
# common-dir so all worktrees of one clone share one file. Pure filesystem key;
# no hashing dependency (md5/md5sum availability varies).
_gitbug_snapshot_default_file() {
    local common
    common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null ||
        git rev-parse --git-common-dir 2>/dev/null || true)"
    if [[ -z "$common" ]]; then
        printf '/tmp/gitbug-snap-unknown.json'
        return
    fi
    # git rev-parse --git-common-dir may return a relative path (e.g. ".git") on
    # git versions that lack --path-format=absolute. Make it absolute so repos in
    # different directories don't share the same snapshot key.
    [[ "$common" != /* ]] && common="$PWD/$common"
    # Use cksum (POSIX) to produce a compact, collision-resistant key. The raw path
    # cannot be used directly because /tmp paths on macOS share a long common prefix
    # whose first 40 characters are identical across mktemp-created directories;
    # simple truncation would make every hermetic test repo share the same key.
    # cksum emits "<checksum> <bytecount>" with no slashes, so no further sanitisation.
    local key
    key="$(printf '%s' "$common" | cksum | tr -d ' \n')"
    printf '/tmp/gitbug-snap-%s.json' "$key"
}

# gitbug_snapshot_file — the active snapshot path.
# Set GITBUG_SNAPSHOT_FILE to pin a caller-supplied path (e.g. in tests).
gitbug_snapshot_file() {
    if [[ -n "${GITBUG_SNAPSHOT_FILE:-}" ]]; then
        printf '%s' "$GITBUG_SNAPSHOT_FILE"
    else
        _gitbug_snapshot_default_file
    fi
}

# gitbug_snapshot_load — ensure the snapshot file is populated.
# Fetches from git-bug (one bulk call) when the file is absent or empty.
# Returns 0 on success; 1 when git-bug is unavailable or the fetch fails.
gitbug_snapshot_load() {
    local sf tmp rc
    sf="$(gitbug_snapshot_file)"
    [[ -s "$sf" ]] && return 0 # already populated

    # Atomic write: fetch to a sibling temp file, then rename.
    tmp="${sf}.tmp.$$"
    rc=0
    # with_store_lock redirects stdout of git bug bug --format json to $tmp.
    with_store_lock git bug bug --format json >"$tmp" 2>/dev/null || rc=$?
    if [[ "$rc" -ne 0 || ! -s "$tmp" ]]; then
        rm -f "$tmp"
        return 1
    fi
    mv -f "$tmp" "$sf" || {
        rm -f "$tmp"
        return 1
    }
    return 0
}

# gitbug_snapshot_all — write the full bugs JSON array to stdout.
# First call for a given session (~90ms); subsequent calls read from the file
# (~1ms cat). Returns 1 if the snapshot cannot be loaded.
gitbug_snapshot_all() {
    gitbug_snapshot_load || return 1
    cat "$(gitbug_snapshot_file)"
}

# gitbug_snapshot_invalidate — remove the snapshot file.
# Call this after any plan-bug.sh mutation so the next gitbug_snapshot_all
# re-fetches current store state.
gitbug_snapshot_invalidate() {
    rm -f "$(gitbug_snapshot_file)"
}
