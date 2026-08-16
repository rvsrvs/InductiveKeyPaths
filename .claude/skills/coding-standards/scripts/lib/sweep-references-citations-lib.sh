#!/usr/bin/env bash
# sweep-references-citations-lib.sh — sourceable rewrite loop.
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
[[ -n "${_SWEEP_REFERENCES_CITATIONS_LIB_SOURCED:-}" ]] && return 0
_SWEEP_REFERENCES_CITATIONS_LIB_SOURCED=1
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
require_test_isolation "sweep-references-citations-lib.sh" || {
    unset _SWEEP_REFERENCES_CITATIONS_LIB_SOURCED
    return 1
}

sweep_rewrite_files() {
    local dry_run="$1" sed_prog="$2"
    shift 2
    local f changed=0 tmp
    for f in "$@"; do
        if ! sed -E "$sed_prog" "$f" | cmp -s - "$f"; then
            changed=$((changed + 1))
            if [ "$dry_run" -eq 1 ]; then
                echo "would rewrite: $f"
            else
                tmp="$(mktemp)"
                sed -E "$sed_prog" "$f" >"$tmp"
                cat "$tmp" >"$f"
                rm -f "$tmp"
                echo "rewrote: $f"
            fi
        fi
    done
    echo "sweep: $changed file(s) $([ "$dry_run" -eq 1 ] && echo 'would change' || echo 'changed')"
}
