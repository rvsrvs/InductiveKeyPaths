#!/opt/homebrew/bin/bash
# gitbug-store-lock.sh — the ONE shared definition of the git-bug store lock
# (Plan 2026-07-29-plan-dag-hardening-self-triage, Phase 1, Decision D1).
#
# This is a SOURCEABLE library, not an executable: `source` it, then call
# with_store_lock / with_gitbug_lock. It exists so every plan-tracking script
# (plan-bug.sh write path; plan-project.sh, plan-resolve.sh reads; plan-import.sh)
# serializes on ONE lock through ONE definition — never a second inline copy.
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
# Rollback trade (grammar §D5): the lock lives under the COMMON git dir, so all
# sessions in every worktree of one clone serialize on the single shared store.
# flock frees the lock automatically when the holding process exits (fd 9 closes),
# so an interrupted or killed holder can never strand a stale lock — the failure
# mode a hand-rolled lockfile would reintroduce.
#
# CALLER CAVEAT (CLAUDE.md hard rule): scripts sourcing this file run under the
# brew bash-5 shebang. Never `mapfile` in a raw Bash-tool call (the tool's zsh has
# no mapfile → silent empty array → an unscoped mutating command); use
# `while IFS= read -r x; do arr+=("$x"); done`.

# Idempotent source guard: sourcing this twice (e.g. plan-bug.sh sources it and a
# test sources both the helper and plan-bug.sh) must not redefine anything.
[[ -n "${GITBUG_STORE_LOCK_LIB_SOURCED:-}" ]] && return 0
GITBUG_STORE_LOCK_LIB_SOURCED=1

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
# every other. This is the fix for the git-bug read-path deadlock (see the header):
# with at most one op touching the store at a time, two `git bug bug show` reads
# never run concurrently, so neither can block on the other's bleve index lock. The
# lock file lives under the COMMON git dir, so sessions in different worktrees of
# the same clone serialize on the one shared store; flock frees the lock
# automatically when this process exits (fd 9 closes), so an interrupted or killed
# holder cannot leave a stale lock behind. The path is overridable via
# GITBUG_STORE_LOCK so a test fixture can point every caller at one shared lock.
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
    exec 9>"$lock" || die "cannot open the git-bug store lock at $lock"
    flock 9 || die "cannot acquire the git-bug store lock at $lock"
    "$@"
}
