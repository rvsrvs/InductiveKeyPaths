#!/usr/bin/env bash
# Shared fixture helpers for the .claude/scripts test suites.
# Loaded via:  load 'lib/test-utils.bash'  inside each .bats file.

# Absolute path to the shared scripts dir, resolved relative to this file
# (scripts/tests/lib/ → scripts/).
_SCRIPTS_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
# Consumed by cli-preflight.bats via `load 'lib/test-utils.bash'`; shellcheck
# cannot see the cross-file use.
# shellcheck disable=SC2034
CLI_PREFLIGHT="${_SCRIPTS_DIR}/cli-preflight.sh"

# ---------------------------------------------------------------------------
# setup_fixture / teardown_fixture
#
# Creates an isolated temporary git repo at $FIXTURE_ROOT and prepends a stub
# bin dir to PATH so cli-preflight.sh resolves fixture-controlled swift,
# swiftformat, and swiftlint instead of the host tools. This keeps the test
# hermetic: the deterministic branching the script owns (examples list parsing,
# each tool's pass/fail exit code, tool-missing degradation) is exercised
# without a real Swift package or host toolchain.
# ---------------------------------------------------------------------------
setup_fixture() {
    FIXTURE_ROOT="$(mktemp -d)"
    _OLD_PWD="$PWD"
    _OLD_PATH="$PATH"

    git init -q "$FIXTURE_ROOT"
    git -C "$FIXTURE_ROOT" config user.email "test@test.local"
    git -C "$FIXTURE_ROOT" config user.name "Test Suite"

    mkdir -p "$FIXTURE_ROOT/.claude"
    STUB_BIN="$FIXTURE_ROOT/.stub-bin"
    mkdir -p "$STUB_BIN"
    PATH="$STUB_BIN:$PATH"

    cd "$FIXTURE_ROOT" || return 1
}

teardown_fixture() {
    cd "$_OLD_PWD" || return 1
    PATH="$_OLD_PATH"
    rm -rf "$FIXTURE_ROOT"
    unset FIXTURE_ROOT _OLD_PWD _OLD_PATH STUB_BIN
}

# ---------------------------------------------------------------------------
# write_project_examples <target> [<target> …]
#
# Writes a .claude/PROJECT.md whose "Example executables" section lists the
# given targets as bullets. With no arguments the section is empty.
# ---------------------------------------------------------------------------
write_project_examples() {
    {
        echo "## Example executables"
        echo
        for t in "$@"; do
            echo "- \`$t\`"
        done
    } >"$FIXTURE_ROOT/.claude/PROJECT.md"
}

# ---------------------------------------------------------------------------
# stub_tool <name> <exit-code>
#
# Installs an executable stub on the fixture PATH that exits with the given
# code, so a test can make swift/swiftformat/swiftlint pass or fail on demand.
# ---------------------------------------------------------------------------
stub_tool() {
    local name="$1" code="$2"
    printf '#!/usr/bin/env bash\nexit %s\n' "$code" >"$STUB_BIN/$name"
    chmod +x "$STUB_BIN/$name"
}

# ---------------------------------------------------------------------------
# isolate_path
#
# Restricts PATH to only the stub bin dir, symlinking in the core utilities the
# script and its callees actually need (git, bash, awk, coreutils). This makes
# the ABSENCE of swiftformat/swiftlint real — the default prepend-only PATH
# still exposes the host toolchain, so a "missing tool" test must scrub PATH to
# a controlled set rather than merely omit a stub.
# ---------------------------------------------------------------------------
isolate_path() {
    local tool src
    for tool in git bash sh env awk sed grep mktemp mkdir rm chmod printf cat dirname; do
        src="$(command -v "$tool" 2>/dev/null || true)"
        [ -n "$src" ] && ln -sf "$src" "$STUB_BIN/$tool"
    done
    PATH="$STUB_BIN"
}
