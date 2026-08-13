#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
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

# Regression tests for real production skills are in regression.bats (slow — not
# included in run-tests.sh to keep this suite within the TESTS_PASS timeout).

# ---------------------------------------------------------------------------
# AGENT_DETERMINISM_HINTS
# ---------------------------------------------------------------------------

@test "AGENT_DETERMINISM_HINTS positive: deterministic dispatch language fires (>= 1)" {
    install_fixture "det-positive"
    run agent_determinism_hints "det-positive"
    [ "$status" -eq 0 ]
    [ "${output:-0}" -ge 1 ]
}

@test "AGENT_DETERMINISM_HINTS negative: judgment keyword cancels deterministic hit (= 0)" {
    install_fixture "det-negative"
    run agent_determinism_hints "det-negative"
    [ "$status" -eq 0 ]
    [ "${output:-0}" -eq 0 ]
}

# ---------------------------------------------------------------------------
# PORTABILITY_SELF_TOPLEVEL_REFS
# ---------------------------------------------------------------------------

@test "PORTABILITY_SELF_TOPLEVEL_REFS positive: own-resource toplevel ref counts >= 1" {
    install_fixture "portability-negative"
    # portability-negative fixture has the anti-pattern in its SKILL.md body
    run portability_self_toplevel_refs "portability-negative"
    [ "$status" -eq 0 ]
    [ "${output:-0}" -ge 1 ]
}

@test "PORTABILITY_SELF_TOPLEVEL_REFS negative: CLAUDE_SKILL_DIR fixture counts 0" {
    install_fixture "portability-positive"
    run portability_self_toplevel_refs "portability-positive"
    [ "$status" -eq 0 ]
    [ "${output:-0}" -eq 0 ]
}

# ---------------------------------------------------------------------------
# PORTABILITY_SKILLDIR_IN_SCRIPT
# ---------------------------------------------------------------------------

@test "PORTABILITY_SKILLDIR_IN_SCRIPT positive: fixture with CLAUDE_SKILL_DIR in .sh counts >= 1" {
    install_fixture "portability-negative"
    # Install a bundled script containing ${CLAUDE_SKILL_DIR}
    mkdir -p "$FIXTURE_ROOT/.claude/skills/portability-negative/scripts"
    cat >"$FIXTURE_ROOT/.claude/skills/portability-negative/scripts/bad.sh" <<'EOF'
#!/opt/homebrew/bin/bash
bash "${CLAUDE_SKILL_DIR}/scripts/helper.sh"
EOF
    run portability_skilldir_in_script "portability-negative"
    [ "$status" -eq 0 ]
    [ "${output:-0}" -ge 1 ]
}

@test "PORTABILITY_SKILLDIR_IN_SCRIPT negative: fixture using BASH_SOURCE counts 0" {
    install_fixture "portability-positive"
    run portability_skilldir_in_script "portability-positive"
    [ "$status" -eq 0 ]
    [ "${output:-0}" -eq 0 ]
}

# ---------------------------------------------------------------------------
# PLAN_PROJECTION_DIRECT_WRITE_HITS / PLAN_PROJECTION_REGEN_HITS /
# PLAN_PROJECTION_SYNC_HITS
# ---------------------------------------------------------------------------

@test "plan-projection-sync anti-pattern: direct write + regen, no interposed sync" {
    install_fixture "plan-projection-sync-negative"
    run plan_projection_direct_write "plan-projection-sync-negative"
    [ "$status" -eq 0 ]
    [ "${output:-0}" -ge 1 ]
    run plan_projection_regen_hits "plan-projection-sync-negative"
    [ "$status" -eq 0 ]
    [ "${output:-0}" -ge 1 ]
    run plan_projection_sync_hits "plan-projection-sync-negative"
    [ "$status" -eq 0 ]
    [ "${output:-0}" -eq 0 ]
}

@test "plan-projection-sync correct ordering: direct write + interposed sync + regen" {
    install_fixture "plan-projection-sync-positive"
    run plan_projection_direct_write "plan-projection-sync-positive"
    [ "$status" -eq 0 ]
    [ "${output:-0}" -ge 1 ]
    run plan_projection_regen_hits "plan-projection-sync-positive"
    [ "$status" -eq 0 ]
    [ "${output:-0}" -ge 1 ]
    run plan_projection_sync_hits "plan-projection-sync-positive"
    [ "$status" -eq 0 ]
    [ "${output:-0}" -ge 1 ]
}

@test "plan-projection-sync negation cue: forbidding hand-edit does not count as a direct-write hit" {
    mkdir -p "$FIXTURE_ROOT/.claude/skills/plan-projection-sync-forbid"
    cat >"$FIXTURE_ROOT/.claude/skills/plan-projection-sync-forbid/SKILL.md" <<'EOF'
---
name: plan-projection-sync-forbid
description: This skill should be used when testing that a negated hand-edit warning is not flagged.
---

# Plan-Projection Sync Forbid Fixture

Do not hand-edit `plans/my-plan.md` directly with the Edit tool — regenerate the projection
instead via `plan-project.sh`.
EOF
    run plan_projection_direct_write "plan-projection-sync-forbid"
    [ "$status" -eq 0 ]
    [ "${output:-0}" -eq 0 ]
}

# ---------------------------------------------------------------------------
# DESCRIPTION_TRIGGER_DENSITY
# ---------------------------------------------------------------------------

@test "DESCRIPTION_TRIGGER_DENSITY: conformant description fires >= 1" {
    install_fixture "det-positive"
    run description_trigger_density "det-positive"
    [ "$status" -eq 0 ]
    [ "${output:-0}" -ge 1 ]
}

@test "DESCRIPTION_TRIGGER_DENSITY: capability description fires 0" {
    install_fixture "capability-desc"
    run description_trigger_density "capability-desc"
    [ "$status" -eq 0 ]
    [ "${output:-0}" -eq 0 ]
}

@test "DESCRIPTION_TRIGGER_DENSITY regression: skill-review itself >= 1" {
    # Read the description field directly from SKILL.md to avoid running
    # skill-signals.sh skill-review (which triggers recursive test execution
    # and hits the timeout, causing TESTS_PASS=0 for skill-review itself).
    desc=$(sed -n '/^description:/s/^description:[[:space:]]*//p' "$_SKILL_REVIEW_DIR/SKILL.md")
    count=$(printf '%s' "$desc" | grep -c -iE '(This skill should be used when|when the user (asks|requests|wants|says|types)|when asked to)' || true)
    [ "${count:-0}" -ge 1 ]
}

# ---------------------------------------------------------------------------
# TESTS_RUNNER_EXISTS / TESTS_PASS / SCRIPTS_WITHOUT_TESTS
# ---------------------------------------------------------------------------

@test "TESTS_RUNNER_EXISTS=1 for passing-suite fixture (has a runner)" {
    # Uses the fixture rather than skill-review itself to avoid recursive test
    # execution: skill-signals.sh on skill-review would trigger run-tests.sh,
    # which re-enters this bats suite, causing infinite process spawning.
    install_fixture_full "passing-suite"
    run tests_runner_exists "passing-suite"
    [ "$status" -eq 0 ]
    [ "$output" = "1" ]
}

@test "TESTS_PASS=1 for passing-suite fixture (suite passes)" {
    # Run against the passing-suite fixture rather than skill-review itself to avoid
    # recursive test execution (skill-review's suite calls skill-signals.sh on
    # skill-review which would re-run the suite, triggering infinite nesting).
    install_fixture_full "passing-suite"
    run tests_pass "passing-suite"
    [ "$status" -eq 0 ]
    [ "$output" = "1" ]
}

@test "SCRIPTS_WITHOUT_TESTS=0 for passing-suite fixture (all scripts covered)" {
    # Uses the fixture (helper.sh / helper.bats match by name) rather than
    # skill-review itself to avoid recursive test execution (same reason as
    # TESTS_RUNNER_EXISTS above).
    install_fixture_full "passing-suite"
    run scripts_without_tests "passing-suite"
    [ "$status" -eq 0 ]
    [ "$output" = "0" ]
}

@test "TESTS_PASS=0 for broken-suite fixture (suite fails by design)" {
    install_fixture_full "broken-suite"
    run tests_pass "broken-suite"
    [ "$status" -eq 0 ]
    [ "$output" = "0" ]
}
