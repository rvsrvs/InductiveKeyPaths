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

@test "regression marker: gh-pr-merge SCRIPTABILITY_RUN (regressed from 0 to 1 — needs extraction)" {
    # SCRIPTABILITY_RUN was 0 when gh-pr-merge was first extracted; it has since
    # accumulated 1 un-extracted mechanism step.  This test documents the current
    # regressed value so any future change (toward 0 = fixed, or higher = worse)
    # is caught.  To fix: run /script-extract on gh-pr-merge targeting these steps:
    #
    #   Step 1 — prerequisite gate: inline `gh auth status` + `assert-bot-identity.sh`
    #             invocation; pure mechanism with no judgment — extract to a
    #             verify-merge-prereqs.sh script under gh-pr-merge/scripts/.
    #
    #   Step 4 — tag dispatch: `plan-tag-on-merge.sh` invocation + output parsing
    #             (KEY=value verdict block); pure mechanism dispatch — extract to a
    #             push-tag-on-merge.sh script under gh-pr-merge/scripts/.
    #
    #   Step 5 — post-merge resync: `post-merge-sync.sh` invocation + output parsing
    #             (KEY=value verdict block); pure mechanism dispatch — extract to a
    #             resync-after-merge.sh script (or reuse gh-pr-create's shared script).
    REPO="$(cd "$_SKILL_REVIEW_DIR" && git rev-parse --show-toplevel)"
    run "$BREW_BASH" -c "cd '$REPO' && "$BREW_BASH" .claude/skills/skill-review/scripts/skill-signals.sh gh-pr-merge"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^SCRIPTABILITY_RUN=1$'
}

# ---------------------------------------------------------------------------
# AGENT_DETERMINISM_HINTS
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# NUMBERED_LIST_MAXRUN
# ---------------------------------------------------------------------------

@test "regression marker: plan-brainstorm NUMBERED_LIST_MAXRUN=8 (checklist in references/process.md detected)" {
    # The 8-item process checklist was extracted from plan-brainstorm/SKILL.md body
    # to references/process.md.  This test confirms the signal still fires (= 8)
    # after extraction — verifying that the references/ scan path works.
    # To fix: shorten the checklist or split into shorter sub-lists.
    REPO="$(cd "$_SKILL_REVIEW_DIR" && git rev-parse --show-toplevel)"
    run "$BREW_BASH" -c "cd '$REPO' && "$BREW_BASH" .claude/skills/skill-review/scripts/skill-signals.sh plan-brainstorm"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^NUMBERED_LIST_MAXRUN=8$'
}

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
