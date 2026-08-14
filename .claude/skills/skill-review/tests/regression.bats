#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Slow regression markers — run against real production skills to verify the
# signal script handles them correctly.  NOT included in run-tests.sh because
# each test takes ~20-25 s (Vale + shellcheck on large SKILL.md files).
# Run manually: bats tests/regression.bats
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() { setup_fixture; }
teardown() { teardown_fixture; }

# ---------------------------------------------------------------------------
# Regression: extracted skills report expected scriptability values.
# (closes the transformer → detector loop from Decision D2 in the 2026-07
# skill-signals extraction plan)
# ---------------------------------------------------------------------------

@test "extracted git-commit reports clean scriptability (0)" {
    REPO="$(cd "$_SKILL_REVIEW_DIR" && git rev-parse --show-toplevel)"
    run "$BREW_BASH" -c "cd '$REPO' && $BREW_BASH .claude/skills/skill-review/scripts/skill-signals.sh git-commit"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^SCRIPTABILITY_RUN=0$'
}

@test "regression marker: gh-pr-merge SCRIPTABILITY_RUN (regressed from 0 to 1 — needs extraction)" {
    # SCRIPTABILITY_RUN was 0 when gh-pr-merge was first extracted; it has since
    # accumulated 1 un-extracted mechanism step.  This test documents the current
    # regressed value so any future change (toward 0 = fixed, or higher = worse)
    # is caught.  To fix: run /script-extract on gh-pr-merge targeting this step:
    #
    #   Step 1 — prerequisite gate: inline `gh auth status` raw query drives the
    #             SCRIPTABILITY_RUN=1 count (script calls like assert-bot-identity.sh
    #             are exempted by the detection algorithm and do not contribute).
    #             Extract to a verify-merge-prereqs.sh script under gh-pr-merge/scripts/.
    #
    # NOTE: Steps 4 and 5 (plan-tag-on-merge.sh and post-merge-sync.sh) are general
    # scriptability extraction candidates but do NOT drive this signal — the algorithm
    # exempts .claude/scripts/*.sh and skills/*/scripts/*.sh calls from the count.
    REPO="$(cd "$_SKILL_REVIEW_DIR" && git rev-parse --show-toplevel)"
    run "$BREW_BASH" -c "cd '$REPO' && $BREW_BASH .claude/skills/skill-review/scripts/skill-signals.sh gh-pr-merge"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^SCRIPTABILITY_RUN=1$'
}

@test "regression marker: plan-brainstorm NUMBERED_LIST_MAXRUN=8 (checklist in references/process.md detected)" {
    # The 8-item process checklist was extracted from plan-brainstorm/SKILL.md body
    # to references/process.md.  This test confirms the signal still fires (= 8)
    # after extraction — verifying that the references/ scan path works.
    # To fix: shorten the checklist or split into shorter sub-lists.
    REPO="$(cd "$_SKILL_REVIEW_DIR" && git rev-parse --show-toplevel)"
    run "$BREW_BASH" -c "cd '$REPO' && $BREW_BASH .claude/skills/skill-review/scripts/skill-signals.sh plan-brainstorm"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^NUMBERED_LIST_MAXRUN=8$'
}
