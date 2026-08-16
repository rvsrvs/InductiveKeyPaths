#!/usr/bin/env bats
#
# Tests for skill-review/scripts/skill-review-context.sh — the A5 eviction that made the
# rules directory the single source of the enforceable rule-family list (B10).

setup() {
    BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
    SCRIPT="$(cd "$BATS_TEST_DIRNAME/../scripts" && pwd)/skill-review-context.sh"
}

# A fixture skill laid out the way the real one is, so the script's self-location is exercised
# rather than stubbed.
make_skill() {
    local root="$1"
    mkdir -p "$root/scripts" "$root/references/rules"
    cp "$SCRIPT" "$root/scripts/skill-review-context.sh"
    chmod +x "$root/scripts/skill-review-context.sh"
    printf '# Criteria\n\nDo not conflate the two vocabularies.\n' > "$root/references/criteria.md"
}

@test "emits every rules/*.md basename as a family key, sorted" {
    make_skill "$BATS_TEST_TMPDIR/s"
    : > "$BATS_TEST_TMPDIR/s/references/rules/structure.md"
    : > "$BATS_TEST_TMPDIR/s/references/rules/sdo.md"
    run "$BREW_BASH" "$BATS_TEST_TMPDIR/s/scripts/skill-review-context.sh"
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.families | join(",")')" = "sdo,structure" ]
    [ "$(printf '%s' "$output" | yq '.familyCount')" -eq 2 ]
}

@test "carries criteria.md verbatim as the preamble" {
    make_skill "$BATS_TEST_TMPDIR/s"
    : > "$BATS_TEST_TMPDIR/s/references/rules/structure.md"
    run "$BREW_BASH" "$BATS_TEST_TMPDIR/s/scripts/skill-review-context.sh"
    [ "$status" -eq 0 ]
    printf '%s' "$output" | yq '.preamble' | grep -q 'Do not conflate the two vocabularies.'
}

@test "reports skillDir as the directory the script sits under" {
    make_skill "$BATS_TEST_TMPDIR/s"
    : > "$BATS_TEST_TMPDIR/s/references/rules/structure.md"
    run "$BREW_BASH" "$BATS_TEST_TMPDIR/s/scripts/skill-review-context.sh"
    [ "$status" -eq 0 ]
    # -P, because the script resolves its own location physically and macOS's temp dir is a symlink.
    [ "$(printf '%s' "$output" | yq '.skillDir')" = "$(cd -P "$BATS_TEST_TMPDIR/s" && pwd)" ]
}

@test "an empty rules directory is familyCount 0, not an error" {
    make_skill "$BATS_TEST_TMPDIR/s"
    run "$BREW_BASH" "$BATS_TEST_TMPDIR/s/scripts/skill-review-context.sh"
    [ "$status" -eq 0 ]
    [ "$(printf '%s' "$output" | yq '.familyCount')" -eq 0 ]
}

@test "a missing rules directory exits 1 rather than emitting an empty list" {
    mkdir -p "$BATS_TEST_TMPDIR/bare/scripts" "$BATS_TEST_TMPDIR/bare/references"
    cp "$SCRIPT" "$BATS_TEST_TMPDIR/bare/scripts/skill-review-context.sh"
    chmod +x "$BATS_TEST_TMPDIR/bare/scripts/skill-review-context.sh"
    printf '# Criteria\n' > "$BATS_TEST_TMPDIR/bare/references/criteria.md"
    run "$BREW_BASH" "$BATS_TEST_TMPDIR/bare/scripts/skill-review-context.sh"
    [ "$status" -eq 1 ]
    printf '%s\n' "$output" "$stderr" | grep -q 'no rules directory'
}

@test "a missing criteria.md exits 1" {
    mkdir -p "$BATS_TEST_TMPDIR/nc/scripts" "$BATS_TEST_TMPDIR/nc/references/rules"
    cp "$SCRIPT" "$BATS_TEST_TMPDIR/nc/scripts/skill-review-context.sh"
    chmod +x "$BATS_TEST_TMPDIR/nc/scripts/skill-review-context.sh"
    run "$BREW_BASH" "$BATS_TEST_TMPDIR/nc/scripts/skill-review-context.sh"
    [ "$status" -eq 1 ]
    printf '%s\n' "$output" "$stderr" | grep -q 'no criteria.md'
}
