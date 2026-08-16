#!/usr/bin/env bash
# skill-signals-more-lib.sh — portability / projection / test signals.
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
[[ -n "${_SKILL_SIGNALS_MORE_LIB_SOURCED:-}" ]] && return 0
_SKILL_SIGNALS_MORE_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
_iso_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../../scripts/lib" 2>/dev/null && pwd)" || _iso_dir=""
if [[ -n "$_iso_dir" && -f "$_iso_dir/test-isolation.sh" ]]; then
    # shellcheck source=/dev/null
    source "$_iso_dir/test-isolation.sh"
else
    require_test_isolation() {
        local lib_name="${1:-unknown library}"
        if [[ -n "${BATS_TEST_FILENAME:-}" && -z "${PROJECT_ROOT:-}" ]]; then
            echo "ERROR: PROJECT_ROOT must be set before sourcing ${lib_name} in tests" >&2
            return 1
        fi
        return 0
    }
fi
unset _iso_dir
require_test_isolation "skill-signals-more-lib.sh" || {
    unset _SKILL_SIGNALS_MORE_LIB_SOURCED
    return 1
}

: "${SKILL_DIR:=}"
: "${SKILL_MD:=}"
: "${body:=}"

_portability_scan_one() {
    local _src="$1" _n _vn
    _n=$(grep -E '\$\(git rev-parse --show-toplevel\)/\.claude/(skills|scripts)' "$_src" 2>/dev/null |
        grep -vcE '^[[:space:]]*#' || true)
    portability_toplevel=$((portability_toplevel + _n))
    while IFS= read -r _vn; do
        [[ -z "$_vn" ]] && continue
        _n=$(grep -E '(\$\{'"$_vn"'\}|\$'"$_vn"')/\.claude/(skills|scripts)' "$_src" 2>/dev/null |
            grep -vcE '^[[:space:]]*#' || true)
        portability_toplevel=$((portability_toplevel + _n))
    done < <(grep -vE '^[[:space:]]*#' "$_src" 2>/dev/null |
        sed -n 's/^[[:space:]]*\([A-Za-z_][A-Za-z0-9_]*\)=.*(git rev-parse --show-toplevel).*/\1/p' || true)
}

emit_portability_signals() {
    local _scan_sources=("$SKILL_MD") _f _src _n
    portability_toplevel=0
    if [[ -d "$SKILL_DIR/scripts" ]]; then
        while IFS= read -r -d '' _f; do
            _scan_sources+=("$_f")
        done < <(find "$SKILL_DIR/scripts" -type f -name '*.sh' -print0 2>/dev/null || true)
    fi
    for _src in "${_scan_sources[@]}"; do
        [[ -f "$_src" ]] || continue
        _portability_scan_one "$_src"
    done
    echo "PORTABILITY_SELF_TOPLEVEL_REFS=$portability_toplevel"

    portability_skilldir=0
    if [[ -d "$SKILL_DIR/scripts" ]]; then
        while IFS= read -r -d '' _f; do
            [[ -f "$_f" ]] || continue
            _n=$(grep -E '\$\{CLAUDE_SKILL_DIR\}' "$_f" 2>/dev/null |
                grep -vcE '^[[:space:]]*#' || true)
            portability_skilldir=$((portability_skilldir + _n))
        done < <(find "$SKILL_DIR/scripts" -type f -name '*.sh' -print0 2>/dev/null || true)
    fi
    echo "PORTABILITY_SKILLDIR_IN_SCRIPT=$portability_skilldir"
}

emit_plan_projection_signals() {
    local plan_direct_write plan_regen plan_sync
    plan_direct_write=$(printf '%s\n' "$body" |
        grep -viE '^[[:space:]]*#' |
        grep -iE 'plans/(INDEX\.md|[A-Za-z0-9_-]+\.md)' |
        grep -iE '\bEdit\b|\bWrite\b|\bMultiEdit\b|hand-edit|hand-edited|>[[:space:]]*"?\$?\{?[A-Za-z_]*\}?/?"?plans/' |
        grep -vciE 'do not|never|must not|refus|forbid' || true)
    echo "PLAN_PROJECTION_DIRECT_WRITE_HITS=${plan_direct_write:-0}"
    plan_regen=$(printf '%s\n' "$body" |
        grep -viE '^[[:space:]]*#' |
        grep -ciE 'plan-project\.sh|plan-index\.sh[[:space:]]+index\b' || true)
    echo "PLAN_PROJECTION_REGEN_HITS=${plan_regen:-0}"
    plan_sync=$(printf '%s\n' "$body" |
        grep -viE '^[[:space:]]*#' |
        grep -ciE 'plan-reimport\.sh|plan-import\.sh' || true)
    echo "PLAN_PROJECTION_SYNC_HITS=${plan_sync:-0}"
}

emit_scripts_without_tests() {
    local scripts_without_tests=0 sh_file base covered bats_file bats_base
    if [[ -d "$SKILL_DIR/scripts" ]]; then
        while IFS= read -r sh_file; do
            base=$(basename "$sh_file" .sh)
            covered=0
            if [[ -d "$SKILL_DIR/tests" ]]; then
                while IFS= read -r bats_file; do
                    bats_base=$(basename "$bats_file")
                    if [[ "$bats_base" == *"$base"* ]]; then
                        covered=1
                        break
                    fi
                done < <(find "$SKILL_DIR/tests" -name '*.bats' 2>/dev/null || true)
            fi
            if [[ $covered -eq 0 ]]; then
                scripts_without_tests=$((scripts_without_tests + 1))
            fi
        done < <(find "$SKILL_DIR/scripts" -maxdepth 1 -name '*.sh' 2>/dev/null || true)
    fi
    echo "SCRIPTS_WITHOUT_TESTS=$scripts_without_tests"
}

emit_tests_runner_signals() {
    if [[ -f "$SKILL_DIR/tests/run-tests.sh" ]]; then
        echo "TESTS_RUNNER_EXISTS=1"
    else
        echo "TESTS_RUNNER_EXISTS=0"
    fi
    if [[ -f "$SKILL_DIR/tests/run-tests.sh" ]]; then
        if timeout 180 /opt/homebrew/bin/bash "$SKILL_DIR/tests/run-tests.sh" >/dev/null 2>&1; then
            echo "TESTS_PASS=1"
        else
            echo "TESTS_PASS=0"
        fi
    else
        echo "TESTS_PASS=—"
    fi
}
