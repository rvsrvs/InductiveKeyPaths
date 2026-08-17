#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
TESTS_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")" && pwd)"
SCRIPT="${TESTS_DIR}/../scripts/enumerate-bugs.sh"

setup() {
    FIXTURE_ROOT="$(mktemp -d)"
    STUB="${FIXTURE_ROOT}/enum-stub.sh"
    cat >"$STUB" <<'EOF'
#!/opt/homebrew/bin/bash
set -euo pipefail
# Emit plan-bug-enumerate.sh TSV: id, status, labels, title
cat <<'TSV'
aaa	open	kind:bug,priority:P2	Second
bbb	open	kind:bug	Untagged
ccc	open	kind:bug,priority:P0	First
ddd	open	kind:bug,priority:P2,needs-review	Also P2
fff	open	kind:bug,priority:P3	Last
TSV
EOF
    chmod +x "$STUB"
}

teardown() {
    rm -rf "$FIXTURE_ROOT"
}

@test "smoke: enumerate-bugs --help exits 0" {
    run "$BREW_BASH" "$SCRIPT" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"Usage:"* ]]
}

@test "behavior: missing enumerator path exits 1" {
    run "$BREW_BASH" "$SCRIPT" --enumerator "${FIXTURE_ROOT}/missing.sh"
    [ "$status" -eq 1 ]
    [[ "$output" == *"not found"* ]]
}

@test "behavior: unknown --priority exits 2" {
    run "$BREW_BASH" "$SCRIPT" --priority P9 --enumerator "$STUB"
    [ "$status" -eq 2 ]
    [[ "$output" == *"P0, P1, P2, or P3"* ]]
}

@test "behavior: sorts tagged bugs P0 then P2 then P3 and counts untagged" {
    run "$BREW_BASH" "$SCRIPT" --enumerator "$STUB"
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == $'TOTAL\t5' ]]
    [[ "${lines[1]}" == $'UNTAGGED\t1' ]]
    [[ "${lines[2]}" == $'ccc\tP0' ]]
    [[ "${lines[3]}" == $'aaa\tP2' ]]
    [[ "${lines[4]}" == $'ddd\tP2' ]]
    [[ "${lines[5]}" == $'fff\tP3' ]]
    [[ "$output" == *"Warning: 1 bug"* ]]
}

@test "behavior: --priority P2 keeps TOTAL/UNTAGGED unfiltered" {
    run "$BREW_BASH" "$SCRIPT" --priority P2 --enumerator "$STUB"
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == $'TOTAL\t5' ]]
    [[ "${lines[1]}" == $'UNTAGGED\t1' ]]
    [[ "${lines[2]}" == $'aaa\tP2' ]]
    [[ "${lines[3]}" == $'ddd\tP2' ]]
    [[ "$output" != *$'\nccc\t'* ]]
    [[ "$output" != *$'\nfff\t'* ]]
}

@test "behavior: empty enumerator yields TOTAL 0" {
    : >"${FIXTURE_ROOT}/empty.sh"
    chmod +x "${FIXTURE_ROOT}/empty.sh"
    cat >"${FIXTURE_ROOT}/empty.sh" <<'EOF'
#!/opt/homebrew/bin/bash
exit 0
EOF
    run "$BREW_BASH" "$SCRIPT" --enumerator "${FIXTURE_ROOT}/empty.sh"
    [ "$status" -eq 0 ]
    [[ "${lines[0]}" == $'TOTAL\t0' ]]
    [[ "${lines[1]}" == $'UNTAGGED\t0' ]]
    [[ "${#lines[@]}" -eq 2 ]]
}
