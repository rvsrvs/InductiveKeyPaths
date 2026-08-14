#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# wiki-forest-preflight.sh — happy path + missing-repo + missing-wiki-clone
load '../../../scripts/tests/lib/test-utils.bash'

PREFLIGHT="${BATS_TEST_DIRNAME}/../scripts/wiki-forest-preflight.sh"
REAL_GIT="$(command -v git)"
REAL_GH="$(command -v gh || true)"

setup() {
    setup_fixture
    # Preflight needs a real git root; run from the package root (fixture is for PATH stubs).
    export PACKAGE_ROOT
    PACKAGE_ROOT="$(cd "${BATS_TEST_DIRNAME}/../../../.." && pwd)"
}

teardown() {
    teardown_fixture
}

# gh stub: succeed for all three unless MISSING_REPO is set
install_gh_stub() {
    local missing="${1:-}"
    {
        printf '#!/opt/homebrew/bin/bash\n'
        printf 'missing="%s"\n' "$missing"
        cat <<'EOS'
if [[ "$1" == "repo" && "$2" == "view" ]]; then
  slug="$3"
  name="${slug##*/}"
  if [[ -n "$missing" && "$name" == "$missing" ]]; then
    echo "Not Found" >&2
    exit 1
  fi
  printf '%s\n' "$slug"
  exit 0
fi
exit 0
EOS
    } >"$STUB_BIN/gh"
    chmod +x "$STUB_BIN/gh"
}

# git stub: real rev-parse; clone succeeds unless CLONE_FAIL is set
install_git_stub() {
    local clone_fail="${1:-}"
    {
        printf '#!/opt/homebrew/bin/bash\n'
        printf 'REAL_GIT="%s"\n' "$REAL_GIT"
        printf 'CLONE_FAIL="%s"\n' "$clone_fail"
        cat <<'EOS'
if [[ "$1" == "rev-parse" ]]; then
  exec "$REAL_GIT" "$@"
fi
if [[ "$1" == "clone" ]]; then
  # git clone [--depth 1] URL DIR
  dir="${@: -1}"
  if [[ -n "$CLONE_FAIL" ]]; then
    echo "clone failed" >&2
    exit 1
  fi
  mkdir -p "$dir"
  exit 0
fi
exec "$REAL_GIT" "$@"
EOS
    } >"$STUB_BIN/git"
    chmod +x "$STUB_BIN/git"
}

@test "happy path: all three repos + clonable wikis → exit 0" {
    install_gh_stub ""
    install_git_stub ""
    cd "$PACKAGE_ROOT"
    run "$BREW_BASH" "$PREFLIGHT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"wiki-forest-preflight: all three"* ]]
}

@test "missing repo → exit 1 and mentions runbook" {
    install_gh_stub "Brain"
    install_git_stub ""
    cd "$PACKAGE_ROOT"
    run "$BREW_BASH" "$PREFLIGHT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"wiki-forest-preflight"* ]]
    [[ "$output" == *"wiki-federation-maintainer-runbook.md"* ]]
    [[ "$output" == *"Brain"* ]]
}

@test "wiki clone failure → exit 1 and mentions runbook" {
    install_gh_stub ""
    install_git_stub "1"
    cd "$PACKAGE_ROOT"
    run "$BREW_BASH" "$PREFLIGHT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"wiki-federation-maintainer-runbook.md"* ]]
    [[ "$output" == *"not clonable"* || "$output" == *"wiki"* ]]
}
