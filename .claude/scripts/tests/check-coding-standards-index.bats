#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for check-coding-standards-index.sh

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    SCRIPT="$(git rev-parse --show-toplevel)/.claude/scripts/check-coding-standards-index.sh"
    FIXTURE="$(mktemp -d)"
}

teardown() {
    rm -rf "${FIXTURE}"
}

@test "live coding-standards tree passes" {
    run "${BREW_BASH}" "${SCRIPT}"
    [ "$status" -eq 0 ]
    [[ "$output" == *ok* ]]
}

@test "missing README line fails" {
    mkdir -p "${FIXTURE}/area"
    cat >"${FIXTURE}/area/README.md" <<'EOF'
# Area
- [Other](02-Other.md)
EOF
    echo '# One' >"${FIXTURE}/area/01-One.md"
    echo '# Two' >"${FIXTURE}/area/02-Other.md"
    run "${BREW_BASH}" "${SCRIPT}" --root "${FIXTURE}"
    [ "$status" -eq 1 ]
    [[ "$output" == *01-One.md* ]]
}

@test "complete tree passes; README need not list itself" {
    mkdir -p "${FIXTURE}/area"
    cat >"${FIXTURE}/area/README.md" <<'EOF'
# Area
- [One](01-One.md)
- [Two](02-Two.md)
EOF
    echo '# One' >"${FIXTURE}/area/01-One.md"
    echo '# Two' >"${FIXTURE}/area/02-Two.md"
    run "${BREW_BASH}" "${SCRIPT}" --root "${FIXTURE}"
    [ "$status" -eq 0 ]
}

@test "nested dir does not force listing every nested file" {
    mkdir -p "${FIXTURE}/area/nested"
    cat >"${FIXTURE}/area/README.md" <<'EOF'
# Area
- [One](01-One.md)
- [nested/](nested/)
EOF
    echo '# One' >"${FIXTURE}/area/01-One.md"
    echo '# Nested leaf not required in parent' >"${FIXTURE}/area/nested/01-Nested.md"
    run "${BREW_BASH}" "${SCRIPT}" --root "${FIXTURE}"
    [ "$status" -eq 0 ]
}
