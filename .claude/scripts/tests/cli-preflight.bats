#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for .claude/scripts/cli-preflight.sh — the shared CLI-only pre-flight
# gate (examples + swiftformat + swiftlint) that git-commit and git-push invoke.
#
# Each test runs the script inside an isolated fixture git repo whose PATH is
# prepended with stub swift/swiftformat/swiftlint executables, so the pass/fail
# branching the script owns is exercised without a real Swift package or host
# toolchain. The script resolves REPO via `git rev-parse` and cd's into it, so
# running from the fixture root points it at the fixture's PROJECT.md and stubs.
load 'lib/test-utils.bash'

setup() { setup_fixture; }
teardown() { teardown_fixture; }

# ---------------------------------------------------------------------------
# Clean fixture: every check passes → exit 0
# ---------------------------------------------------------------------------

@test "clean fixture: examples pass, format+lint pass → exit 0" {
    write_project_examples "GoodExample"
    stub_tool swift 0
    stub_tool swiftformat 0
    stub_tool swiftlint 0

    run "$BREW_BASH" "$CLI_PREFLIGHT"
    [ "$status" -eq 0 ]
}

# ---------------------------------------------------------------------------
# No example executables listed: examples step is skipped, still exit 0
# ---------------------------------------------------------------------------

@test "no examples listed: examples skipped, exit 0" {
    write_project_examples # empty section
    stub_tool swiftformat 0
    stub_tool swiftlint 0

    run "$BREW_BASH" "$CLI_PREFLIGHT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"no example executables"* ]]
}

# ---------------------------------------------------------------------------
# Dirty fixture #1: an example executable crashes → exit 1
# ---------------------------------------------------------------------------

@test "dirty fixture: failing example → exit 1" {
    write_project_examples "BrokenExample"
    stub_tool swift 1
    stub_tool swiftformat 0
    stub_tool swiftlint 0

    run "$BREW_BASH" "$CLI_PREFLIGHT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"BrokenExample"* ]]
}

# ---------------------------------------------------------------------------
# Dirty fixture #2: swiftlint reports a violation → exit 1
# ---------------------------------------------------------------------------

@test "dirty fixture: swiftlint violation → exit 1" {
    write_project_examples # skip examples to isolate the lint gate
    stub_tool swiftformat 0
    stub_tool swiftlint 1

    run "$BREW_BASH" "$CLI_PREFLIGHT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"swiftlint reported violations"* ]]
}

# ---------------------------------------------------------------------------
# Tool-missing degradation: absent swiftformat/swiftlint is advisory, exit 0
# ---------------------------------------------------------------------------

@test "missing swiftformat and swiftlint: advisory, exit 0" {
    write_project_examples # no examples, no swift stub needed
    isolate_path           # scrub PATH so host swiftformat/swiftlint are gone
    stub_tool yq 0         # yq is fail-closed as of Phase 7

    run "$BREW_BASH" "$CLI_PREFLIGHT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"swiftformat not installed"* ]]
    [[ "$output" == *"swiftlint not installed"* ]]
}
