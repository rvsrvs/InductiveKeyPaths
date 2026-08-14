#!/usr/bin/env bats
load '../../../scripts/tests/lib/test-utils.bash'

setup() {
    setup_fixture
    export PROJECT_ROOT="$FIXTURE_ROOT"
}
teardown() { teardown_fixture; }

@test "wiki_slug_for nested path" {
    # shellcheck source=/dev/null
    source "${BATS_TEST_DIRNAME}/../scripts/lib/wiki-slug.sh"
    [ "$(wiki_slug_for 'Optics/Foo.md')" = "Optics-Foo" ]
    [ "$(wiki_slug_for 'TypeTheory/Optics/Yoneda')" = "TypeTheory-Optics-Yoneda" ]
}

@test "push-wiki --dry-run exits 0" {
    ROOT="$(cd "${BATS_TEST_DIRNAME}/../../../.." && pwd)"
    # wiki-root.sh requires .worktrees/wiki; skip in environments where it is absent.
    [[ -d "$ROOT/.worktrees/wiki" ]] || skip "wiki worktree not present (.worktrees/wiki)"
    # Run from ROOT so git rev-parse --show-toplevel resolves .claude/ and .worktrees/wiki.
    # --dry-run never commits or pushes so running from the real repo is safe.
    run "$BREW_BASH" -c "cd '$ROOT' && '$ROOT/.claude/skills/wiki-maintenance/scripts/push-wiki.sh' --dry-run"
    [ "$status" -eq 0 ]
    [[ "$output" == *"dry-run"* ]]
}
