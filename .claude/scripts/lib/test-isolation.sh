#!/usr/bin/env bash
# when: sourcing a .claude library under bats and you must refuse live-tree
#   resolution, or you need a fixture refs/bugs fingerprint
# usage: source .claude/scripts/lib/test-isolation.sh && require_test_isolation "<lib>"
# approved: yes

# Sourceable. No set -e. Do not clobber caller options.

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
[[ -n "${TEST_ISOLATION_LIB_SOURCED:-}" ]] && return 0
TEST_ISOLATION_LIB_SOURCED=1

require_test_isolation() {
    local lib_name="${1:-unknown library}"
    if [[ -n "${BATS_TEST_FILENAME:-}" && -z "${PROJECT_ROOT:-}" ]]; then
        echo "ERROR: PROJECT_ROOT must be set before sourcing ${lib_name} in tests" >&2
        return 1
    fi
    return 0
}

# Subject repo for tests: fixture PROJECT_ROOT when bats is active; else live toplevel.
subject_repo_root() {
    if [[ -n "${BATS_TEST_FILENAME:-}" && -n "${PROJECT_ROOT:-}" ]]; then
        printf '%s' "$PROJECT_ROOT"
        return 0
    fi
    git rev-parse --show-toplevel
}

# Hash a fixture git-bug refs store under the given root. Never the live worktree.
gitbug_refs_fingerprint() {
    local root="$1" store
    [[ -n "$root" ]] || {
        echo "ERROR: gitbug_refs_fingerprint requires a fixture root" >&2
        return 1
    }
    if [[ -n "${PROJECT_ROOT:-}" ]]; then
        case "$root" in
            "$PROJECT_ROOT" | "$PROJECT_ROOT"/*) ;;
            *)
                echo "ERROR: fingerprint root must be under PROJECT_ROOT" >&2
                return 1
                ;;
        esac
    fi
    if [[ -d "$root/refs/bugs" ]]; then
        store="$root/refs/bugs"
    elif [[ -d "$root/.git/refs/bugs" ]]; then
        store="$root/.git/refs/bugs"
    else
        printf 'absent\n'
        return 0
    fi
    local f
    while IFS= read -r f; do
        [[ -n "$f" ]] || continue
        cksum "$f"
    done < <(find "$store" -type f | LC_ALL=C sort)
}

assert_gitbug_refs_unchanged() {
    local root="$1"
    local expected="$2"
    local actual
    if [[ -z "$root" || -z "$expected" ]]; then
        echo "ERROR: assert_gitbug_refs_unchanged <fixture-root> <baseline>" >&2
        return 1
    fi
    actual="$(gitbug_refs_fingerprint "$root")" || return 1
    if [[ "$actual" != "$expected" ]]; then
        echo "ERROR: fixture refs/bugs changed under $root" >&2
        return 1
    fi
    return 0
}
