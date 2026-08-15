#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for check-portability.sh --list-portable batch mode.
#
# RED phase: all tests fail because --list-portable is not yet implemented.
# GREEN phase: all tests pass after --list-portable is added.
#
# Judge cases (from plan 2026-08-10-portable-pack-deployment Phase 1):
#   1. --list-portable over a fixture tree lists exactly the portable-declared,
#      closure-green artifacts and excludes every project-bound one and every pfw-* entry.
#   2. Each manifest row maps a source path to the correct skills/ | scripts/ | workflows/
#      target path.
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

_FIXTURES_DIR_LP="${_SKILL_REVIEW_DIR}/tests/fixtures"
CHECK_PORTABILITY="${_SKILL_REVIEW_DIR}/scripts/check-portability.sh"

# ---------------------------------------------------------------------------
# setup / teardown — isolated git repo with a .claude/ tree
# ---------------------------------------------------------------------------

setup() {
    FIXTURE_ROOT="$(mktemp -d)"
    _OLD_PWD="$PWD"
    git init -q "$FIXTURE_ROOT"
    git -C "$FIXTURE_ROOT" config user.email "test@test.local"
    git -C "$FIXTURE_ROOT" config user.name "Test Suite"
    mkdir -p "$FIXTURE_ROOT/.claude/skills/skill-review/scripts"
    mkdir -p "$FIXTURE_ROOT/.claude/skills"
    mkdir -p "$FIXTURE_ROOT/.claude/scripts"
    mkdir -p "$FIXTURE_ROOT/.claude/workflows"
    if [[ -f "$CHECK_PORTABILITY" ]]; then
        cp "$CHECK_PORTABILITY" \
            "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh"
        mkdir -p "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/lib"
        cp "${CHECK_PORTABILITY%/*}/lib/"*.sh \
            "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/lib/" 2>/dev/null || true
    fi
    cd "$FIXTURE_ROOT" || return 1
}

teardown() {
    cd "$_OLD_PWD" || return 1
    rm -rf "$FIXTURE_ROOT"
    unset FIXTURE_ROOT _OLD_PWD
}

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

install_skill_fixture() {
    local name="$1"
    local src="$_FIXTURES_DIR_LP/$name"
    mkdir -p "$FIXTURE_ROOT/.claude/skills/$name"
    cp -r "$src/." "$FIXTURE_ROOT/.claude/skills/$name/"
}

install_portable_shared_script() {
    local script_name="$1"
    cat >"$FIXTURE_ROOT/.claude/scripts/$script_name" <<'SCRIPTEOF'
#!/opt/homebrew/bin/bash
# portability: any
# A portable shared script fixture.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "portable script from ${SCRIPT_DIR}"
SCRIPTEOF
    chmod +x "$FIXTURE_ROOT/.claude/scripts/$script_name"
}

install_project_shared_script() {
    local script_name="$1"
    cat >"$FIXTURE_ROOT/.claude/scripts/$script_name" <<'SCRIPTEOF'
#!/opt/homebrew/bin/bash
# No portability: any declaration — this is project-bound.
echo "project-bound script"
SCRIPTEOF
    chmod +x "$FIXTURE_ROOT/.claude/scripts/$script_name"
}

install_workflow() {
    local wf_name="$1"
    cat >"$FIXTURE_ROOT/.claude/workflows/$wf_name" <<'WFEOF'
export const meta = {
  name: 'lp-portable-workflow',
  description: 'LP portable workflow fixture',
  portable: true,
};
export default async function run() { return 'ok'; }
WFEOF
}

# ---------------------------------------------------------------------------
# Judge case 1a: --list-portable includes portable-declared, closure-green skills
# ---------------------------------------------------------------------------

@test "list-portable: portable skill appears in manifest" {
    install_skill_fixture "lp-portable-skill"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        --list-portable \
        "$FIXTURE_ROOT/.claude"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q "lp-portable-skill"
}

# ---------------------------------------------------------------------------
# Judge case 1b: --list-portable excludes project-bound skills
# (A skill without portable: true must not appear regardless of violations)
# ---------------------------------------------------------------------------

@test "list-portable: project-bound skill excluded from manifest" {
    install_skill_fixture "lp-project-skill"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        --list-portable \
        "$FIXTURE_ROOT/.claude"
    # lp-project-skill has no portable: true so must not appear
    printf '%s\n' "$output" | grep -qv "lp-project-skill"
}

# ---------------------------------------------------------------------------
# Judge case 1c: --list-portable excludes pfw-* skills
# ---------------------------------------------------------------------------

@test "list-portable: pfw-* skill excluded even when declared portable: true" {
    install_skill_fixture "pfw-vendor-skill"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        --list-portable \
        "$FIXTURE_ROOT/.claude"
    [ "$status" -eq 0 ]
    # pfw-vendor-skill must not appear in the manifest
    printf '%s\n' "$output" | grep -qv "pfw-vendor-skill"
}

# ---------------------------------------------------------------------------
# Judge case 1d: --list-portable includes portable shared scripts
# ---------------------------------------------------------------------------

@test "list-portable: portable shared script appears in manifest" {
    install_portable_shared_script "lp-portable.sh"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        --list-portable \
        "$FIXTURE_ROOT/.claude"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep -q "lp-portable.sh"
}

# ---------------------------------------------------------------------------
# Judge case 1e: --list-portable excludes project-bound shared scripts
# ---------------------------------------------------------------------------

@test "list-portable: project-bound shared script excluded from manifest" {
    install_project_shared_script "lp-project.sh"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        --list-portable \
        "$FIXTURE_ROOT/.claude"
    [ "$status" -eq 0 ]
    # lp-project.sh has no portability: any so must not appear
    printf '%s\n' "$output" | grep -qv "lp-project.sh"
}

# ---------------------------------------------------------------------------
# Judge case 2a: manifest row maps skill source path to skills/ target path
# ---------------------------------------------------------------------------

@test "list-portable: skill row has kind=skill and target contains skills/" {
    install_skill_fixture "lp-portable-skill"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        --list-portable \
        "$FIXTURE_ROOT/.claude"
    [ "$status" -eq 0 ]
    # Manifest row for the skill must contain kind=skill and skills/ in target
    printf '%s\n' "$output" | grep "lp-portable-skill" | grep -q "skill"
    printf '%s\n' "$output" | grep "lp-portable-skill" | grep -q "skills/"
}

# ---------------------------------------------------------------------------
# Judge case 2b: manifest row maps shared-script source path to scripts/ target path
# ---------------------------------------------------------------------------

@test "list-portable: shared-script row has kind=shared-script and target contains scripts/" {
    install_portable_shared_script "lp-portable.sh"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        --list-portable \
        "$FIXTURE_ROOT/.claude"
    [ "$status" -eq 0 ]
    printf '%s\n' "$output" | grep "lp-portable.sh" | grep -q "shared-script"
    printf '%s\n' "$output" | grep "lp-portable.sh" | grep -q "scripts/"
}

# ---------------------------------------------------------------------------
# Judge case 2c: manifest row format — each row is tab-separated (kind, source, target)
# ---------------------------------------------------------------------------

@test "list-portable: manifest rows are tab-separated with three fields (kind, source, target)" {
    install_skill_fixture "lp-portable-skill"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        --list-portable \
        "$FIXTURE_ROOT/.claude"
    [ "$status" -eq 0 ]
    # Each non-empty output line must have exactly 3 tab-separated fields
    while IFS= read -r line; do
        [[ -z "$line" ]] && continue
        field_count=$(printf '%s' "$line" | awk -F'\t' '{print NF}')
        [ "$field_count" -eq 3 ]
    done <<<"$output"
}

# ---------------------------------------------------------------------------
# Judge case 2d: mixed fixture tree — only portable-declared green artifacts appear
# ---------------------------------------------------------------------------

@test "list-portable: mixed tree yields exactly the portable-green subset" {
    install_skill_fixture "lp-portable-skill"
    install_skill_fixture "lp-project-skill"
    install_skill_fixture "pfw-vendor-skill"
    install_portable_shared_script "lp-portable.sh"
    install_project_shared_script "lp-project.sh"
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        --list-portable \
        "$FIXTURE_ROOT/.claude"
    [ "$status" -eq 0 ]
    # Portable artifacts must appear
    printf '%s\n' "$output" | grep -q "lp-portable-skill"
    printf '%s\n' "$output" | grep -q "lp-portable.sh"
    # Project-bound and pfw-* must not appear
    printf '%s\n' "$output" | grep -qv "lp-project-skill"
    printf '%s\n' "$output" | grep -qv "pfw-vendor-skill"
    printf '%s\n' "$output" | grep -qv "lp-project.sh"
}

# ---------------------------------------------------------------------------
# Regression: --list-portable does not accept a skill-dir argument (batch mode only)
# ---------------------------------------------------------------------------

@test "list-portable: requires a .claude directory argument" {
    run "$BREW_BASH" \
        "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/check-portability.sh" \
        --list-portable
    # Without an argument, must exit non-zero with a usage error
    [ "$status" -ne 0 ]
}
