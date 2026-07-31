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
    ROOT="$(cd "${BATS_TEST_DIRNAME}/../../../.." && pwd)"
    run "$BREW_BASH" "$ROOT/.claude/skills/wiki-maintenance/scripts/push-wiki.sh" --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"dry-run"* ]]
}
