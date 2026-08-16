#!/usr/bin/env bash
# plan-migrate-lib.sh — sourceable verify/import helpers for plan-migrate.sh.
# Not an executable. No set -e. Do not clobber SCRIPT_DIR.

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
[[ -n "${_PLAN_MIGRATE_LIB_SOURCED:-}" ]] && return 0
_PLAN_MIGRATE_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-migrate-lib.sh" || {
    unset _PLAN_MIGRATE_LIB_SOURCED
    return 1
}

: "${DIR:=}"
: "${IMPORT:=}"
: "${RESOLVE:=}"
: "${PROJECT:=}"

if ! declare -F die >/dev/null 2>&1; then
    die() {
        echo "Error: $1" >&2
        exit 1
    }
fi

# gitbug_available — true iff a git-bug the scripts can drive is present. The loop
# cannot migrate into a store it cannot reach; a host with no git-bug is a hard
# error here.
gitbug_available() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; }
}

# timeout_bin — the coreutils timeout binary (brew installs `timeout`; some hosts
# only have g-prefixed `gtimeout`). Empty if neither is present, in which case
# import_one runs unbounded (the chunk-per-process + resume mechanism still holds).
timeout_bin() {
    if command -v timeout >/dev/null 2>&1; then
        printf 'timeout'
    elif command -v gtimeout >/dev/null 2>&1; then
        printf 'gtimeout'
    fi
}

# _read_slug_bug_id <slug> — the id of a kind:plan bug carrying slug:<slug>, or
# empty. Direct git-bug read; only ever called through with_store_lock (D5). Backs
# verify step 2 (a kind:plan bug for the slug is present in the JSON).
_read_slug_bug_id() {
    local slug="$1"
    git bug bug --format json 2>/dev/null |
        jq -r --arg s "slug:$slug" \
            'map(select(any(.labels[]?; . == "kind:plan") and any(.labels[]?; . == $s))) | .[].id' \
            2>/dev/null | head -n1 || true
}

# verify_one <slug> — the three-way advance gate for ONE plan. Returns 0 iff all
# three hold; on the first failed check prints a "verify: …" reason to stderr and
# returns non-zero. Makes no store mutation.
verify_one() {
    local slug="$1" resolve_out src bug_id json_id proj_a proj_b

    resolve_out="$(/opt/homebrew/bin/bash "$RESOLVE" "$slug")" || {
        echo "verify: plan-resolve.sh failed for '$slug'" >&2
        return 1
    }
    src="$(printf '%s\n' "$resolve_out" | sed -n 's/^SOURCE=//p')"
    bug_id="$(printf '%s\n' "$resolve_out" | sed -n 's/^PLAN_BUG_ID=//p')"
    if [[ "$src" != "gitbug" ]]; then
        echo "verify: '$slug' resolves SOURCE=$src (expected gitbug)" >&2
        return 1
    fi
    if [[ -z "$bug_id" ]]; then
        echo "verify: '$slug' resolves SOURCE=gitbug but PLAN_BUG_ID is empty" >&2
        return 1
    fi

    json_id="$(with_store_lock _read_slug_bug_id "$slug")"
    if [[ -z "$json_id" ]]; then
        echo "verify: store JSON holds no kind:plan bug for slug:$slug" >&2
        return 1
    fi

    proj_a="$(/opt/homebrew/bin/bash "$PROJECT" plan "$bug_id" --stdout)" || {
        echo "verify: plan-project.sh failed for '$slug'" >&2
        return 1
    }
    proj_b="$(/opt/homebrew/bin/bash "$PROJECT" plan "$bug_id" --stdout)" || {
        echo "verify: plan-project.sh failed for '$slug' (second projection)" >&2
        return 1
    }
    if [[ "$proj_a" != "$proj_b" ]]; then
        echo "verify: '$slug' projection is NOT byte-stable (two plan-project.sh renders differ)" >&2
        return 1
    fi
    return 0
}

# import_one <file> <timeout-secs> — import ONE plan in a fresh git-bug process,
# bounded by <timeout-secs>. Returns 0 on success, 124 on timeout (the coreutils
# timeout convention), or the import's own non-zero on failure. The import already
# serializes its own git-bug access on the shared store lock, so this does NOT
# re-wrap the lock (self-deadlock guard, D5).
import_one() {
    local file="$1" secs="$2" tb
    tb="$(timeout_bin)"
    if [[ -n "$tb" ]]; then
        "$tb" "$secs" /opt/homebrew/bin/bash "$IMPORT" import --file "$file" >/dev/null
    else
        /opt/homebrew/bin/bash "$IMPORT" import --file "$file" >/dev/null
    fi
}

# route_after_verify <already-verified> <import-rc> <verify-rc> — the per-plan
# branch decision, factored out as a small pure function so route-verify can assert
# its contract (advance / stop / skip) from a fixture.
route_after_verify() {
    local already="${1:-no}" import_rc="${2:-0}" verify_rc="${3:-0}"
    if [[ "$already" == yes ]]; then
        echo skip
        return
    fi
    if [[ "$import_rc" -ne 0 ]]; then
        echo stop
        return
    fi
    if [[ "$verify_rc" -ne 0 ]]; then
        echo stop
        return
    fi
    echo advance
}

# is_schedulable_label <basename> — true iff <basename> is a date-slug label.
is_schedulable_label() {
    [[ "$1" =~ $DATE_SLUG_RE ]]
}

# plan_files — every SCHEDULABLE plans/*.md (excluding INDEX.md and any un-labeled
# DRAFT) in stable sorted order, one per line. The migration work-list.
plan_files() {
    local repo f
    repo="$(subject_repo_root)"
    while IFS= read -r f; do
        [[ -n "$f" ]] || continue
        if is_schedulable_label "$(basename "$f" .md)"; then
            printf '%s\n' "$f"
        fi
    done < <(find "$repo/plans" -maxdepth 1 -name '*.md' ! -name 'INDEX.md' -print | LC_ALL=C sort)
}
