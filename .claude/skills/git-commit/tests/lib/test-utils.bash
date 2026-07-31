#!/opt/homebrew/bin/bash
# Shared fixture helpers for git-commit test suites.
# Loaded via:  load 'lib/test-utils.bash'  inside each .bats file.

# Absolute path to the script under test, resolved relative to this file
# (tests/lib/ → scripts/).
_GIT_COMMIT_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
# Consumed by markdown-gate.bats via `load 'lib/test-utils.bash'`; shellcheck
# cannot see the cross-file use.
# shellcheck disable=SC2034
MARKDOWN_GATE="${_GIT_COMMIT_DIR}/scripts/markdown-gate.sh"

# The real repo root, so fixtures can copy its lint configs and vale styles.
_REPO_ROOT="$(cd "${_GIT_COMMIT_DIR}/../../.." && pwd)"

# ---------------------------------------------------------------------------
# setup_fixture / teardown_fixture
#
# Creates an isolated temporary git repo at $FIXTURE_ROOT carrying copies of
# the real .markdownlint*, .vale.ini, and .vale/styles/ so the gate resolves
# the same config it does in the real repo.
# ---------------------------------------------------------------------------
setup_fixture() {
    FIXTURE_ROOT="$(mktemp -d)"
    _OLD_PWD="$PWD"

    git init -q "$FIXTURE_ROOT"
    git -C "$FIXTURE_ROOT" config user.email "test@test.local"
    git -C "$FIXTURE_ROOT" config user.name "Test Suite"
    git -C "$FIXTURE_ROOT" config commit.gpgsign false

    cp "$_REPO_ROOT/.markdownlint.json" "$FIXTURE_ROOT/" 2>/dev/null || true
    cp "$_REPO_ROOT/.markdownlint-cli2.jsonc" "$FIXTURE_ROOT/" 2>/dev/null || true
    cp "$_REPO_ROOT/.vale.ini" "$FIXTURE_ROOT/" 2>/dev/null || true
    mkdir -p "$FIXTURE_ROOT/.vale"
    cp -R "$_REPO_ROOT/.vale/styles" "$FIXTURE_ROOT/.vale/" 2>/dev/null || true

    cd "$FIXTURE_ROOT" || return 1
}

teardown_fixture() {
    cd "$_OLD_PWD" || return 1
    rm -rf "$FIXTURE_ROOT"
    unset FIXTURE_ROOT _OLD_PWD
}

# ---------------------------------------------------------------------------
# write_and_stage <relative-path> <<'EOF' … EOF
#
# Writes stdin to a file inside the fixture and stages it, so the file is
# tracked in the index (the gate re-stages only tracked files).
# ---------------------------------------------------------------------------
write_and_stage() {
    local rel="$1"
    mkdir -p "$(dirname "$FIXTURE_ROOT/$rel")"
    cat > "$FIXTURE_ROOT/$rel"
    git -C "$FIXTURE_ROOT" add "$rel"
}

# ---------------------------------------------------------------------------
# staged_blob <relative-path>
#
# Prints the staged (index) content of a tracked file, so a test can assert
# that the gate re-staged an auto-fixed file.
# ---------------------------------------------------------------------------
staged_blob() {
    git -C "$FIXTURE_ROOT" show ":$1"
}
