#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
TESTS_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")" && pwd)"
SCRIPT="${TESTS_DIR}/../scripts/enumerate-skills.sh"

setup() {
    FIXTURE_ROOT="$(mktemp -d)"
    SKILLS_DIR="${FIXTURE_ROOT}/skills"
    mkdir -p "$SKILLS_DIR"
    _install_skill "$SKILLS_DIR/alpha"
    _install_skill "$SKILLS_DIR/bravo"
    _install_skill "$SKILLS_DIR/charlie" "portable: true"
    _install_skill "$SKILLS_DIR/pfw-vendor"
    _install_skill "$SKILLS_DIR/skill-review-sweep"
    mkdir -p "${SKILLS_DIR}/nested-host/tests/fixtures/fixture-skill"
    _install_skill "${SKILLS_DIR}/nested-host"
    _install_skill "${SKILLS_DIR}/nested-host/tests/fixtures/fixture-skill"
}

teardown() {
    rm -rf "$FIXTURE_ROOT"
}

_install_skill() {
    local dir="$1"
    local extra="${2:-}"
    mkdir -p "$dir"
    {
        echo "---"
        echo "name: $(basename "$dir")"
        echo "description: Fixture skill for enumerate-skills tests."
        if [[ -n "$extra" ]]; then
            echo "$extra"
        fi
        echo "---"
        echo
        echo "Body."
    } >"${dir}/SKILL.md"
}

@test "xor: no args exits non-zero" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -ne 0 ]
    [[ "$output" == *"XOR"* ]]
}

@test "xor: --all plus a name exits non-zero" {
    run "$BREW_BASH" "$SCRIPT" --all alpha
    [ "$status" -ne 0 ]
    [[ "$output" == *"XOR"* ]]
}

@test "all: omits pfw-*, fixtures, and skill-review-sweep" {
    run "$BREW_BASH" "$SCRIPT" --all --dir "$SKILLS_DIR"
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == $'TOTAL\t4' ]]
    [[ "${lines[1]}" == $'alpha\t'"${SKILLS_DIR}/alpha" ]]
    [[ "${lines[2]}" == $'bravo\t'"${SKILLS_DIR}/bravo" ]]
    [[ "${lines[3]}" == $'charlie\t'"${SKILLS_DIR}/charlie" ]]
    [[ "${lines[4]}" == $'nested-host\t'"${SKILLS_DIR}/nested-host" ]]
    [[ "$output" != *$'\npfw-vendor\t'* ]]
    [[ "$output" != *$'\nskill-review-sweep\t'* ]]
    [[ "$output" != *$'\nfixture-skill\t'* ]]
}

@test "named: pfw-* exits non-zero" {
    run "$BREW_BASH" "$SCRIPT" --dir "$SKILLS_DIR" pfw-vendor
    [ "$status" -ne 0 ]
    [[ "$output" == *"pfw-"* ]]
}

@test "named: missing name exits non-zero" {
    run "$BREW_BASH" "$SCRIPT" --dir "$SKILLS_DIR" does-not-exist
    [ "$status" -ne 0 ]
    [[ "$output" == *"not found"* || "$output" == *"missing"* ]]
}

@test "done: missing checkpoint is an empty subtract" {
    run "$BREW_BASH" "$SCRIPT" --all --dir "$SKILLS_DIR" --done "${FIXTURE_ROOT}/absent.md"
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == $'TOTAL\t4' ]]
}

@test "done: subtracts names and keeps remaining order stable" {
    DONE="${FIXTURE_ROOT}/done.md"
    printf 'bravo ready\ncharlie should-fix\n' >"$DONE"
    run "$BREW_BASH" "$SCRIPT" --all --dir "$SKILLS_DIR" --done "$DONE"
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == $'TOTAL\t2' ]]
    [[ "${lines[1]}" == $'alpha\t'"${SKILLS_DIR}/alpha" ]]
    [[ "${lines[2]}" == $'nested-host\t'"${SKILLS_DIR}/nested-host" ]]
    [[ "$output" != *$'\nbravo\t'* ]]
    [[ "$output" != *$'\ncharlie\t'* ]]
}

@test "help: --help exits 0" {
    run "$BREW_BASH" "$SCRIPT" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"Usage:"* ]]
}

@test "named: emits requested names in sorted order" {
    run "$BREW_BASH" "$SCRIPT" --dir "$SKILLS_DIR" charlie alpha
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == $'TOTAL\t2' ]]
    [[ "${lines[1]}" == $'alpha\t'"${SKILLS_DIR}/alpha" ]]
    [[ "${lines[2]}" == $'charlie\t'"${SKILLS_DIR}/charlie" ]]
}

@test "named: skill-review-sweep exits non-zero" {
    run "$BREW_BASH" "$SCRIPT" --dir "$SKILLS_DIR" skill-review-sweep
    [ "$status" -ne 0 ]
    [[ "$output" == *"skill-review-sweep"* ]]
}

@test "named: fixture path exits non-zero" {
    run "$BREW_BASH" "$SCRIPT" --dir "${SKILLS_DIR}/nested-host/tests/fixtures" fixture-skill
    [ "$status" -ne 0 ]
    [[ "$output" == *"fixture"* ]]
}

@test "all: --portable keeps only portable: true" {
    run "$BREW_BASH" "$SCRIPT" --all --dir "$SKILLS_DIR" --portable
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == $'TOTAL\t1' ]]
    [[ "${lines[1]}" == $'charlie\t'"${SKILLS_DIR}/charlie" ]]
    [[ "$output" != *$'\nalpha\t'* ]]
}

@test "all: --skip drops that name" {
    run "$BREW_BASH" "$SCRIPT" --all --dir "$SKILLS_DIR" --skip bravo
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == $'TOTAL\t3' ]]
    [[ "${lines[1]}" == $'alpha\t'"${SKILLS_DIR}/alpha" ]]
    [[ "${lines[2]}" == $'charlie\t'"${SKILLS_DIR}/charlie" ]]
    [[ "${lines[3]}" == $'nested-host\t'"${SKILLS_DIR}/nested-host" ]]
    [[ "$output" != *$'\nbravo\t'* ]]
}

@test "all: --skip is repeatable" {
    run "$BREW_BASH" "$SCRIPT" --all --dir "$SKILLS_DIR" --skip bravo --skip alpha
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == $'TOTAL\t2' ]]
    [[ "${lines[1]}" == $'charlie\t'"${SKILLS_DIR}/charlie" ]]
    [[ "${lines[2]}" == $'nested-host\t'"${SKILLS_DIR}/nested-host" ]]
}

@test "all: --changed keeps only dirty skills" {
    git -C "$FIXTURE_ROOT" init --quiet
    git -C "$FIXTURE_ROOT" add skills
    git -C "$FIXTURE_ROOT" \
        -c user.email=test@example.com \
        -c user.name=test \
        -c commit.gpgsign=false \
        commit --quiet -m init
    printf '\ndirty\n' >>"${SKILLS_DIR}/alpha/SKILL.md"
    run "$BREW_BASH" "$SCRIPT" --all --dir "$SKILLS_DIR" --changed
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == $'TOTAL\t1' ]]
    [[ "${lines[1]}" == $'alpha\t'"${SKILLS_DIR}/alpha" ]]
}

@test "flags: --portable --skip --changed require --all" {
    run "$BREW_BASH" "$SCRIPT" --dir "$SKILLS_DIR" --portable alpha
    [ "$status" -ne 0 ]
    [[ "$output" == *"only with --all"* ]]
    run "$BREW_BASH" "$SCRIPT" --dir "$SKILLS_DIR" --skip bravo alpha
    [ "$status" -ne 0 ]
    [[ "$output" == *"only with --all"* ]]
    run "$BREW_BASH" "$SCRIPT" --dir "$SKILLS_DIR" --changed alpha
    [ "$status" -ne 0 ]
    [[ "$output" == *"only with --all"* ]]
}
