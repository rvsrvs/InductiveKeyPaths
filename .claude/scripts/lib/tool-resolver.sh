#!/opt/homebrew/bin/bash
# when: a script needs one lookup for ./bin, TOOL_PATH, then PATH without copying command -v
# usage: source .claude/scripts/lib/tool-resolver.sh && resolve_tool <name>
# approved: yes

# Sourceable. No set -e. No eval.

[[ -n "${TOOL_RESOLVER_LIB_SOURCED:-}" ]] && return 0
TOOL_RESOLVER_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test-isolation.sh"
require_test_isolation "tool-resolver.sh" || {
    unset TOOL_RESOLVER_LIB_SOURCED
    return 1
}

_resolver_subject_root() {
    if [[ -n "${BATS_TEST_FILENAME:-}" && -n "${PROJECT_ROOT:-}" ]]; then
        printf '%s' "$PROJECT_ROOT"
        return 0
    fi
    git rev-parse --show-toplevel 2>/dev/null || true
}

_resolver_prepend_bin() {
    local bin_dir="$1"
    case ":$PATH:" in
        *":${bin_dir}:"*) ;;
        *) PATH="${bin_dir}:${PATH}" ;;
    esac
}

resolve_tool() {
    local name="${1:-}"
    local root bin_path
    [[ -n "$name" ]] || return 1
    root="$(_resolver_subject_root)"
    if [[ -n "$root" ]]; then
        bin_path="${root}/bin/${name}"
        if [[ -x "$bin_path" ]]; then
            _resolver_prepend_bin "${root}/bin"
            printf '%s\n' "$bin_path"
            return 0
        fi
    fi
    # Safe indirect expansion of TOOL_PATH — never eval.
    if [[ -n "${TOOL_PATH:-}" ]]; then
        printf '%s\n' "$TOOL_PATH"
        return 0
    fi
    command -v "$name"
}
