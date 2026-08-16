#!/usr/bin/env bash
# rhai-assert.bash — helpers for Rhai workflow source-contract bats.
# Sourced from tests/*.bats. Not executable.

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
[[ -n "${_RHAI_ASSERT_SOURCED:-}" ]] && return 0
_RHAI_ASSERT_SOURCED=1

_rhai_assert_dir() {
    cd "$(dirname "${BASH_SOURCE[0]}")" && pwd
}

rhai_workflows_dir() {
    cd "$(_rhai_assert_dir)/../.." && pwd
}

rhai_file() {
    local stem="$1"
    printf '%s/%s.rhai' "$(rhai_workflows_dir)" "$stem"
}

assert_rhai_exists() {
    local f
    f="$(rhai_file "$1")"
    [[ -f "$f" ]] || {
        echo "FAIL: missing $f" >&2
        return 1
    }
}

assert_contains() {
    local f="$1" pat="$2"
    grep -qF -- "$pat" "$f" || {
        echo "FAIL: $f missing literal: $pat" >&2
        return 1
    }
}

assert_lacks() {
    local f="$1" pat="$2"
    if grep -qF -- "$pat" "$f"; then
        echo "FAIL: $f still contains: $pat" >&2
        return 1
    fi
}

assert_count_ge() {
    local f="$1" pat="$2" min="$3" n
    n="$(grep -cF -- "$pat" "$f" || true)"
    [[ "$n" -ge "$min" ]] || {
        echo "FAIL: $f has $n occurrence(s) of '$pat'; expected >= $min" >&2
        return 1
    }
}

assert_not_stub() {
    local f="$1"
    if grep -qF 'not yet implemented' "$f" && grep -qF 'use the Claude JS harness' "$f"; then
        echo "FAIL: $f is still a DISCOVER_ERROR stub" >&2
        return 1
    fi
    if grep -qE '^throw "' "$f"; then
        echo "FAIL: $f still throw-stubs" >&2
        return 1
    fi
}
