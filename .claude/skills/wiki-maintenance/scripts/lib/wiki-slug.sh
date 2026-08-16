#!/usr/bin/env bash
# Shared nested→hyphen slug helper for GitHub wiki URLs.
# Sourced by sync-github-wiki-slugs.sh and push-wiki.sh (do not execute standalone).
#
# Optics/Foo.md → Optics-Foo
# TypeTheory/Optics/Yoneda → TypeTheory-Optics-Yoneda (path without .md)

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
[[ -n "${WIKI_SLUG_LIB_SOURCED:-}" ]] && return 0
WIKI_SLUG_LIB_SOURCED=1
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
require_test_isolation "wiki-slug.sh" || {
    unset WIKI_SLUG_LIB_SOURCED
    return 1
}

wiki_slug_for() {
    local rel="${1:?path required}"
    rel="${rel#./}"
    rel="${rel%.md}"
    echo "${rel}" | tr '/' '-'
}
