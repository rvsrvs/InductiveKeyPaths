#!/opt/homebrew/bin/bash
# Shared fixture helpers for session-audit test suites.
# Loaded via:  load 'lib/test-utils.bash'  inside each .bats file.

# Absolute path to the skill dir, resolved relative to this file (tests/lib/ → session-audit/).
_SESSION_AUDIT_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
# Consumed by detect-deterministic-llm.bats via `load`; shellcheck can't see the cross-file use.
# shellcheck disable=SC2034
DETECT_SCRIPT="$(git -C "${BATS_TEST_DIRNAME}" rev-parse --show-toplevel)/.claude/scripts/detect-deterministic-llm.sh"

# ---------------------------------------------------------------------------
# setup_fixture / teardown_fixture
#
# Creates an isolated temporary git repo at $FIXTURE_ROOT with a single base
# commit pinned as refs/remotes/origin/master. Commits added after setup via
# add_commit() are visible in `git log origin/master..HEAD`, which is the range
# detect-deterministic-llm.sh scans.
# ---------------------------------------------------------------------------
setup_fixture() {
    FIXTURE_ROOT="$(mktemp -d)"
    _OLD_PWD="$PWD"

    git init -q "$FIXTURE_ROOT"
    git -C "$FIXTURE_ROOT" config user.email "test@test.local"
    git -C "$FIXTURE_ROOT" config user.name "Test Suite"

    touch "$FIXTURE_ROOT/.gitkeep"
    git -C "$FIXTURE_ROOT" add .gitkeep
    git -C "$FIXTURE_ROOT" commit -q -m "initial"

    # Pin origin/master at the initial commit; subsequent commits appear in origin/master..HEAD.
    git -C "$FIXTURE_ROOT" update-ref refs/remotes/origin/master HEAD

    cd "$FIXTURE_ROOT" || return 1
}

teardown_fixture() {
    cd "$_OLD_PWD" || return 1
    rm -rf "$FIXTURE_ROOT"
    unset FIXTURE_ROOT _OLD_PWD
}

# ---------------------------------------------------------------------------
# add_commit <subject> [<body>]
#
# Adds an empty commit with the given subject and optional multi-line body.
# Body is passed as a second -m argument so git formats it as a paragraph,
# separated from the subject by a blank line in `git log --format='%s%n%b'`.
# ---------------------------------------------------------------------------
add_commit() {
    local subject="$1" body="${2:-}"
    if [[ -n "$body" ]]; then
        git -C "$FIXTURE_ROOT" commit -q --allow-empty -m "$subject" -m "$body"
    else
        git -C "$FIXTURE_ROOT" commit -q --allow-empty -m "$subject"
    fi
}

# ---------------------------------------------------------------------------
# advance_origin_master
#
# Moves refs/remotes/origin/master to the current HEAD. Use this to mark
# already-committed work as "before the fork point" so it is excluded from
# the scan range.
# ---------------------------------------------------------------------------
advance_origin_master() {
    git -C "$FIXTURE_ROOT" update-ref refs/remotes/origin/master HEAD
}
