#!/opt/homebrew/bin/bash
# Shared fixture helpers for learning-capture test suites.
# Loaded via:  load 'lib/test-utils.bash'  inside each .bats file.

# Absolute path to the script under test, resolved relative to the
# directory containing this file (tests/lib/ → scripts/).
_SKILL_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
CAPTURE="${_SKILL_DIR}/scripts/capture.sh"

# The path capture.sh writes to, relative to the repo root it discovers.
LEARNINGS_REL=".claude/learnings.md"

# ---------------------------------------------------------------------------
# setup_fixture / teardown_fixture
#
# Creates an isolated temporary git repo at $FIXTURE_ROOT with an empty
# .claude/ directory, so capture.sh resolves its learnings file inside it.
# ---------------------------------------------------------------------------
setup_fixture() {
    FIXTURE_ROOT="$(mktemp -d)"
    _OLD_PWD="$PWD"

    mkdir -p "$FIXTURE_ROOT/.claude"

    git init -q "$FIXTURE_ROOT"
    git -C "$FIXTURE_ROOT" config user.email "test@test.local"
    git -C "$FIXTURE_ROOT" config user.name "Test Suite"
    git -C "$FIXTURE_ROOT" config commit.gpgsign false
    git -C "$FIXTURE_ROOT" commit --allow-empty -q -m "Initial commit"

    cd "$FIXTURE_ROOT"

    LEARNINGS="$FIXTURE_ROOT/$LEARNINGS_REL"
}

teardown_fixture() {
    cd "$_OLD_PWD"
    rm -rf "$FIXTURE_ROOT"
    unset FIXTURE_ROOT _OLD_PWD LEARNINGS
}
