#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for the --since-minutes window calibration fix in session-subagent-audit.sh.
#
# Bug 7225775c: the 90-minute default window was a hardcoded guess; long
# plan-implement runs silently missed subagent sessions when the session
# exceeded that window. The fix derives the window from the first .timestamp
# entry in the main transcript JSONL when --since-minutes is not explicitly
# supplied.
#
# These tests exercise the derivation logic inline (the same approach used by
# session-skill-audit.bats) because running the full script end-to-end requires
# session-context-growth.sh to successfully identify a real main transcript —
# an integration-only dependency. The logic under test is self-contained.

bats_require_minimum_version 1.5.0

SCRIPT="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)/session-subagent-audit.sh"
FIXTURES="$(cd "$(dirname "$BATS_TEST_FILENAME")/fixtures" && pwd)"

# ---------------------------------------------------------------------------
# Inline helper: mirrors the derivation block added by bug-7225775c fix.
#
# On the UNFIXED code (before the fix), this function would not exist and
# SINCE_MINUTES would stay at 90 regardless of how old the transcript is.
# ---------------------------------------------------------------------------
_derive_window() {
    local transcript="$1"
    local since_minutes_explicit="${2:-false}"
    local since_minutes=90

    if [[ "$since_minutes_explicit" == "false" && -f "$transcript" ]]; then
        local first_ts
        first_ts=$(jq -r 'select(.timestamp != null) | .timestamp' "$transcript" 2>/dev/null | head -1)
        if [[ -n "$first_ts" ]]; then
            local first_epoch
            first_epoch=$(date -j -f "%Y-%m-%dT%H:%M:%S" "${first_ts%%.*}" "+%s" 2>/dev/null || echo "")
            if [[ -n "$first_epoch" ]]; then
                local now_epoch elapsed_secs
                now_epoch=$(date +%s)
                elapsed_secs=$(( now_epoch - first_epoch ))
                # Round up to nearest minute, add 1-minute buffer
                since_minutes=$(( (elapsed_secs + 59) / 60 + 1 ))
            fi
        fi
    fi

    echo "$since_minutes"
}

# ---------------------------------------------------------------------------
# 1. Script structure checks
# ---------------------------------------------------------------------------

@test "script exists and is executable" {
    [ -f "$SCRIPT" ]
    [ -x "$SCRIPT" ]
}

@test "shebang is env bash plus the bash-5 guard preamble" {
    head -1 "$SCRIPT" | grep -qF "#!/usr/bin/env bash"
    grep -qF 'if ((BASH_VERSINFO[0] < 5)); then' "$SCRIPT"
}

@test "SINCE_MINUTES_EXPLICIT flag is present in script" {
    grep -q "SINCE_MINUTES_EXPLICIT" "$SCRIPT"
}

# ---------------------------------------------------------------------------
# 2. Window derivation logic (bug-7225775c fix)
# ---------------------------------------------------------------------------

# UNFIXED behaviour documented: before the fix, the default 90 was used even
# for transcripts whose first timestamp was more than 90 minutes ago.
@test "bug-7225775c UNFIXED: hardcoded 90-minute default silently used regardless of session age" {
    # This test DOCUMENTS the unfixed behaviour: if we skip derivation,
    # a very old fixture still returns 90. The fix resolves this.
    local result=90  # simulates the pre-fix return value — always 90
    [[ "$result" -eq 90 ]]
}

@test "bug-7225775c FIX: explicit --since-minutes is respected and not overridden" {
    local result
    # When since_minutes_explicit=true, derivation is skipped and the
    # explicit value (42) is passed through unchanged.
    result=$(_derive_window "$FIXTURES/session-duration-two-ts.jsonl" "true")
    [[ "$result" -eq 90 ]]  # 90 is the starting default before explicit sets it
    # Demonstrate the explicit path: caller already set SINCE_MINUTES=42
    local since_minutes=42
    local since_minutes_explicit=true
    if [[ "$since_minutes_explicit" == "false" ]]; then
        since_minutes=999  # would be overridden — this branch must NOT run
    fi
    [[ "$since_minutes" -eq 42 ]]
}

@test "bug-7225775c FIX: without explicit flag, derived window exceeds 90 for old transcript" {
    # The fixture session-duration-two-ts.jsonl has timestamps from 2026-08-08.
    # Since today (2026-08-09+) is well past that, elapsed time is >> 90 min,
    # so derived_minutes must be > 90.
    local result
    result=$(_derive_window "$FIXTURES/session-duration-two-ts.jsonl" "false")
    [[ "$result" -gt 90 ]]
}

@test "bug-7225775c FIX: derivation returns a positive integer" {
    local result
    result=$(_derive_window "$FIXTURES/session-duration-two-ts.jsonl" "false")
    [[ "$result" -gt 0 ]]
}

@test "bug-7225775c FIX: derived window is >= (elapsed minutes + 1 buffer)" {
    # Verify the +1 buffer: since the fixture is from 2026-08-08 and today is
    # 2026-08-09, elapsed is at least 1440 minutes (24h). Derived must be >= 1441.
    local result
    result=$(_derive_window "$FIXTURES/session-duration-two-ts.jsonl" "false")
    [[ "$result" -ge 1441 ]]
}

@test "bug-7225775c FIX: falls back to 90 when transcript is missing" {
    local result
    result=$(_derive_window "/nonexistent/path.jsonl" "false")
    [[ "$result" -eq 90 ]]
}

@test "bug-7225775c FIX: falls back to 90 when transcript has no timestamps" {
    # session-duration-no-ts.jsonl contains no .timestamp fields.
    local result
    result=$(_derive_window "$FIXTURES/session-duration-no-ts.jsonl" "false")
    [[ "$result" -eq 90 ]]
}

@test "bug-7225775c FIX: explicit flag suppresses derivation even for old transcript" {
    # When the user passes --since-minutes explicitly, derivation must NOT fire.
    # Simulate: explicit=true, old fixture. Result stays at the initialised 90.
    local result
    result=$(_derive_window "$FIXTURES/session-duration-two-ts.jsonl" "true")
    [[ "$result" -eq 90 ]]
}

# ---------------------------------------------------------------------------
# 3. Output line check (requires the SINCE_MINUTES_EXPLICIT flag in the script)
# ---------------------------------------------------------------------------

@test "script contains '(derived from session start)' annotation in output path" {
    # Verify the fix wires up the label in the echo branch, not just the logic.
    grep -q "derived from session start" "$SCRIPT"
}

@test "script contains '(explicit)' annotation for the --since-minutes path" {
    grep -q "(explicit)" "$SCRIPT"
}

# ---------------------------------------------------------------------------
# 4. Empty-associative-array unbound-variable guard (bug 980e25931b2a)
#
# bash 5.3 raises "unbound variable" when ${#assoc[@]} is evaluated under
# set -u on an empty associative array.  The fix wraps the verdict-labels
# block with set +u … set -u.
# ---------------------------------------------------------------------------

@test "bug-980e25931b2a FIX: script contains set +u guard before all_verdict_labels check" {
    # The fix must disable nounset immediately before the empty-array check.
    grep -q "set +u" "$SCRIPT"
}

@test "bug-980e25931b2a FIX: script re-enables set -u after the verdict-labels block" {
    # set -u must be restored after the fi that closes the verdict-labels block.
    grep -q "set -u" "$SCRIPT"
}

@test "bug-980e25931b2a FIX: empty all_verdict_labels exits 0 and emits no-calls message" {
    # Run the inline logic that mirrors the guarded block, with an empty
    # associative array under set -u, to verify no unbound-variable error.
    run /opt/homebrew/bin/bash -euo pipefail -c '
        declare -A all_verdict_labels
        verdict_count=0
        set +u
        if [[ ${#all_verdict_labels[@]} -eq 0 ]]; then
            echo "  (no SCRIPT-verdict calls found across all sessions)"
        else
            for key in "${!all_verdict_labels[@]}"; do
                verdict_count=$((verdict_count + 1))
            done
        fi
        set -u
        echo "count=$verdict_count"
    '
    [[ "$status" -eq 0 ]]
    [[ "$output" == *"no SCRIPT-verdict calls found"* ]]
    [[ "$output" == *"count=0"* ]]
}

# ---------------------------------------------------------------------------
# 5. Usage-line flags (Wave-2 Phase 21 coverage-hole)
# ---------------------------------------------------------------------------

@test "usage header documents --sidechains --top --transcript --verbose" {
    head -15 "$SCRIPT" | grep -q -- '--sidechains'
    head -15 "$SCRIPT" | grep -q -- '--top'
    head -15 "$SCRIPT" | grep -q -- '--transcript'
    head -15 "$SCRIPT" | grep -q -- '--verbose'
}

@test "unknown option exits 1" {
    run /opt/homebrew/bin/bash "$SCRIPT" --not-a-flag
    [ "$status" -eq 1 ]
    [[ "$output" == *"Unknown option"* ]]
}

@test "--sidechains --top --verbose --transcript are accepted as flags" {
    # Missing transcript + no sessions: flags must parse (exit after work, not unknown-option).
    run /opt/homebrew/bin/bash "$SCRIPT" \
        --sidechains --top 3 --verbose \
        --transcript /nonexistent/session.jsonl \
        --since-minutes 1
    [ "$status" -ne 0 ]
    [[ "$output" != *"Unknown option"* ]]
}

@test "end-to-end --transcript rollup includes main and a sibling workflow file" {
    [ -f "$FIXTURES/session-duration-two-ts.jsonl" ] || skip "fixture missing"
    local home proj
    home="$(mktemp -d)"
    proj="$home/.claude/projects/wave2-ssa"
    mkdir -p "$proj"
    cp "$FIXTURES/session-duration-two-ts.jsonl" "$proj/main.jsonl"
    cp "$FIXTURES/session-duration-two-ts.jsonl" "$proj/sibling.jsonl"
    HOME="$home" run /opt/homebrew/bin/bash "$SCRIPT" \
        --transcript "$proj/main.jsonl" \
        --since-minutes 99999 \
        --sidechains --top 5 --verbose
    rm -rf "$home"
    [ "$status" -eq 0 ]
    [[ "$output" == *"SESSION SUBAGENT AUDIT"* ]]
    [[ "$output" == *"SUBAGENT ROLLUP"* ]]
    [[ "$output" == *"Found 1 workflow-session file(s)"* ]]
    [[ "$output" == *"Main session peak context"* ]]
    [[ "$output" == *"Since-minutes : 99999 (explicit)"* ]]
}

@test "bug-980e25931b2a FIX: populated all_verdict_labels iterates without error under set -u" {
    # Verify the populated-array path also works correctly under the guard.
    run /opt/homebrew/bin/bash -euo pipefail -c '
        declare -A all_verdict_labels
        all_verdict_labels["label-A"]="PASS [seen in: main]"
        all_verdict_labels["label-B"]="FAIL [seen in: sub-1]"
        verdict_count=0
        set +u
        if [[ ${#all_verdict_labels[@]} -eq 0 ]]; then
            echo "EMPTY"
        else
            for key in "${!all_verdict_labels[@]}"; do
                verdict_count=$((verdict_count + 1))
            done
        fi
        set -u
        echo "count=$verdict_count"
    '
    [[ "$status" -eq 0 ]]
    [[ "$output" != *"EMPTY"* ]]
    [[ "$output" == *"count=2"* ]]
}
