#!/usr/bin/env bats

BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
TESTS_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")" && pwd)"
SCRIPT="${TESTS_DIR}/../scripts/parse-args.sh"

emitted() {
    printf '%s\n' "$1" | sed -n "s/^$2=//p"
}

@test "smoke: parse-args --help exits 0" {
    run "$BREW_BASH" "$SCRIPT" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"Usage:"* ]]
}

@test "behavior: omitted --tag emits TAG_KIND=none and empty version" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" TAG_KIND)" = "none" ]
    [ "$(emitted "$output" PROSPECTIVE_VERSION)" = "" ]
}

@test "behavior: --tag patch --current 1.2.3 emits 1.2.4" {
    run "$BREW_BASH" "$SCRIPT" --tag patch --current 1.2.3
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" TAG_KIND)" = "patch" ]
    [ "$(emitted "$output" PROSPECTIVE_VERSION)" = "1.2.4" ]
}

@test "behavior: --tag minor --current 1.2.3 emits 1.3.0" {
    run "$BREW_BASH" "$SCRIPT" --tag minor --current 1.2.3
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" TAG_KIND)" = "minor" ]
    [ "$(emitted "$output" PROSPECTIVE_VERSION)" = "1.3.0" ]
}

@test "behavior: --tag major --current 1.2.3 emits 2.0.0" {
    run "$BREW_BASH" "$SCRIPT" --tag major --current 1.2.3
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" TAG_KIND)" = "major" ]
    [ "$(emitted "$output" PROSPECTIVE_VERSION)" = "2.0.0" ]
}

@test "behavior: --tag foo exits 2" {
    run "$BREW_BASH" "$SCRIPT" --tag foo
    [ "$status" -eq 2 ]
    [[ "$output" == *"major|minor|patch"* ]]
}

@test "behavior: --tag without value exits 2" {
    run "$BREW_BASH" "$SCRIPT" --tag
    [ "$status" -eq 2 ]
}

@test "behavior: subject-repo fallback finds next-version when sibling is absent" {
    copy="$(mktemp -d)"
    cp "$SCRIPT" "$copy/parse-args.sh"
    run env -u NEXT_VERSION "$BREW_BASH" "$copy/parse-args.sh" --tag patch --current 0.1.0
    rm -rf "$copy"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" PROSPECTIVE_VERSION)" = "0.1.1" ]
}
