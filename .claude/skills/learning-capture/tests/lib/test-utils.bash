#!/usr/bin/env bash
# Shared fixture helpers for learning-capture test suites.
# Loaded via:  load 'lib/test-utils.bash'  inside each .bats file.

# Absolute path to the script under test, resolved relative to the
# directory containing this file (tests/lib/ → scripts/).
# Re-exec under bash 5+ if PATH resolved an older bash (hooks/MCP can carry a stripped PATH).
if ((BASH_VERSINFO[0] < 5)); then
    # shellcheck disable=SC2016  # ${BASH_VERSINFO[0]} expands in the probed shell, not here.
    for _b in $(command -v -a bash 2>/dev/null) /opt/homebrew/bin/bash /usr/local/bin/bash; do
        [ -x "$_b" ] || continue
        _v=$("$_b" -c 'echo ${BASH_VERSINFO[0]}' 2>/dev/null) || continue
        [ "${_v:-0}" -ge 5 ] && exec "$_b" "$0" "$@"
    done
    echo "requires bash 5+ (found $BASH_VERSION; none on PATH or either Homebrew prefix)" >&2
    exit 78
fi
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
