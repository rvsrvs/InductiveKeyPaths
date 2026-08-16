#!/usr/bin/env bash
# when: a later plan needs to read or write YAML and must use brew mikefarah yq only
# usage: source .claude/scripts/lib/yq-helpers.sh && yq_read <file> <query>
# approved: yes

# Sourceable. No set -e.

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
[[ -n "${YQ_HELPERS_LIB_SOURCED:-}" ]] && return 0
YQ_HELPERS_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test-isolation.sh"
require_test_isolation "yq-helpers.sh" || {
    unset YQ_HELPERS_LIB_SOURCED
    return 1
}

_yq_require_mikefarah() {
    local ver
    if ! command -v yq >/dev/null 2>&1; then
        echo "ERROR: yq not found (brew install yq)" >&2
        return 1
    fi
    ver="$(yq --version 2>/dev/null || true)"
    if ! grep -qi mikefarah <<<"$ver"; then
        echo "ERROR: yq is not mikefarah (got: ${ver:-empty})" >&2
        return 1
    fi
    return 0
}

yq_read() {
    local file="$1" query="$2"
    _yq_require_mikefarah || return 1
    yq -r "$query" "$file"
}

yq_write() {
    local file="$1" query="$2" value="$3"
    _yq_require_mikefarah || return 1
    YQ_VALUE="$value" yq -i "${query} = strenv(YQ_VALUE)" "$file"
}

yq_read_keys() {
    local file="$1"
    _yq_require_mikefarah || return 1
    yq -r 'keys | .[]' "$file"
}

yq_file_exists_and_valid() {
    local file="$1"
    _yq_require_mikefarah || return 1
    [[ -f "$file" ]] || {
        echo "ERROR: YAML file not found: $file" >&2
        return 1
    }
    yq empty "$file" >/dev/null
}
