#!/opt/homebrew/bin/bash
# Shared nested→hyphen slug helper for GitHub wiki URLs.
# Sourced by sync-github-wiki-slugs.sh and push-wiki.sh (do not execute standalone).
#
# Optics/Foo.md → Optics-Foo
# TypeTheory/Optics/Yoneda → TypeTheory-Optics-Yoneda (path without .md)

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
