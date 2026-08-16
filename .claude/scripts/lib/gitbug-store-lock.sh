#!/usr/bin/env bash
# gitbug-store-lock.sh — the ONE shared definition of the git-bug store lock
# (Plan 2026-07-29-plan-dag-hardening-self-triage, Phase 1, Decision D1).
#
# This is a SOURCEABLE library, not an executable: `source` it, then call
# with_store_lock / with_gitbug_lock. It exists so every plan-tracking script
# (plan-bug.sh write path; plan-project.sh, plan-resolve.sh reads; plan-import.sh)
# serializes on ONE lock through ONE definition — never a second inline copy.
#
# Critical-section contract (target shape):
#   1. Prep outside the lock (refs scan, parse files, build argv).
#   2. with_store_lock <one short cmd…>  — flock → run → **release** → return.
#   3. Handle stdout/stderr/exit outside the lock.
# Hold only the command that must touch the git-bug store. Prefer one CLI per
# with_store_lock call; multi-op campaigns use a fresh process per unit + timeout.
#
# Why one lock for both reads and writes (the 0.3.9 D5 finding): git-bug 0.10.1's
# READ path (`git bug bug show`) BLOCKS under concurrent store access rather than
# failing fast, so a projector read running against a plan-bug.sh write can
# deadlock inside a read that never returns — a bounded retry cannot rescue a call
# that never comes back. 0.3.9 only wrapped plan-bug.sh's mutations, leaving the
# read scripts unlocked; this helper closes that gap by routing EVERY git-bug
# access through with_store_lock. With at most one op touching the store at a time,
# two `git bug bug show` reads never run concurrently, so neither can block on the
# other's bleve index lock.
#
# Lock lifetime: flock is held only for the duration of `"$@"` inside
# with_store_lock. fd 9 is closed before the function returns so the critical
# section cannot leak across later unlocked work in the same script.
#
# Tracing (optional):
#   GITBUG_CS_TRACE=1           — emit one CS line to stderr per with_store_lock
#   GITBUG_CS_TRACE_FILE=<path> — append the same line as JSONL to that file
# Line fields: ts wait_ms hold_ms rc pid cmd=…
#
# Rollback trade (grammar §D5): the lock lives under the COMMON git dir, so all
# sessions in every worktree of one clone serialize on the single shared store.
# flock frees the lock when fd 9 closes (normal return or process exit).
#
# CALLER CAVEAT (CLAUDE.md hard rule): scripts sourcing this file run under the
# brew bash-5 shebang. Never `mapfile` in a raw Bash-tool call (the tool's zsh has
# no mapfile → silent empty array → an unscoped mutating command); use
# `while IFS= read -r x; do arr+=("$x"); done`.

# Idempotent source guard: sourcing this twice (e.g. plan-bug.sh sources it and a
# test sources both the helper and plan-bug.sh) must not redefine anything.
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
[[ -n "${GITBUG_STORE_LOCK_LIB_SOURCED:-}" ]] && return 0
GITBUG_STORE_LOCK_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test-isolation.sh"
require_test_isolation "gitbug-store-lock.sh" || {
    unset GITBUG_STORE_LOCK_LIB_SOURCED
    return 1
}

# Bounded-retry knobs for the git-bug lock wrapper (Risk-2). Overridable by the
# environment so a bats fixture can drive the retry deterministically. `:=` only
# assigns when unset, so a caller/test that pre-set them is respected.
: "${GITBUG_LOCK_RETRIES:=8}"
: "${GITBUG_LOCK_SLEEP:=0.2}"

# die <msg> — only defined if the sourcing script has not already defined one, so
# this library never clobbers a caller's error-exit helper.
if ! declare -F die >/dev/null 2>&1; then
    die() {
        echo "Error: $1" >&2
        exit 1
    }
fi

# _gitbug_cs_ms <start_epochrealtime> <end_epochrealtime> → integer milliseconds
_gitbug_cs_ms() {
    # EPOCHREALTIME is bash-5; awk avoids needing bc/gdate.
    awk -v s="$1" -v e="$2" 'BEGIN {
    d = (e - s) * 1000
    if (d < 0) d = 0
    printf "%.0f", d
  }'
}

# _gitbug_cs_trace <wait_ms> <hold_ms> <rc> <cmd…>
# Emits only when GITBUG_CS_TRACE=1 and/or GITBUG_CS_TRACE_FILE is set.
_gitbug_cs_trace() {
    local wait_ms="$1" hold_ms="$2" rc="$3"
    shift 3
    [[ "${GITBUG_CS_TRACE:-0}" == "1" || -n "${GITBUG_CS_TRACE_FILE:-}" ]] || return 0

    local cmd ts
    cmd="$*"
    # Keep cmd on one line and bounded for logs.
    cmd="${cmd//$'\n'/ }"
    if ((${#cmd} > 200)); then
        cmd="${cmd:0:200}…"
    fi
    ts="$(date -u +"%Y-%m-%dT%H:%M:%SZ" 2>/dev/null || date -u +"%Y-%m-%dT%H:%M:%SZ")"

    local line
    line="gitbug_cs ts=${ts} wait_ms=${wait_ms} hold_ms=${hold_ms} rc=${rc} pid=${$} cmd=${cmd}"

    if [[ "${GITBUG_CS_TRACE:-0}" == "1" ]]; then
        printf '%s\n' "$line" >&2
    fi
    if [[ -n "${GITBUG_CS_TRACE_FILE:-}" ]]; then
        # JSONL for easy aggregation (cmd is a JSON string).
        local cmd_json
        cmd_json="$(printf '%s' "$cmd" | awk '
      BEGIN { ORS="" }
      {
        gsub(/\\/, "\\\\")
        gsub(/"/, "\\\"")
        print
      }')"
        printf '{"ts":"%s","wait_ms":%s,"hold_ms":%s,"rc":%s,"pid":%s,"cmd":"%s"}\n' \
            "$ts" "$wait_ms" "$hold_ms" "$rc" "$$" "$cmd_json" >>"${GITBUG_CS_TRACE_FILE}" || true
    fi
}

# with_gitbug_lock <cmd...> — run a mutating git-bug command, retrying on the
# transient local-store lock contention two concurrent writers can hit. Bounded
# attempts, short backoff, and the command's own stderr surfaced on the final
# failure. Non-lock failures (bad id, grammar reject) are NOT retried — they fail
# fast so the caller sees them immediately.
with_gitbug_lock() {
    local attempt=0 err rc
    while ((attempt < GITBUG_LOCK_RETRIES)); do
        attempt=$((attempt + 1))
        err="$("$@" 2>&1 >/dev/null)" && return 0
        rc=$?
        # Retry only the store-contention signature; everything else is a hard
        # error the caller must see immediately.
        if [[ "$err" == *"lock"* || "$err" == *"index"* ]]; then
            sleep "$GITBUG_LOCK_SLEEP"
            continue
        fi
        printf '%s\n' "$err" >&2
        return "$rc"
    done
    echo "Error: git-bug store stayed locked after $GITBUG_LOCK_RETRIES attempts" >&2
    return 1
}

# with_store_lock <cmd...> — run <cmd> while holding one exclusive flock on a
# repo-common lockfile, so every git-bug access (read or write) serializes against
# every other. Contract: flock → run cmd → release flock → return cmd's exit code.
# Callers should keep <cmd> to one short store op (ideally one `git bug …`).
#
# The lock file lives under the COMMON git dir (all worktrees share it). Override
# via GITBUG_STORE_LOCK for tests. fd 9 is always closed before return so the CS
# cannot leak into later unlocked work in the same process.
with_store_lock() {
    command -v flock >/dev/null ||
        die "flock not found (brew install flock) — required to serialize the git-bug store"
    local lock="${GITBUG_STORE_LOCK:-}"
    if [[ -z "$lock" ]]; then
        local common
        # `|| true` keeps a failing rev-parse (not a git repo) from tripping
        # `set -e` on the assignment, so the clear die below is actually reached.
        common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null ||
            git rev-parse --git-common-dir 2>/dev/null || true)"
        [[ -n "$common" ]] || die "not inside a git repository (needed for the git-bug store lock)"
        lock="$common/plan-bug-store.lock"
    fi

    local t0 t1 t2 wait_ms hold_ms rc=0
    t0="${EPOCHREALTIME}"
    exec 9>"$lock" || die "cannot open the git-bug store lock at $lock"
    flock 9 || {
        exec 9>&- || true
        die "cannot acquire the git-bug store lock at $lock"
    }
    t1="${EPOCHREALTIME}"
    # Run the store command; capture rc without tripping set -e in callers.
    if "$@"; then
        rc=0
    else
        rc=$?
    fi
    t2="${EPOCHREALTIME}"
    # Release before tracing / return — this is the critical-section end.
    exec 9>&- || true

    wait_ms="$(_gitbug_cs_ms "$t0" "$t1")"
    hold_ms="$(_gitbug_cs_ms "$t1" "$t2")"
    _gitbug_cs_trace "$wait_ms" "$hold_ms" "$rc" "$@"
    return "$rc"
}
