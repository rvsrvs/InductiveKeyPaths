#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for skill-review/scripts/check-rule-families-sync.sh
#
# Verifies that the script correctly detects sync and drift between the
# references/rules/ directory and the RULE_FAMILIES keys declared in
# skill-review.js and skill-review.rhai.
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

# The expected rule family keys present in references/rules/ (one per .md file).
EXPECTED_KEYS=(
    structure
    sdo
    body-style
    body-content
    interface
    resources
    graphy-ness
    scriptability
    decomposition
    verification-trigger
    portability
    test-coverage
    plan-projection-sync
)

# ---------------------------------------------------------------------------
# Fixture: isolated git repo with all sync-target files
# ---------------------------------------------------------------------------

setup() {
    FIXTURE_ROOT="$(mktemp -d)"
    _OLD_PWD="$PWD"
    git init -q "$FIXTURE_ROOT"
    git -C "$FIXTURE_ROOT" config user.email "test@test.local"
    git -C "$FIXTURE_ROOT" config user.name "Test Suite"
    mkdir -p "$FIXTURE_ROOT/.claude/skills/skill-review/references/rules"
    mkdir -p "$FIXTURE_ROOT/.claude/skills/skill-review/scripts"
    mkdir -p "$FIXTURE_ROOT/.claude/workflows"
    mkdir -p "$FIXTURE_ROOT/.grok/workflows"
    # Copy the script into the fixture so BASH_SOURCE self-location resolves
    # to the fixture's .claude/skills/skill-review/scripts/, so relative paths
    # (references/rules, ../../../workflows, etc.) navigate into the fixture.
    cp "$CHECK_SYNC" "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-rule-families-sync.sh"
    CHECK_SYNC_FIXTURE="$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-rule-families-sync.sh"
    cd "$FIXTURE_ROOT" || return 1
}

teardown() {
    cd "$_OLD_PWD" || return 1
    rm -rf "$FIXTURE_ROOT"
    unset FIXTURE_ROOT _OLD_PWD
}

# ---------------------------------------------------------------------------
# install_sync_fixture
#
# Writes a minimal well-formed fixture: 3 rule files in references/rules/,
# skill-review.js with matching RULE_FAMILIES keys, skill-review.rhai with
# matching rules strings.
# ---------------------------------------------------------------------------

install_sync_fixture() {
    # Three rule files
    for key in structure sdo body-style; do
        printf '# %s\n\nRule content for %s.\n' "$key" "$key" \
            >"$FIXTURE_ROOT/.claude/skills/skill-review/references/rules/${key}.md"
    done

    cat >"$FIXTURE_ROOT/.claude/workflows/skill-review.js" <<'EOF'
const RULE_FAMILIES = [
  { key: 'structure', title: 'Structure' },
  { key: 'sdo', title: 'Description (SDO)' },
  { key: 'body-style', title: 'Body style' },
]
EOF

    cat >"$FIXTURE_ROOT/.grok/workflows/skill-review.rhai" <<'EOF'
let RULE_FAMILIES = [
    #{ key: "structure",  title: "Structure" },
    #{ key: "sdo",        title: "Description (SDO)" },
    #{ key: "body-style", title: "Body style" },
];
EOF
}

# ---------------------------------------------------------------------------
# Sync: all three sources in lockstep
# ---------------------------------------------------------------------------

@test "in-sync fixture exits 0 and reports the rule-family count" {
    install_sync_fixture
    run "$BREW_BASH" "$CHECK_SYNC_FIXTURE"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^OK: 3 rule files in lockstep'
}

# ---------------------------------------------------------------------------
# Missing files: each omission must produce exit 1
# ---------------------------------------------------------------------------

@test "exits 1 when skill-review.js is missing" {
    install_sync_fixture
    rm "$FIXTURE_ROOT/.claude/workflows/skill-review.js"
    run "$BREW_BASH" "$CHECK_SYNC_FIXTURE"
    [ "$status" -eq 1 ]
}

@test "exits 1 when skill-review.rhai is missing" {
    install_sync_fixture
    rm "$FIXTURE_ROOT/.grok/workflows/skill-review.rhai"
    run "$BREW_BASH" "$CHECK_SYNC_FIXTURE"
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# Drift detection: missing rule file
# ---------------------------------------------------------------------------

@test "exits 1 when a rule file is missing for a declared key" {
    install_sync_fixture
    # Remove one of the three rule files — JS still declares it
    rm "$FIXTURE_ROOT/.claude/skills/skill-review/references/rules/sdo.md"
    run "$BREW_BASH" "$CHECK_SYNC_FIXTURE"
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# Drift detection: extra rule file with no matching key
# ---------------------------------------------------------------------------

@test "exits 1 when an extra rule file exists with no matching key" {
    install_sync_fixture
    # Add an extra rule file not listed in RULE_FAMILIES
    printf '# extra\n\nExtra rule content.\n' \
        >"$FIXTURE_ROOT/.claude/skills/skill-review/references/rules/extra.md"
    run "$BREW_BASH" "$CHECK_SYNC_FIXTURE"
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# Regression: real repo is in sync
# ---------------------------------------------------------------------------

@test "regression: real repo rule files match skill-review.js and skill-review.rhai keys" {
    # Phase 5 wiring landed: test-coverage is now in RULE_FAMILIES in both
    # skill-review.js and skill-review.rhai, so all three sources are in lockstep.
    REAL_REPO="$(cd "$_SKILL_REVIEW_DIR" && git rev-parse --show-toplevel)"
    run "$BREW_BASH" -c "cd '$REAL_REPO' && '$BREW_BASH' .claude/skills/skill-review/scripts/check-rule-families-sync.sh"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^OK:'
}

# ---------------------------------------------------------------------------
# Real repo: all ten expected rule files exist
# ---------------------------------------------------------------------------

@test "real repo has all expected rule files" {
    REAL_REPO="$(cd "$_SKILL_REVIEW_DIR" && git rev-parse --show-toplevel)"
    RULES_DIR="$REAL_REPO/.claude/skills/skill-review/references/rules"
    for key in "${EXPECTED_KEYS[@]}"; do
        [ -f "$RULES_DIR/${key}.md" ]
    done
}

@test "real repo has no extra rule files beyond the expected set" {
    REAL_REPO="$(cd "$_SKILL_REVIEW_DIR" && git rev-parse --show-toplevel)"
    RULES_DIR="$REAL_REPO/.claude/skills/skill-review/references/rules"
    count=0
    while IFS= read -r -d '' _f; do
        count=$((count + 1))
    done < <(find "$RULES_DIR" -maxdepth 1 -name '*.md' -print0)
    [ "$count" -eq "${#EXPECTED_KEYS[@]}" ]
}
