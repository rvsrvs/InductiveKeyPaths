#!/usr/bin/env bash
# plan-projection-guard.sh — a staleness guard for plan-project.sh's two
# overwrite points (plans/<slug>.md, plans/INDEX.md).
#
# plan-project.sh is the SOLE place that overwrites a projected plan file, and
# until now it did so unconditionally: whatever plans/<slug>.md holds on disk
# is replaced with a fresh render from git-bug, no matter how it got there. If
# a skill, workflow, or interactive edit ever hand-edits the projected file and
# a later step re-projects before that edit is pushed into git-bug (via
# plan-reimport.sh), the edit is silently discarded — the read-modify-
# (no sync)-reproject race documented in the memory notes "plan-index.sh add
# regen footgun" and "land-prep gitbug re-stamp clobber". Those fixes were all
# scoped to specific callers being disciplined about ordering; this guard
# closes the gap at the one shared primitive instead, so no future caller can
# reintroduce the class.
#
# Mechanism: after every successful write, record a checksum of what was just
# written, keyed to the destination path, in a sentinel file under the git
# common dir (parallel to gitbug-store-lock.sh's lock file). Before the next
# write to that same destination, compare the file's CURRENT on-disk content
# against the stored sentinel — not against the content about to be written,
# which legitimately differs whenever git-bug's state has moved on. A mismatch
# means something other than this guard's own last write touched the file
# since — abort rather than clobber it.
#
# No sentinel yet for a destination that already exists is NOT a mismatch: it
# means the guard is seeing that file for the first time (every plans/*.md
# predates this guard). Blocking on absence would retroactively flag the
# entire existing projection set as "someone touched this" on its very next
# regeneration — a false-positive avalanche, not a real defect. The guard only
# protects a file from the point it starts being written under the guard.
#
# cksum (POSIX, no external dependency) is sufficient — the goal is detecting
# accidental drift, not defending against a deliberate adversary.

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
[[ -n "${PLAN_PROJECTION_GUARD_LIB_SOURCED:-}" ]] && return 0
PLAN_PROJECTION_GUARD_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-projection-guard.sh" || {
    unset PLAN_PROJECTION_GUARD_LIB_SOURCED
    return 1
}

if ! declare -F die >/dev/null 2>&1; then
    die() {
        echo "Error: $1" >&2
        exit 1
    }
fi

# _projection_guard_dir — the sentinel directory, under the git common dir so
# every worktree of one clone shares the same guard state. Created on demand.
_projection_guard_dir() {
    local common
    common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null ||
        git rev-parse --git-common-dir 2>/dev/null || true)"
    [[ -n "$common" ]] || die "not inside a git repository (needed for the projection guard)"
    [[ "$common" == /* ]] || common="$PWD/$common"
    printf '%s/plan-projection-state' "$common"
}

# _projection_guard_sentinel_file <dest> — the sentinel path for a destination
# file, keyed by a checksum of its own absolute path (cksum has no slashes, so
# no further sanitising is needed to make it a safe filename component).
_projection_guard_sentinel_file() {
    local dest="$1" dir key
    dir="$(_projection_guard_dir)"
    key="$(printf '%s' "$dest" | cksum | tr -d ' \n')"
    printf '%s/%s.sentinel' "$dir" "$key"
}

# _projection_content_sum <file> — a compact checksum of a file's content, or
# empty if the file does not exist.
_projection_content_sum() {
    local f="$1"
    [[ -f "$f" ]] || return 0
    cksum <"$f" | tr -d ' \n'
}

# projection_guard_check <dest> — call BEFORE overwriting <dest>. Exit 0 if the
# write may proceed (no prior sentinel, or the on-disk content still matches
# the last write this guard recorded); exit 1 with a message on stderr if
# <dest> was modified since — the caller should die rather than proceed.
projection_guard_check() {
    local dest="$1" sentinel_file stored current
    [[ -f "$dest" ]] || return 0 # nothing on disk yet — no drift possible
    sentinel_file="$(_projection_guard_sentinel_file "$dest")"
    [[ -f "$sentinel_file" ]] || return 0 # first write under the guard
    stored="$(cat "$sentinel_file" 2>/dev/null || true)"
    current="$(_projection_content_sum "$dest")"
    if [[ "$stored" != "$current" ]]; then
        echo "Error: $dest was modified since the last projection — refusing to overwrite it." >&2
        echo "  Push the edit into git-bug first: plan-reimport.sh --file $dest" >&2
        echo "  Or discard the edit intentionally: re-run with --force." >&2
        return 1
    fi
    return 0
}

# projection_guard_commit <dest> — call AFTER a successful write to <dest>:
# record its new content checksum as the sentinel for the next check.
projection_guard_commit() {
    local dest="$1" dir sentinel_file
    dir="$(_projection_guard_dir)"
    mkdir -p "$dir"
    sentinel_file="$(_projection_guard_sentinel_file "$dest")"
    _projection_content_sum "$dest" >"$sentinel_file"
}
