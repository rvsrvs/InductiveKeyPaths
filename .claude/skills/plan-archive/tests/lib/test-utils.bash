#!/usr/bin/env bash
# Shared fixture helpers for plan-archive test suites.
# Loaded via:  load 'lib/test-utils.bash'  inside each .bats file.

# Absolute paths to the scripts under test, resolved relative to the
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
_ARCHIVE_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)" || return 1
# shellcheck disable=SC2034  # consumed by the sourcing .bats suites
PLAN_INDEX="${_ARCHIVE_DIR}/scripts/plan-index.sh"
# shellcheck disable=SC2034  # consumed by the sourcing .bats suites
PLAN_LOG="${_ARCHIVE_DIR}/scripts/plan-log.sh"

_PLAN_CREATE_DIR="$(cd "${_ARCHIVE_DIR}/../plan-create" && pwd)" || return 1
# shellcheck disable=SC2034  # consumed by the sourcing .bats suites
PARSE_ARGS="${_PLAN_CREATE_DIR}/scripts/parse-args.sh"

# The shared dual-form resolver (Plan 3.8). plan-log.sh resolves its plan file
# through it, so setup_fixture copies it into the fixture repo.
_REPO_ROOT="$(cd "${_ARCHIVE_DIR}/../../.." && pwd)" || return 1
PARSE_PLAN_ID="${_REPO_ROOT}/.claude/scripts/parse-plan-id.sh"

# ---------------------------------------------------------------------------
# setup_fixture / teardown_fixture
#
# Creates an isolated temporary git repo at $FIXTURE_ROOT.
# The repo has:
#   - a plans/ directory
#   - one empty initial commit
#   - refs/remotes/origin/master pointing to HEAD (no real remote needed)
#   - origin remote URL set to a fake GitHub SSH URL for slug detection
# ---------------------------------------------------------------------------
setup_fixture() {
    FIXTURE_ROOT="$(mktemp -d)"
    _OLD_PWD="$PWD"
    _OLD_HOME="$HOME"

    mkdir -p "$FIXTURE_ROOT/plans"

    git init -q "$FIXTURE_ROOT"
    git -C "$FIXTURE_ROOT" config user.email "test@test.local"
    git -C "$FIXTURE_ROOT" config user.name "Test Suite"
    git -C "$FIXTURE_ROOT" config commit.gpgsign false
    git -C "$FIXTURE_ROOT" remote add origin "git@github.com:test/testrepo.git"

    git -C "$FIXTURE_ROOT" commit --allow-empty -q -m "Initial commit"
    git -C "$FIXTURE_ROOT" update-ref refs/remotes/origin/master HEAD

    # plan-log.sh / plan-index.sh route through the shared resolver
    # (plan-resolve.sh), which itself sources the dual-form parse-plan-id.sh as a
    # sibling (Plan 3.8 + Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag,
    # Phase 5). The fixture repo has no git-bug store, so plan-resolve.sh reports
    # SOURCE=file — these suites exercise the reversible file path unchanged.
    # plan-resolve.sh sources .claude/scripts/lib/gitbug-store-lock.sh as a sibling
    # (Plan 2026-07-29-plan-dag-hardening-self-triage, Phase 1), so the fixture must
    # copy that lib too or the resolve read fails with
    # "lib/gitbug-store-lock.sh: No such file or directory" — the 12 plan-log.bats
    # failures this fixes (bug 85c2956).
    mkdir -p "$FIXTURE_ROOT/.claude/scripts/lib"
    cp "$PARSE_PLAN_ID" "$FIXTURE_ROOT/.claude/scripts/parse-plan-id.sh"
    cp "$(dirname "$PARSE_PLAN_ID")/plan-resolve.sh" "$FIXTURE_ROOT/.claude/scripts/plan-resolve.sh"
    # The lock helper is `core`'s since B7, so the fixture copies the resolved file
    # rather than a sibling that is no longer there (B10).
    cp "$(harness exec --path lib/gitbug-store-lock.sh)" \
        "$FIXTURE_ROOT/.claude/scripts/lib/gitbug-store-lock.sh"

    cd "$FIXTURE_ROOT" || return 1
}

teardown_fixture() {
    cd "$_OLD_PWD" || return 1
    rm -rf "$FIXTURE_ROOT"
    unset FIXTURE_ROOT _OLD_PWD _OLD_HOME
}

# ---------------------------------------------------------------------------
# add_plan_final_commit <plan-id> <pr-num> <tag>
#
# Adds a squash-merge-style commit and creates a version tag.
# Updates origin/master to include the new commit.
# ---------------------------------------------------------------------------
add_plan_final_commit() {
    local plan_id="$1" pr_num="$2" tag="$3"
    git -C "$FIXTURE_ROOT" commit --allow-empty -q \
        -m "Plan ${plan_id} — test plan (#${pr_num})"
    git -C "$FIXTURE_ROOT" tag "$tag"
    git -C "$FIXTURE_ROOT" update-ref refs/remotes/origin/master HEAD
}

# ---------------------------------------------------------------------------
# add_phase_commit <plan-id> <phase-num> <title>
#
# Adds a single phase commit following the naming convention.
# Does NOT update origin/master (it's branch work, not master).
# ---------------------------------------------------------------------------
add_phase_commit() {
    local plan_id="$1" phase_num="$2" title="$3"
    git -C "$FIXTURE_ROOT" commit --allow-empty -q \
        -m "Plan ${plan_id} · Phase ${phase_num} — ${title}"
}

# ---------------------------------------------------------------------------
# seed_index <content>
#
# Writes a pre-populated INDEX.md to the fixture.
# ---------------------------------------------------------------------------
seed_index() {
    cat >"$FIXTURE_ROOT/plans/INDEX.md"
}

# ---------------------------------------------------------------------------
# standard_index
#
# Seeds the index with two completed plans (tags 0.1.0 and 0.2.5).
# The fixture repo must also have those tags (use add_plan_final_commit).
# ---------------------------------------------------------------------------
seed_standard_index() {
    seed_index <<'INDEX'
# Test Index

| Plan | Title | Version | Status | Tag |
|---|---|---|---|---|
| [1](Plan1.md) | First Plan | 0.1.0 | complete | [0.1.0](https://github.com/test/testrepo/releases/tag/0.1.0) |
| [2.5](Plan2.5.md) | Latest Plan | 0.2.5 | complete | [0.2.5](https://github.com/test/testrepo/releases/tag/0.2.5) |
INDEX
}
