#!/usr/bin/env bats
load '../../../scripts/tests/lib/test-utils.bash'

setup() { setup_fixture; }
teardown() { teardown_fixture; }

@test "wiki_slug_for nested path" {
    # shellcheck source=/dev/null
    source "${BATS_TEST_DIRNAME}/../scripts/lib/wiki-slug.sh"
    [ "$(wiki_slug_for 'Optics/Foo.md')" = "Optics-Foo" ]
    [ "$(wiki_slug_for 'TypeTheory/Optics/Yoneda')" = "TypeTheory-Optics-Yoneda" ]
}

@test "push-wiki --dry-run exits 0" {
    # push-wiki.sh sources wiki-root.sh (lib shared script). Run from ROOT (the
    # worktree root) so git rev-parse --show-toplevel resolves a path that contains
    # .claude/scripts/lib/wiki-root.sh and a reachable .worktrees/wiki.
    # --dry-run never commits or pushes so running from the real repo is safe.
    ROOT="$(cd "${BATS_TEST_DIRNAME}/../../../.." && pwd)"
    run "$BREW_BASH" -c "cd '$ROOT' && '$ROOT/.claude/skills/wiki-maintenance/scripts/push-wiki.sh' --dry-run"
    [ "$status" -eq 0 ]
    [[ "$output" == *"dry-run"* ]]
}
