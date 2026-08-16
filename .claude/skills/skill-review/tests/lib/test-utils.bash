#!/usr/bin/env bash
# Shared fixture helpers for skill-review test suites.
# Loaded via:  load 'lib/test-utils.bash'  inside each .bats file.

# Absolute path to the skill dir, resolved relative to this file
# (tests/lib/ → skill-review/).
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
_SKILL_REVIEW_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
# The shared .claude/ root — check-portability.sh, skill-signals.sh and decision-signals.sh
# live in its scripts/ since B1 moved them out of this skill (they are core substrate).
_CLAUDE_DIR="$(cd "${_SKILL_REVIEW_DIR}/../.." && pwd)"
# Consumed by skill-signals.bats via `load`; shellcheck can't see the cross-file use.
# shellcheck disable=SC2034
SKILL_SIGNALS="${_CLAUDE_DIR}/scripts/skill-signals.sh"
# Consumed by decision-signals.bats via `load`; shellcheck can't see the cross-file use.
# shellcheck disable=SC2034
DECISION_SIGNALS="${_CLAUDE_DIR}/scripts/decision-signals.sh"
# Consumed by vale-signals.bats via `load`; shellcheck can't see the cross-file use.
# shellcheck disable=SC2034
VALE_SIGNALS="${_SKILL_REVIEW_DIR}/scripts/vale-signals.sh"
# Consumed by check-rule-families-sync.bats via `load`; shellcheck can't see the cross-file use.
# shellcheck disable=SC2034
CHECK_SYNC="${_SKILL_REVIEW_DIR}/scripts/check-rule-families-sync.sh"
_FIXTURES_DIR="${_SKILL_REVIEW_DIR}/tests/fixtures"

# ---------------------------------------------------------------------------
# setup_fixture / teardown_fixture
#
# Creates an isolated temporary git repo at $FIXTURE_ROOT with a real .claude/
# skills/ tree, and copies the skill-signals script in, so the script resolves
# REPO to the fixture and finds each fixture skill under .claude/skills/<name>/.
# ---------------------------------------------------------------------------
setup_fixture() {
    FIXTURE_ROOT="$(mktemp -d)"
    _OLD_PWD="$PWD"

    git init -q "$FIXTURE_ROOT"
    git -C "$FIXTURE_ROOT" config user.email "test@test.local"
    git -C "$FIXTURE_ROOT" config user.name "Test Suite"

    mkdir -p "$FIXTURE_ROOT/.claude/skills/skill-review/scripts"
    mkdir -p "$FIXTURE_ROOT/.claude/scripts/lib"
    cp "${_CLAUDE_DIR}/scripts/lib/test-isolation.sh" \
        "$FIXTURE_ROOT/.claude/scripts/lib/test-isolation.sh"
    cp "$SKILL_SIGNALS" "$FIXTURE_ROOT/.claude/scripts/skill-signals.sh"
    cp "${_CLAUDE_DIR}/scripts/lib/skill-signals-lib.sh" \
        "$FIXTURE_ROOT/.claude/scripts/lib/skill-signals-lib.sh"
    cp "${_CLAUDE_DIR}/scripts/lib/skill-signals-more-lib.sh" \
        "$FIXTURE_ROOT/.claude/scripts/lib/skill-signals-more-lib.sh"
    cp "$DECISION_SIGNALS" "$FIXTURE_ROOT/.claude/scripts/decision-signals.sh"
    cp "$VALE_SIGNALS" "$FIXTURE_ROOT/.claude/skills/skill-review/scripts/vale-signals.sh"

    cd "$FIXTURE_ROOT" || return 1
}

teardown_fixture() {
    cd "$_OLD_PWD" || return 1
    rm -rf "$FIXTURE_ROOT"
    unset FIXTURE_ROOT _OLD_PWD
}

# ---------------------------------------------------------------------------
# install_fixture <fixture-name>
#
# Copies tests/fixtures/<fixture-name>/SKILL.md into the isolated repo at
# .claude/skills/<fixture-name>/SKILL.md, so `skill-signals.sh <fixture-name>`
# resolves it.
# ---------------------------------------------------------------------------
install_fixture() {
    local name="$1"
    mkdir -p "$FIXTURE_ROOT/.claude/skills/$name"
    cp "$_FIXTURES_DIR/$name/SKILL.md" "$FIXTURE_ROOT/.claude/skills/$name/SKILL.md"
}

# ---------------------------------------------------------------------------
# scriptability_run <fixture-name>
#
# Runs the signals script against an installed fixture and prints just the
# SCRIPTABILITY_RUN integer.
# ---------------------------------------------------------------------------
scriptability_run() {
    local name="$1"
    bash "$FIXTURE_ROOT/.claude/scripts/skill-signals.sh" "$name" |
        sed -n 's/^SCRIPTABILITY_RUN=//p'
}

# ---------------------------------------------------------------------------
# agent_determinism_hints <fixture-name>
#
# Runs the signals script against an installed fixture and prints just the
# AGENT_DETERMINISM_HINTS integer.
# ---------------------------------------------------------------------------
agent_determinism_hints() {
    local name="$1"
    bash "$FIXTURE_ROOT/.claude/scripts/skill-signals.sh" "$name" |
        sed -n 's/^AGENT_DETERMINISM_HINTS=//p'
}

# ---------------------------------------------------------------------------
# numbered_list_maxrun <fixture-name>
#
# Runs the signals script against an installed fixture and prints just the
# NUMBERED_LIST_MAXRUN integer.
# ---------------------------------------------------------------------------
numbered_list_maxrun() {
    local name="$1"
    bash "$FIXTURE_ROOT/.claude/scripts/skill-signals.sh" "$name" |
        sed -n 's/^NUMBERED_LIST_MAXRUN=//p'
}

# ---------------------------------------------------------------------------
# portability_self_toplevel_refs <fixture-name>
#
# Runs the signals script against an installed fixture and prints just the
# PORTABILITY_SELF_TOPLEVEL_REFS integer.
# ---------------------------------------------------------------------------
portability_self_toplevel_refs() {
    local name="$1"
    bash "$FIXTURE_ROOT/.claude/scripts/skill-signals.sh" "$name" |
        sed -n 's/^PORTABILITY_SELF_TOPLEVEL_REFS=//p'
}

# ---------------------------------------------------------------------------
# portability_skilldir_in_script <fixture-name>
#
# Runs the signals script against an installed fixture and prints just the
# PORTABILITY_SKILLDIR_IN_SCRIPT integer.
# ---------------------------------------------------------------------------
portability_skilldir_in_script() {
    local name="$1"
    bash "$FIXTURE_ROOT/.claude/scripts/skill-signals.sh" "$name" |
        sed -n 's/^PORTABILITY_SKILLDIR_IN_SCRIPT=//p'
}

# ---------------------------------------------------------------------------
# description_trigger_density <fixture-name>
#
# Runs the signals script against an installed fixture and prints just the
# DESCRIPTION_TRIGGER_DENSITY integer.
# ---------------------------------------------------------------------------
description_trigger_density() {
    local name="$1"
    bash "$FIXTURE_ROOT/.claude/scripts/skill-signals.sh" "$name" |
        sed -n 's/^DESCRIPTION_TRIGGER_DENSITY=//p'
}

# ---------------------------------------------------------------------------
# install_fixture_full <fixture-name>
#
# Like install_fixture but copies the entire fixture directory tree (not just
# SKILL.md).  Required for fixtures that bundle scripts/ and tests/ alongside
# their SKILL.md (e.g. broken-suite).
# ---------------------------------------------------------------------------
install_fixture_full() {
    local name="$1"
    mkdir -p "$FIXTURE_ROOT/.claude/skills/$name"
    cp -r "$_FIXTURES_DIR/$name/." "$FIXTURE_ROOT/.claude/skills/$name/"
}

# ---------------------------------------------------------------------------
# tests_runner_exists <fixture-name>
#
# Runs the signals script against an installed fixture and prints just the
# TESTS_RUNNER_EXISTS value.
# ---------------------------------------------------------------------------
tests_runner_exists() {
    local name="$1"
    bash "$FIXTURE_ROOT/.claude/scripts/skill-signals.sh" "$name" |
        sed -n 's/^TESTS_RUNNER_EXISTS=//p'
}

# ---------------------------------------------------------------------------
# tests_pass <fixture-name>
#
# Runs the signals script against an installed fixture and prints just the
# TESTS_PASS value.
# ---------------------------------------------------------------------------
tests_pass() {
    local name="$1"
    bash "$FIXTURE_ROOT/.claude/scripts/skill-signals.sh" "$name" |
        sed -n 's/^TESTS_PASS=//p'
}

# ---------------------------------------------------------------------------
# scripts_without_tests <fixture-name>
#
# Runs the signals script against an installed fixture and prints just the
# SCRIPTS_WITHOUT_TESTS value.
# ---------------------------------------------------------------------------
scripts_without_tests() {
    local name="$1"
    bash "$FIXTURE_ROOT/.claude/scripts/skill-signals.sh" "$name" |
        sed -n 's/^SCRIPTS_WITHOUT_TESTS=//p'
}

# ---------------------------------------------------------------------------
# plan_projection_direct_write <fixture-name>
#
# Runs the signals script against an installed fixture and prints just the
# PLAN_PROJECTION_DIRECT_WRITE_HITS integer.
# ---------------------------------------------------------------------------
plan_projection_direct_write() {
    local name="$1"
    bash "$FIXTURE_ROOT/.claude/scripts/skill-signals.sh" "$name" |
        sed -n 's/^PLAN_PROJECTION_DIRECT_WRITE_HITS=//p'
}

# ---------------------------------------------------------------------------
# plan_projection_regen_hits <fixture-name>
#
# Runs the signals script against an installed fixture and prints just the
# PLAN_PROJECTION_REGEN_HITS integer.
# ---------------------------------------------------------------------------
plan_projection_regen_hits() {
    local name="$1"
    bash "$FIXTURE_ROOT/.claude/scripts/skill-signals.sh" "$name" |
        sed -n 's/^PLAN_PROJECTION_REGEN_HITS=//p'
}

# ---------------------------------------------------------------------------
# plan_projection_sync_hits <fixture-name>
#
# Runs the signals script against an installed fixture and prints just the
# PLAN_PROJECTION_SYNC_HITS integer.
# ---------------------------------------------------------------------------
plan_projection_sync_hits() {
    local name="$1"
    bash "$FIXTURE_ROOT/.claude/scripts/skill-signals.sh" "$name" |
        sed -n 's/^PLAN_PROJECTION_SYNC_HITS=//p'
}

# ---------------------------------------------------------------------------
# decision_field <fixture-name> <KEY>
#
# Runs decision-signals.sh against an installed fixture and prints just the
# value of the requested KEY line (e.g. RECOMMENDATION, SIGNAL_COUNT).
# ---------------------------------------------------------------------------
decision_field() {
    local name="$1" key="$2"
    bash "$FIXTURE_ROOT/.claude/scripts/decision-signals.sh" "$name" |
        sed -n "s/^${key}=//p"
}
