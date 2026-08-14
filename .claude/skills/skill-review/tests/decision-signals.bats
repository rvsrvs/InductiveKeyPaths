#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for the decision-signal detector in skill-review/scripts/decision-signals.sh.
# The detector is advisory (D3): it always exits 0 and never blocks. A signal-rich
# fixture must recommend a transform (promote|extract); a signal-poor fixture must
# recommend keep. Both directions — true-positive and true-negative — are covered.
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() { setup_fixture; }
teardown() { teardown_fixture; }

# ---------------------------------------------------------------------------
# Advisory contract: always exits 0.
# ---------------------------------------------------------------------------

@test "advisory: signal-rich fixture exits 0 (never blocks)" {
    install_fixture "signal-rich-skill"
    run "$BREW_BASH" "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/decision-signals.sh" "signal-rich-skill"
    [ "$status" -eq 0 ]
}

@test "advisory: signal-poor fixture exits 0 (never blocks)" {
    install_fixture "signal-poor-skill"
    run "$BREW_BASH" "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/decision-signals.sh" "signal-poor-skill"
    [ "$status" -eq 0 ]
}

# ---------------------------------------------------------------------------
# Positive direction: signal-rich fixture recommends a transform.
# ---------------------------------------------------------------------------

@test "positive: signal-rich fixture recommends extract (no agent fan-out)" {
    install_fixture "signal-rich-skill"
    run decision_field "signal-rich-skill" "RECOMMENDATION"
    [ "$status" -eq 0 ]
    [ "$output" = "extract" ]
}

@test "positive: signal-rich fixture matches at least two signals" {
    install_fixture "signal-rich-skill"
    run decision_field "signal-rich-skill" "SIGNAL_COUNT"
    [ "$status" -eq 0 ]
    [ "$output" -ge 2 ]
}

# ---------------------------------------------------------------------------
# Negative direction: signal-poor fixture recommends keep.
# ---------------------------------------------------------------------------

@test "negative: signal-poor fixture recommends keep" {
    install_fixture "signal-poor-skill"
    run decision_field "signal-poor-skill" "RECOMMENDATION"
    [ "$status" -eq 0 ]
    [ "$output" = "keep" ]
}

@test "negative: signal-poor fixture matches fewer than two signals" {
    install_fixture "signal-poor-skill"
    run decision_field "signal-poor-skill" "SIGNAL_COUNT"
    [ "$status" -eq 0 ]
    [ "$output" -lt 2 ]
}
