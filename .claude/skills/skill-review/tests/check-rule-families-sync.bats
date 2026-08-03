#!/usr/bin/env bats
# Tests for skill-review/scripts/check-rule-families-sync.sh
#
# Verifies that the script correctly detects sync and drift across criteria.md,
# skill-review.js, and skill-review.rhai, and that meta-headings in criteria.md
# are correctly excluded from the comparison set.
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

# ---------------------------------------------------------------------------
# Fixture: isolated git repo with all three sync-target files
# ---------------------------------------------------------------------------

setup() {
    FIXTURE_ROOT="$(mktemp -d)"
    _OLD_PWD="$PWD"
    git init -q "$FIXTURE_ROOT"
    git -C "$FIXTURE_ROOT" config user.email "test@test.local"
    git -C "$FIXTURE_ROOT" config user.name "Test Suite"
    mkdir -p "$FIXTURE_ROOT/.claude/skills/skill-review/references"
    mkdir -p "$FIXTURE_ROOT/.claude/workflows"
    mkdir -p "$FIXTURE_ROOT/.grok/workflows"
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
# Writes three minimal files in lockstep: criteria.md with three rule ## headings,
# skill-review.js with matching RULE_FAMILIES titles, skill-review.rhai with
# matching rules strings.
# ---------------------------------------------------------------------------

install_sync_fixture() {
    cat >"$FIXTURE_ROOT/.claude/skills/skill-review/references/criteria.md" <<'EOF'
## Structure
## Description (SDO)
## Body style
EOF
    cat >"$FIXTURE_ROOT/.claude/workflows/skill-review.js" <<'EOF'
const RULE_FAMILIES = [
  { title: 'Structure', model: 'x' },
  { title: 'Description (SDO)', model: 'x' },
  { title: 'Body style', model: 'x' },
]
EOF
    cat >"$FIXTURE_ROOT/.grok/workflows/skill-review.rhai" <<'EOF'
let rules = [
  "Structure",
  "Description (SDO)",
  "Body style",
]
EOF
}

# ---------------------------------------------------------------------------
# Sync: all three in lockstep
# ---------------------------------------------------------------------------

@test "in-sync fixture exits 0 and reports the rule-family count" {
    install_sync_fixture
    run "$BREW_BASH" "$CHECK_SYNC"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^OK: 3 rule families in lockstep'
}

@test "meta headings in criteria.md are excluded from comparison" {
    install_sync_fixture
    # Append a known meta heading — must be filtered, leaving the 3 rule families in sync.
    printf '\n## Verdict and recommendation table\n' >>"$FIXTURE_ROOT/.claude/skills/skill-review/references/criteria.md"
    run "$BREW_BASH" "$CHECK_SYNC"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q '^OK: 3 rule families in lockstep'
}

# ---------------------------------------------------------------------------
# Missing files: each omission must produce exit 1
# ---------------------------------------------------------------------------

@test "exits 1 when criteria.md is missing" {
    install_sync_fixture
    rm "$FIXTURE_ROOT/.claude/skills/skill-review/references/criteria.md"
    run "$BREW_BASH" "$CHECK_SYNC"
    [ "$status" -eq 1 ]
}

@test "exits 1 when skill-review.js is missing" {
    install_sync_fixture
    rm "$FIXTURE_ROOT/.claude/workflows/skill-review.js"
    run "$BREW_BASH" "$CHECK_SYNC"
    [ "$status" -eq 1 ]
}

@test "exits 1 when skill-review.rhai is missing" {
    install_sync_fixture
    rm "$FIXTURE_ROOT/.grok/workflows/skill-review.rhai"
    run "$BREW_BASH" "$CHECK_SYNC"
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# Drift detection
# ---------------------------------------------------------------------------

@test "exits 1 when criteria.md has a rule JS and rhai do not have" {
    install_sync_fixture
    printf '## Verification\n' >>"$FIXTURE_ROOT/.claude/skills/skill-review/references/criteria.md"
    run "$BREW_BASH" "$CHECK_SYNC"
    [ "$status" -eq 1 ]
}

@test "exits 1 when criteria.md and JS are in different order" {
    install_sync_fixture
    # Rewrite criteria.md with reversed order.
    cat >"$FIXTURE_ROOT/.claude/skills/skill-review/references/criteria.md" <<'EOF'
## Body style
## Description (SDO)
## Structure
EOF
    run "$BREW_BASH" "$CHECK_SYNC"
    [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# Regression: real repo is in sync
# ---------------------------------------------------------------------------

@test "regression: real repo criteria.md, skill-review.js, and skill-review.rhai are in lockstep" {
    REAL_REPO="$(cd "$_SKILL_REVIEW_DIR" && git rev-parse --show-toplevel)"
    run "$BREW_BASH" -c "cd '$REAL_REPO' && '$BREW_BASH' .claude/skills/skill-review/scripts/check-rule-families-sync.sh"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -qE '^OK: [0-9]+ rule families in lockstep'
}
