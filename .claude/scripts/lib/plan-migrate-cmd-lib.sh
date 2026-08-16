#!/usr/bin/env bash
# plan-migrate-cmd-lib.sh — sourceable cmd_status / cmd_migrate for plan-migrate.sh.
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
[[ -n "${_PLAN_MIGRATE_CMD_LIB_SOURCED:-}" ]] && return 0
_PLAN_MIGRATE_CMD_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-migrate-cmd-lib.sh" || {
    unset _PLAN_MIGRATE_CMD_LIB_SOURCED
    return 1
}

: "${CUTOVER_PLAN_TIMEOUT:=120}"

if ! declare -F die >/dev/null 2>&1; then
    die() {
        echo "Error: $1" >&2
        exit 1
    }
fi

cmd_status() {
    gitbug_available || die "git-bug not available — cannot report migration status"
    local files=() f slug total=0 verified=0 pending=()
    while IFS= read -r f; do
        [[ -n "$f" ]] && files+=("$f")
    done < <(plan_files)
    [[ ${#files[@]} -gt 0 ]] || die "status: no plan files under plans/"
    for f in "${files[@]}"; do
        slug="$(basename "$f" .md)"
        total=$((total + 1))
        if verify_one "$slug" 2>/dev/null; then
            verified=$((verified + 1))
        else
            pending+=("$slug")
        fi
    done
    echo "MIGRATED=${verified}"
    echo "TOTAL=${total}"
    if [[ ${#pending[@]} -gt 0 ]]; then
        echo "PENDING:"
        printf '  %s\n' "${pending[@]}"
        return 1
    fi
    echo "# status: all ${total} plan(s) verify SOURCE=gitbug"
}

_migrate_one_plan() {
    local f="$1" secs="$2"
    local slug already import_rc verify_rc route
    slug="$(basename "$f" .md)"

    already=no
    if verify_one "$slug" 2>/dev/null; then
        already=yes
    fi

    import_rc=0
    verify_rc=0
    if [[ "$already" == no ]]; then
        import_one "$f" "$secs" || import_rc=$?
        if [[ "$import_rc" -eq 0 ]]; then
            verify_one "$slug" || verify_rc=$?
        fi
    fi

    route="$(route_after_verify "$already" "$import_rc" "$verify_rc")"
    case "$route" in
        skip)
            echo "SKIP ${slug} (already verified SOURCE=gitbug)"
            skip_n=$((skip_n + 1))
            ;;
        advance)
            echo "MIGRATE ${slug} (imported + verified SOURCE=gitbug)"
            done_n=$((done_n + 1))
            ;;
        stop)
            if [[ "$import_rc" -eq 124 ]]; then
                die "migrate: WEDGED on '${slug}' — import timed out after ${secs}s (git-bug 0.10.1 deadlock, aa5d54f). Re-run to resume; verified plans are skipped."
            elif [[ "$import_rc" -ne 0 ]]; then
                die "migrate: FAILED on '${slug}' (import exit ${import_rc}). Re-run to resume from this plan."
            else
                die "migrate: FAILED on '${slug}' (verify did not hold — see the 'verify:' reason above). Re-run to resume from this plan."
            fi
            ;;
    esac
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

    local files=() f
    while IFS= read -r f; do
        [[ -n "$f" ]] && files+=("$f")
    done < <(plan_files)
    [[ ${#files[@]} -gt 0 ]] || die "migrate: no plan files under plans/"

    local total=${#files[@]}
    done_n=0
    skip_n=0
    echo "# verified migration: ${total} plan file(s), per-plan timeout=${secs}s"
    for f in "${files[@]}"; do
        _migrate_one_plan "$f" "$secs"
    done
    echo "# verified migration: migrated ${done_n}, skipped ${skip_n} (of ${total}) — all plans verify SOURCE=gitbug"
}
