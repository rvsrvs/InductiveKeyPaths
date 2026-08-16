#!/usr/bin/env bash
# Route-contract harness (Plan 3.3 rec #3, D4).
#
# Verifies a *route/state-transition contract*: given a state, does a target
# script's named route function emit the expected label? This asserts the
# deterministic routing decision, NOT the quality of any agent's answer
# (coding-standards/references/workflow/01-WorkflowRouteDiscipline.md §17.1, §17.4; D4).
#
# It is testable precisely because a route function is small and pure: state in,
# label out, no judgment. The harness sources the target script (so its route
# functions become callable), invokes one with a fixture state, and compares the
# printed label to the expected one.
#
# Two entry points:
#
#   1. assert_route  — sourced by a bats suite. Positional args:
#        assert_route <target-script> <fn> "<state>" <expected-label>
#      where <state> is a space-separated list of key=value pairs passed as
#      positional arguments to <fn> in order (matching §17.1's
#      `route_after_validation "$error" "$attempts"` shape). Returns 0 on match,
#      1 on mismatch, and prints an Expected-vs-Actual line to stderr on mismatch.
#
#   2. CLI — `assert-route.sh <target-script> <fixture-file>` runs every line of
#      a fixture file (state → expected label) and reports a pass/fail summary.
#      Exits 0 only if every contract holds; fails closed otherwise (§17.3).
#
# Fixture-file format (one contract per line; blank lines and #-comments ignored):
#
#     <fn> | <arg> <arg> ... | <expected-label>
#
# e.g.:
#     route_after_validation |         | execute
#     route_after_validation | E 1     | retry
#     route_after_validation | E 99    | fail
#
# The middle field is the positional argument list for <fn> (empty = no args).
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
set -euo pipefail

# ---------------------------------------------------------------------------
# assert_route <target-script> <fn> "<space-separated args>" <expected>
#
# Sources <target-script> in a subshell, calls <fn> with the split args, and
# compares its stdout to <expected>. Prints an Expected-vs-Actual line to stderr
# on mismatch. Never mutates the caller's environment (runs in a subshell).
# ---------------------------------------------------------------------------
assert_route() {
    local target="$1" fn="$2" args="$3" expected="$4"
    local actual
    # shellcheck disable=SC2086  # $args is an intentional word-split argument list
    actual=$(
        # shellcheck disable=SC1090  # target path is a runtime argument
        source "$target"
        "$fn" $args
    )
    if [[ "$actual" == "$expected" ]]; then
        return 0
    fi
    echo "ROUTE MISMATCH: $fn [$args] -> expected='$expected' actual='$actual'" >&2
    return 1
}

# ---------------------------------------------------------------------------
# run_fixture_file <target-script> <fixture-file>
#
# Runs every contract line in <fixture-file> against <target-script>. Prints one
# PASS/FAIL line per contract and a summary. Fails closed (§17.3): a single
# mismatch, or an empty fixture file, yields exit 1.
# ---------------------------------------------------------------------------
run_fixture_file() {
    local target="$1" fixture="$2"
    local pass=0 fail=0 total=0

    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%%#*}" # strip trailing comments
        line="$(printf '%s' "$line" | xargs 2>/dev/null || true)"
        [[ -z "$line" ]] && continue

        local fn args expected
        fn="$(printf '%s' "$line" | awk -F'|' '{gsub(/^[ \t]+|[ \t]+$/,"",$1); print $1}')"
        args="$(printf '%s' "$line" | awk -F'|' '{gsub(/^[ \t]+|[ \t]+$/,"",$2); print $2}')"
        expected="$(printf '%s' "$line" | awk -F'|' '{gsub(/^[ \t]+|[ \t]+$/,"",$3); print $3}')"

        total=$((total + 1))
        if assert_route "$target" "$fn" "$args" "$expected"; then
            echo "PASS: $fn [$args] -> $expected"
            pass=$((pass + 1))
        else
            echo "FAIL: $fn [$args] -> expected $expected" >&2
            fail=$((fail + 1))
        fi
    done <"$fixture"

    if [[ "$total" -eq 0 ]]; then
        echo "ERROR: no contracts found in $fixture (fail-closed)" >&2
        return 1
    fi
    echo "ROUTE CONTRACTS: $pass/$total passed"
    [[ "$fail" -eq 0 ]]
}

# CLI entry point — only when executed directly, not when sourced by bats.
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    target="${1:?Usage: assert-route.sh <target-script> <fixture-file>}"
    fixture="${2:?Usage: assert-route.sh <target-script> <fixture-file>}"
    if [[ ! -f "$target" ]]; then
        echo "ERROR: target script not found: $target" >&2
        exit 1
    fi
    if [[ ! -f "$fixture" ]]; then
        echo "ERROR: fixture file not found: $fixture" >&2
        exit 1
    fi
    run_fixture_file "$target" "$fixture"
fi
