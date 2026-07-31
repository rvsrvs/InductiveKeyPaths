#!/usr/bin/env bats
# Tests for the scriptability signal in skill-review/scripts/skill-signals.sh —
# the dual of graphy-ness. A positive fixture (un-extracted mechanism run) must
# fire; a negative (judgment/MCP/consent-gated) fixture must stay silent.
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() { setup_fixture; }
teardown() { teardown_fixture; }

# ---------------------------------------------------------------------------
# Positive fixture: fires
# ---------------------------------------------------------------------------

@test "positive fixture: scriptability run fires (>= 2 contiguous mechanism steps)" {
    install_fixture "scriptable-skill"
    run scriptability_run "scriptable-skill"
    [ "$status" -eq 0 ]
    [ "$output" -ge 2 ]
}

# ---------------------------------------------------------------------------
# Negative fixture: stays silent (no false positive)
# ---------------------------------------------------------------------------

@test "negative fixture: judgment/MCP/consent-gated steps stay silent" {
    install_fixture "judgment-skill"
    run scriptability_run "judgment-skill"
    [ "$status" -eq 0 ]
    [ "$output" -eq 0 ]
}

# ---------------------------------------------------------------------------
# Regression: the Phase 2–4 extracted skills report clean scriptability
# (closes the transformer → detector loop from Decision D2).
# ---------------------------------------------------------------------------

@test "extracted git-commit reports clean scriptability (0)" {
    REPO="$(cd "$_SKILL_REVIEW_DIR" && git rev-parse --show-toplevel)"
    run "$BREW_BASH" -c "cd '$REPO' && "$BREW_BASH" .claude/skills/skill-review/scripts/skill-signals.sh git-commit"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^SCRIPTABILITY_RUN=0$'
}

@test "extracted gh-pr-merge reports clean scriptability (0)" {
    REPO="$(cd "$_SKILL_REVIEW_DIR" && git rev-parse --show-toplevel)"
    run "$BREW_BASH" -c "cd '$REPO' && "$BREW_BASH" .claude/skills/skill-review/scripts/skill-signals.sh gh-pr-merge"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^SCRIPTABILITY_RUN=0$'
}
