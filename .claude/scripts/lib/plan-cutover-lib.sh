#!/usr/bin/env bash
# plan-cutover-lib.sh — sourceable helpers for plan-cutover.sh.
# Not an executable. Sourced by the driver; no set -e (caller owns errexit).
# Do not clobber SCRIPT_DIR.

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
[[ -n "${_PLAN_CUTOVER_LIB_SOURCED:-}" ]] && return 0
_PLAN_CUTOVER_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-cutover-lib.sh" || {
    unset _PLAN_CUTOVER_LIB_SOURCED
    return 1
}

die() {
    echo "Error: $1" >&2
    exit 1
}

# gitbug_available — true iff a git-bug the scripts can drive is present.
gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# _read_kind_plan_count — kind:plan bug count. Direct git-bug read; only via with_store_lock.
_read_kind_plan_count() {
    git bug bug --format json 2>/dev/null |
        jq '[.[] | select(any(.labels[]?; . == "kind:plan"))] | length' 2>/dev/null || echo 0
}

# _read_slug_imported <slug> — print "yes" iff a kind:plan bug already carries slug:<slug>.
_read_slug_imported() {
    local slug="$1" n
    n="$(git bug bug --format json 2>/dev/null |
        jq --arg s "slug:$slug" \
            '[.[] | select(any(.labels[]?; . == $s))] | length' 2>/dev/null || echo 0)"
    [[ "${n:-0}" -gt 0 ]] && echo yes || echo no
}

# is_schedulable_label <basename> — true iff <basename> matches DATE_SLUG_RE.
is_schedulable_label() {
    [[ "$1" =~ $DATE_SLUG_RE ]]
}

timeout_bin() {
    if command -v timeout >/dev/null 2>&1; then
        printf 'timeout'
    elif command -v gtimeout >/dev/null 2>&1; then
        printf 'gtimeout'
    fi
}

cmd_cutover() {
    local dry=false
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --dry-run) dry=true && shift ;;
            *) die "cutover: unknown argument '$1'" ;;
        esac
    done
    gitbug_available || die "git-bug not available — cannot ignite the store"

    if [[ "$dry" == true ]]; then
        echo "# cutover: import (dry-run)"
        /opt/homebrew/bin/bash "$IMPORT" import --dry-run
        echo "# cutover: retro-label (dry-run)"
        /opt/homebrew/bin/bash "$IMPORT" retro-label --dry-run
        echo "# cutover: dry-run only — store unchanged"
        return 0
    fi

    echo "# cutover: import"
    /opt/homebrew/bin/bash "$IMPORT" import
    echo "# cutover: retro-label"
    /opt/homebrew/bin/bash "$IMPORT" retro-label
    echo "# cutover: round-trip gate"
    /opt/homebrew/bin/bash "$IMPORT" round-trip ||
        die "round-trip gate FAILED after import — a projection drifted from its file; store populated but NOT to be trusted until resolved (SOURCE=file fallback stays live)"
    echo "# cutover: store ignited and round-trip clean"
}

import_one_chunked() {
    local file="$1" secs="$2" tb
    tb="$(timeout_bin)"
    if [[ -n "$tb" ]]; then
        "$tb" "$secs" /opt/homebrew/bin/bash "$IMPORT" import --file "$file" >/dev/null
    else
        /opt/homebrew/bin/bash "$IMPORT" import --file "$file" >/dev/null
    fi
}

# chunked_list_schedulable <repo> — print schedulable plans/*.md paths, sorted.
chunked_list_schedulable() {
    local repo="$1" f
    while IFS= read -r f; do
        [[ -n "$f" ]] || continue
        is_schedulable_label "$(basename "$f" .md)" && printf '%s\n' "$f"
    done < <(find "$repo/plans" -maxdepth 1 -name '*.md' ! -name 'INDEX.md' -print | LC_ALL=C sort)
}

# chunked_try_import <file> <secs> — 0 imported, 2 skipped; dies on wedge/failure.
chunked_try_import() {
    local f="$1" secs="$2" slug imported rc
    slug="$(basename "$f" .md)"
    imported="$(with_store_lock _read_slug_imported "$slug")"
    if [[ "$imported" == yes ]]; then
        echo "SKIP ${slug} (already imported)"
        return 2
    fi
    echo "IMPORT ${slug}"
    rc=0
    import_one_chunked "$f" "$secs" || rc=$?
    if [[ "$rc" -eq 124 ]]; then
        die "chunked: WEDGED on '${slug}' — import timed out after ${secs}s (git-bug 0.10.1 deadlock, aa5d54f). Re-run to resume; this plan is retried, prior plans are skipped."
    elif [[ "$rc" -ne 0 ]]; then
        die "chunked: FAILED on '${slug}' (import exit ${rc}). Re-run to resume from this plan."
    fi
    return 0
}

cmd_chunked() {
    local secs="$CUTOVER_PLAN_TIMEOUT"
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --timeout) secs="${2:-}" && shift 2 ;;
            *) die "chunked: unknown argument '$1'" ;;
        esac
    done
    [[ "$secs" =~ ^[0-9]+$ ]] || die "chunked: --timeout must be a whole number of seconds (got '$secs')"
    gitbug_available || die "git-bug not available — cannot ignite the store"

    local repo files=() f
    repo="$(git rev-parse --show-toplevel)"
    while IFS= read -r f; do
        [[ -n "$f" ]] && files+=("$f")
    done < <(chunked_list_schedulable "$repo")
    [[ ${#files[@]} -gt 0 ]] || die "chunked: no schedulable plan files under $repo/plans"

    local total=${#files[@]} done_n=0 skip_n=0 rc
    echo "# chunked cutover: ${total} plan file(s), per-plan timeout=${secs}s"
    for f in "${files[@]}"; do
        rc=0
        chunked_try_import "$f" "$secs" || rc=$?
        if [[ "$rc" -eq 2 ]]; then
            skip_n=$((skip_n + 1))
        else
            done_n=$((done_n + 1))
        fi
    done
    echo "# chunked cutover: imported ${done_n}, skipped ${skip_n} (of ${total})"

    echo "# chunked cutover: retro-label"
    /opt/homebrew/bin/bash "$IMPORT" retro-label
    echo "# chunked cutover: round-trip gate"
    /opt/homebrew/bin/bash "$IMPORT" round-trip ||
        die "round-trip gate FAILED after chunked import — a projection drifted from its file; store populated but NOT to be trusted until resolved (SOURCE=file fallback stays live)"
    echo "# chunked cutover: store ignited and round-trip clean"
}

cmd_migrate() {
    local secs="$CUTOVER_PLAN_TIMEOUT"
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --timeout) secs="${2:-}" && shift 2 ;;
            *) die "migrate: unknown argument '$1'" ;;
        esac
    done
    [[ "$secs" =~ ^[0-9]+$ ]] || die "migrate: --timeout must be a whole number of seconds (got '$secs')"
    gitbug_available || die "git-bug not available — cannot migrate the store"

    echo "# migrate: verified per-plan loop (import + three-way verify)"
    /opt/homebrew/bin/bash "$MIGRATE" --timeout "$secs"

    echo "# migrate: round-trip gate"
    /opt/homebrew/bin/bash "$IMPORT" round-trip ||
        die "round-trip gate FAILED after migration — a projection drifted from its file; store populated but NOT to be trusted until resolved (SOURCE=file fallback stays live)"
    echo "# migrate: store migrated and round-trip clean"
}

cmd_verify() {
    local plan=""
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --plan) plan="${2:-}" && shift 2 ;;
            *) die "verify: unknown argument '$1'" ;;
        esac
    done
    gitbug_available || die "git-bug not available — cannot verify the store"

    local count
    count="$(with_store_lock _read_kind_plan_count)"
    echo "KIND_PLAN_COUNT=${count}"

    if [[ -n "$plan" ]]; then
        local src
        src="$(/opt/homebrew/bin/bash "$RESOLVE" "$plan" | sed -n 's/^SOURCE=//p')"
        echo "PLAN=${plan}"
        echo "SOURCE=${src}"
        [[ "$src" == "gitbug" ]] ||
            die "verify: '$plan' resolves SOURCE=$src (expected gitbug after ignition)"
    fi

    [[ "$count" -gt 0 ]] || die "verify: store holds no kind:plan bug (not ignited)"
    echo "# verify: store ignited (${count} kind:plan bug(s))"
}
