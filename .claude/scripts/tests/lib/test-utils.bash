#!/usr/bin/env bash
# Shared fixture helpers for the .claude/scripts test suites.
# Loaded via:  load 'lib/test-utils.bash'  inside each .bats file.
#
# Brew bash-5 only (CLAUDE.md / coding-standards bash §5.1.5). Never bare bash,
# never stock /bin/bash 3.2. Suites should invoke scripts as:
#   run "$BREW_BASH" "$SCRIPT" …
# not `run bash "$SCRIPT"`.

# Absolute path to brew bash 5 — every test invocation of a project script.
# shellcheck disable=SC2034  # consumed by every suite that loads this helper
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
BREW_BASH="/opt/homebrew/bin/bash"

# Absolute path to the shared scripts dir, resolved relative to this file
# (scripts/tests/lib/ → scripts/).
_SCRIPTS_DIR="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
# Isolation helpers. Locate via this file (scripts/tests/lib/), not BATS_TEST_DIRNAME
# — skill suites also load this helper from a different tests/ directory.
# shellcheck source=../../lib/test-isolation.sh
_ISO_LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/lib/test-isolation.sh"
source "${_ISO_LIB}"
unset _ISO_LIB
# Default fixture root so child scripts that source retrofitted libs do not
# resolve the live worktree. Suites with a real fixture override in setup.
if [[ -n "${BATS_TEST_FILENAME:-}" && -z "${PROJECT_ROOT:-}" ]]; then
    export PROJECT_ROOT="${BATS_FILE_TMPDIR:-${BATS_TEST_TMPDIR:-/tmp/ikp-bats-isolation}}"
fi
# Consumed by cli-preflight.bats via `load 'lib/test-utils.bash'`; shellcheck
# cannot see the cross-file use.
# shellcheck disable=SC2034
CLI_PREFLIGHT="${_SCRIPTS_DIR}/cli-preflight.sh"
# Consumed by resync-worktree-after-squash.bats via `load`; cross-file use.
# shellcheck disable=SC2034
RESYNC_SCRIPT="${_SCRIPTS_DIR}/resync-worktree-after-squash.sh"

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

    export PROJECT_ROOT="$FIXTURE_ROOT"
    cd "$FIXTURE_ROOT" || return 1
}

teardown_fixture() {
    cd "$_OLD_PWD" || return 1
    PATH="$_OLD_PATH"
    rm -rf "$FIXTURE_ROOT"
    unset FIXTURE_ROOT _OLD_PWD _OLD_PATH STUB_BIN PROJECT_ROOT
}

# ---------------------------------------------------------------------------
# write_project_examples <target> [<target> …]
#
# Writes a README.md whose "## Example Executables" section lists the given
# targets as bullets, matching cli-preflight.sh's actual read path/heading
# (README.md § Example Executables — PROJECT.md was absorbed into README.md).
# With no arguments the section is empty.
# ---------------------------------------------------------------------------
write_project_examples() {
    {
        echo "## Example Executables"
        echo
        for t in "$@"; do
            echo "- \`$t\`"
        done
    } >"$FIXTURE_ROOT/README.md"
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

# ---------------------------------------------------------------------------
# setup_squash_fixture / teardown_squash_fixture
#
# Builds a bare "origin" remote plus a work clone with a `master` carrying one
# base commit, and cd's into the work clone. This is the ground truth for the
# resync-worktree-after-squash tests: helpers below add a feature branch and a
# simulated squash-merge on master so the script's realign path runs against a
# real remote (fetch + force-push included).
# ---------------------------------------------------------------------------
setup_squash_fixture() {
    SQ_ROOT="$(mktemp -d)"
    _SQ_OLD_PWD="$PWD"
    local remote="$SQ_ROOT/remote.git" work="$SQ_ROOT/work"

    git init -q --bare "$remote"
    git init -q "$work"
    git -C "$work" config user.email "test@test.local"
    git -C "$work" config user.name "Test Suite"
    git -C "$work" config commit.gpgsign false
    git -C "$work" remote add origin "$remote"

    echo base >"$work/base.txt"
    git -C "$work" add base.txt
    git -C "$work" commit -q -m base
    git -C "$work" branch -M master
    git -C "$work" push -q -u origin master

    export PROJECT_ROOT="$work"
    cd "$work" || return 1
}

teardown_squash_fixture() {
    cd "$_SQ_OLD_PWD" || return 1
    rm -rf "$SQ_ROOT"
    unset SQ_ROOT _SQ_OLD_PWD
}

# make_feature_branch <branch>
#
# Branches off master and adds two commits (f1, f2), then publishes the branch.
# This is the pre-merge worktree state.
make_feature_branch() {
    git checkout -q -b "$1" master
    echo a >f1.txt && git add f1.txt && git commit -q -m "add f1"
    echo b >f2.txt && git add f2.txt && git commit -q -m "add f2"
    git push -q -u origin "$1"
}

# squash_merge_to_master <branch> [extra-file …]
#
# Simulates `gh pr merge --squash`: puts a SINGLE commit on master whose net
# content matches the branch's (f1, f2, plus any named extra files with content
# equal to their name), pushes master, then returns to <branch> and fetches so
# the remote-tracking ref is current. Naming extra files that the branch also
# has makes the branch fully contained; omitting one makes it uncontained.
squash_merge_to_master() {
    local br="$1"; shift
    git checkout -q master
    echo a >f1.txt && echo b >f2.txt
    git add f1.txt f2.txt
    local extra
    for extra in "$@"; do
        echo "$extra" >"$extra" && git add "$extra"
    done
    git commit -q -m "$br (#1)"
    git push -q origin master
    git checkout -q "$br"
    git fetch -q origin
}
