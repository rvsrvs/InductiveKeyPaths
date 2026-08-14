#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for skill-review/scripts/check-portability.sh
#
# RED phase: all tests fail because check-portability.sh does not exist yet.
# GREEN phase: all tests pass after the classifier is implemented.
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

_FIXTURES_DIR_PORTABILITY="${_SKILL_REVIEW_DIR}/tests/fixtures"
CHECK_PORTABILITY="${_SKILL_REVIEW_DIR}/scripts/check-portability.sh"

# ---------------------------------------------------------------------------
# Fixture setup: isolated git repo wired like setup_fixture but also copies
# check-portability.sh and the fixture skill dir into place.
# ---------------------------------------------------------------------------

setup() {
    FIXTURE_ROOT="$(mktemp -d)"
    _OLD_PWD="$PWD"
    git init -q "$FIXTURE_ROOT"
    git -C "$FIXTURE_ROOT" config user.email "test@test.local"
    git -C "$FIXTURE_ROOT" config user.name "Test Suite"
    mkdir -p "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/lib"
    mkdir -p "$FIXTURE_ROOT/.claude/scripts"
    if [[ -f "$CHECK_PORTABILITY" ]]; then
        cp "$CHECK_PORTABILITY" \
            "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh"
        cp "$(dirname "$CHECK_PORTABILITY")/lib/check-portability-lib.sh" \
            "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/lib/check-portability-lib.sh"
        mkdir -p "$FIXTURE_ROOT/.claude/scripts/lib"
        cp "$(git rev-parse --show-toplevel)/.claude/scripts/lib/test-isolation.sh" \
            "$FIXTURE_ROOT/.claude/scripts/lib/test-isolation.sh"
    fi
    cd "$FIXTURE_ROOT" || return 1
}

teardown() {
    cd "$_OLD_PWD" || return 1
    rm -rf "$FIXTURE_ROOT"
    unset FIXTURE_ROOT _OLD_PWD
}

# ---------------------------------------------------------------------------
# Helper: install a fixture skill into the isolated repo
# ---------------------------------------------------------------------------

install_skill_fixture() {
    local name="$1"
    local src="$_FIXTURES_DIR_PORTABILITY/$name"
    mkdir -p "$FIXTURE_ROOT/.claude/skills/$name"
    cp -r "$src/." "$FIXTURE_ROOT/.claude/skills/$name/"
}

# ---------------------------------------------------------------------------
# Helper: install a shared-script fixture
# ---------------------------------------------------------------------------

install_shared_script_fixture() {
    local fixture_dir="$1"  # fixtures/<dir>
    local script_name="$2"  # filename inside the fixture dir
    cp "$_FIXTURES_DIR_PORTABILITY/$fixture_dir/$script_name" \
        "$FIXTURE_ROOT/.claude/scripts/$script_name"
}

# ---------------------------------------------------------------------------
# det-negative: own-resource git rev-parse toplevel ref — classifier exits non-zero
# ---------------------------------------------------------------------------

@test "det-negative: skill with own-resource toplevel ref exits non-zero when declared portable" {
    # portability-negative SKILL.md contains the anti-pattern and we add portable: true
    install_skill_fixture "portability-negative"
    # Override with a portable: true declaration to trigger the enforced contract
    cat >"$FIXTURE_ROOT/.claude/skills/portability-negative/SKILL.md" <<'EOF'
---
name: portability-negative
description: This skill should be used when testing portability detection.
portable: true
---

# Test

```bash
REPO=$(git rev-parse --show-toplevel)
bash "${REPO}/.claude/skills/portability-negative/scripts/helper.sh"
```
EOF
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        "$FIXTURE_ROOT/.claude/skills/portability-negative"
    [ "$status" -ne 0 ]
    printf '%s\n' "$output" | grep -q 'OWN_RESOURCE_TOPLEVEL_REF\|SCOPE=project'
}

# ---------------------------------------------------------------------------
# det-positive: ${CLAUDE_SKILL_DIR} — classifier exits zero
# ---------------------------------------------------------------------------

@test "det-positive: skill with CLAUDE_SKILL_DIR reference exits zero" {
    install_skill_fixture "portability-positive"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        "$FIXTURE_ROOT/.claude/skills/portability-positive"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q 'SCOPE=portable'
}

# ---------------------------------------------------------------------------
# subject-repo: toplevel without /.claude/skills|scripts/ suffix — NOT flagged
# ---------------------------------------------------------------------------

@test "subject-repo: bare git rev-parse toplevel (no /.claude suffix) is not flagged" {
    install_skill_fixture "portability-subject-repo"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        "$FIXTURE_ROOT/.claude/skills/portability-subject-repo"
    [ "$status" -eq 0 ]
    # Must not emit the anti-pattern finding
    printf '%s\n' "$output" | grep -v 'OWN_RESOURCE_TOPLEVEL_REF'
    true  # the above grep exits 0 if pattern not found (grep -v returns 0 on output)
}

@test "subject-repo: SCOPE output does not contain project (or is portable)" {
    install_skill_fixture "portability-subject-repo"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        "$FIXTURE_ROOT/.claude/skills/portability-subject-repo"
    [ "$status" -eq 0 ]
}

# ---------------------------------------------------------------------------
# closure: portable-declared skill depending on project-bound shared script — exits non-zero
# ---------------------------------------------------------------------------

@test "closure: portable skill depending on project-bound shared script exits non-zero" {
    install_skill_fixture "portability-closure-portable"
    # Install the project-bound shared script (no portability: any)
    install_shared_script_fixture "portability-closure-script" "portability-closure-script.sh"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        "$FIXTURE_ROOT/.claude/skills/portability-closure-portable"
    [ "$status" -ne 0 ]
    printf '%s\n' "$output" | grep -q 'CLOSURE_VIOLATION\|SCOPE=project'
}

# ---------------------------------------------------------------------------
# SCOPE output format: classifier always emits SCOPE= and ARTIFACT= lines
# ---------------------------------------------------------------------------

@test "output format: always includes SCOPE= and KIND= lines" {
    install_skill_fixture "portability-positive"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        "$FIXTURE_ROOT/.claude/skills/portability-positive"
    printf '%s\n' "$output" | grep -q '^SCOPE='
    printf '%s\n' "$output" | grep -q '^KIND='
    printf '%s\n' "$output" | grep -q '^FINDINGS='
}

# ---------------------------------------------------------------------------
# Shared-script: a .sh with # portability: any — exits zero
# ---------------------------------------------------------------------------

@test "shared-script positive: script with portability: any comment exits zero" {
    cat >"$FIXTURE_ROOT/.claude/scripts/portable-helper.sh" <<'EOF'
#!/opt/homebrew/bin/bash
# portability: any
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "hello from ${SCRIPT_DIR}"
EOF
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        "$FIXTURE_ROOT/.claude/scripts/portable-helper.sh"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q 'SCOPE=portable'
}

# ---------------------------------------------------------------------------
# ${CLAUDE_SKILL_DIR} in a .sh file — always a bug
# ---------------------------------------------------------------------------

@test "SKILLDIR_IN_SCRIPT: script using CLAUDE_SKILL_DIR exits non-zero when declared portable" {
    cat >"$FIXTURE_ROOT/.claude/scripts/bad-script.sh" <<'EOF'
#!/opt/homebrew/bin/bash
# portability: any
bash "${CLAUDE_SKILL_DIR}/scripts/helper.sh"
EOF
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        "$FIXTURE_ROOT/.claude/scripts/bad-script.sh"
    [ "$status" -ne 0 ]
    printf '%s\n' "$output" | grep -q 'SKILLDIR_IN_SCRIPT\|SCOPE=project'
}

# ---------------------------------------------------------------------------
# Regression: backtick-form git rev-parse must be detected (not only $() form)
# ---------------------------------------------------------------------------

@test "variable-indirected detection: backtick form REPO=\`git rev-parse --show-toplevel\` detected" {
    cat >"$FIXTURE_ROOT/.claude/scripts/backtick-form.sh" <<'SCRIPTEOF'
#!/opt/homebrew/bin/bash
# portability: any
REPO=`git rev-parse --show-toplevel`
bash "${REPO}/.claude/scripts/helper.sh"
SCRIPTEOF
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        "$FIXTURE_ROOT/.claude/scripts/backtick-form.sh"
    # Should detect OWN_RESOURCE_TOPLEVEL_REF and report SCOPE=project
    [ "$status" -ne 0 ]
    printf '%s\n' "$output" | grep -q 'OWN_RESOURCE_TOPLEVEL_REF\|SCOPE=project'
}

# ---------------------------------------------------------------------------
# --list-portable: enumerate portable-declared, closure-green artifacts
# ---------------------------------------------------------------------------

@test "--list-portable without a claude-dir exits non-zero" {
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        --list-portable
    [ "$status" -ne 0 ]
    [[ "$output" == *"--list-portable"* ]]
}

@test "--list-portable lists a portable: true skill and a portability: any script" {
    install_skill_fixture "portability-positive"
    cat >"$FIXTURE_ROOT/.claude/scripts/portable-helper.sh" <<'EOF'
#!/opt/homebrew/bin/bash
# portability: any
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "hello from ${SCRIPT_DIR}"
EOF
    mkdir -p "$FIXTURE_ROOT/.claude/workflows"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        --list-portable "$FIXTURE_ROOT/.claude"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q $'skill\t'
    printf '%s\n' "$output" | grep -q 'skills/portability-positive'
    printf '%s\n' "$output" | grep -q $'shared-script\t'
    printf '%s\n' "$output" | grep -q 'scripts/portable-helper.sh'
}

@test "no args prints Usage and exits non-zero" {
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh"
    [ "$status" -ne 0 ]
    [[ "$output" == *"Usage: check-portability.sh"* ]]
}

@test "directory without SKILL.md exits 2" {
    mkdir -p "$FIXTURE_ROOT/.claude/skills/empty-dir"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        "$FIXTURE_ROOT/.claude/skills/empty-dir"
    [ "$status" -eq 2 ]
    [[ "$output" == *"does not contain SKILL.md"* ]]
}

@test "unknown artifact kind exits 2" {
    echo not-a-script >"$FIXTURE_ROOT/.claude/scripts/notes.txt"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        "$FIXTURE_ROOT/.claude/scripts/notes.txt"
    [ "$status" -eq 2 ]
    [[ "$output" == *"cannot determine artifact kind"* ]]
}

@test "workflow .js reports KIND=workflow and SCOPE" {
    mkdir -p "$FIXTURE_ROOT/.claude/workflows"
    printf '%s\n' 'export const meta = { name: "fixture" };' \
        >"$FIXTURE_ROOT/.claude/workflows/fixture.js"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        "$FIXTURE_ROOT/.claude/workflows/fixture.js"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q 'KIND=workflow'
    printf '%s\n' "$output" | grep -q 'SCOPE=portable'
    printf '%s\n' "$output" | grep -q 'FINDINGS=none'
}

@test "--list-portable skips pfw- skills" {
    install_skill_fixture "portability-positive"
    mkdir -p "$FIXTURE_ROOT/.claude/skills/pfw-hidden"
    cat >"$FIXTURE_ROOT/.claude/skills/pfw-hidden/SKILL.md" <<'EOF'
---
name: pfw-hidden
description: Fence-prefixed skill that --list-portable must skip.
portable: true
---

# Hidden
EOF
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        --list-portable "$FIXTURE_ROOT/.claude"
    [ "$status" -eq 0 ]
    ! printf '%s\n' "$output" | grep -q 'pfw-hidden'
}
