#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/check-doc-links.sh — the dangling relative-Markdown-link
# checker. Each test builds a throwaway git repo (the script resolves paths via
# `git rev-parse --show-toplevel`) with real *.md fixtures, then asserts the checker
# passes on resolved links and fails on a dangling one.

setup() {
    SCRIPT="$(git rev-parse --show-toplevel)/.claude/scripts/check-doc-links.sh"
    FIXTURE="$(mktemp -d)"
    git -C "$FIXTURE" init -q
    git -C "$FIXTURE" config user.email test@example.com
    git -C "$FIXTURE" config user.name test
    ORIG_PWD="$PWD"
    cd "$FIXTURE"
}

teardown() {
    cd "$ORIG_PWD"
    rm -rf "$FIXTURE"
}

commit_all() {
    git -C "$FIXTURE" add -A
    git -C "$FIXTURE" commit -qm fixture
}

# A file linking to a sibling that exists → passes.
@test "resolved relative link → exit 0" {
    printf '# A\n\nSee [B](b.md).\n' >a.md
    printf '# B\n' >b.md
    commit_all

    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"all relative *.md links"* ]]
}

# A file linking to a missing sibling → fails and names the dangling link.
@test "dangling relative link → exit 1" {
    printf '# A\n\nSee [Gone](missing.md).\n' >a.md
    commit_all

    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"DANGLING: a.md -> missing.md"* ]]
}

# An inline link with a matching heading fragment.
@test "link with good #fragment → exit 0" {
    printf '# A\n\nSee [B](b.md#section).\n' >a.md
    printf '# B\n\n## section\n' >b.md
    commit_all

    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
}

@test "link with bad #fragment → exit 1" {
    printf '# A\n\nSee [B](b.md#no-such-heading).\n' >a.md
    printf '# B\n\n## section\n' >b.md
    commit_all

    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"BAD-FRAGMENT"* ]]
}

@test "bare path-like md mention to existing file → exit 0" {
    mkdir -p sub
    printf '# A\n\nSee `sub/b.md` for details.\n' >a.md
    printf '# B\n' >sub/b.md
    commit_all

    CHECK_DOC_BARE=1 run env CHECK_DOC_BARE=1 "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
}

@test "bare path-like md mention missing file → exit 1" {
    printf '# A\n\nSee `sub/missing.md` for details.\n' >a.md
    commit_all

    run env CHECK_DOC_BARE=1 "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"BARE-MISSING"* ]]
}

@test "free-prose section marks do not fail → exit 0" {
    printf '# A\n\nSee section §4–§6 of the guide.\n' >a.md
    commit_all

    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
}

# External schemes and absolute paths are never treated as dangling.
@test "http/https/mailto/absolute links are ignored → exit 0" {
    {
        printf '# A\n\n'
        printf '[x](https://example.com/page.md)\n'
        printf '[y](http://example.com/page.md)\n'
        printf '[z](mailto:someone@example.com)\n'
        printf '[w](/absolute/path.md)\n'
    } >a.md
    commit_all

    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
}

# Reference-style link definitions are checked too.
@test "reference-style definition to a missing file → exit 1" {
    printf '# A\n\nSee [ref][r].\n\n[r]: gone.md\n' >a.md
    commit_all

    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"DANGLING: a.md -> gone.md"* ]]
}

# A link into a subdirectory resolves relative to the containing file.
@test "link into a subdirectory → exit 0" {
    mkdir -p sub
    printf '# A\n\nSee [C](sub/c.md).\n' >a.md
    printf '# C\n' >sub/c.md
    commit_all

    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
}

# A root-relative link written from a file in a subdirectory (dir-relative would
# yield sub/sub/root.md) resolves against the repo root instead of dangling.
@test "root-relative link from a subdirectory file → exit 0" {
    mkdir -p sub
    printf '# Root\n' >root.md
    printf '# S\n\nSee [Root](root.md).\n' >sub/s.md
    commit_all

    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"all relative *.md links"* ]]
}

@test "docLinksStillCatchesDangling" {
    printf '# A\n\nSee [Gone](missing.md).\n' >a.md
    commit_all
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"DANGLING: a.md -> missing.md"* ]]
}

@test "docLinksFlagsTwoNodeCycle" {
    printf '# A\n\nSee [B](b.md).\n' >a.md
    printf '# B\n\nSee [A](a.md).\n' >b.md
    commit_all
    run "$BREW_BASH" "$SCRIPT" --cycles
    [ "$status" -eq 1 ]
    [[ "$output" == *"CYCLE"* ]] || [[ "$output" == *"cycle"* ]]
}

@test "docLinksAllowsDag" {
    printf '# A\n\nSee [B](b.md).\n' >a.md
    printf '# B\n\nSee [C](c.md).\n' >b.md
    printf '# C\n' >c.md
    commit_all
    run "$BREW_BASH" "$SCRIPT" --cycles
    [ "$status" -eq 0 ]
    [[ "$output" != *"skipping: --cycles"* ]]
}

# Link syntax appearing inside `inline code` or a fenced code block is a documented
# example, not a real link, and must not be reported as dangling.
@test "link syntax inside code is ignored → exit 0" {
    {
        printf '# A\n\n'
        printf 'Example: `[text](missing.md)` in an inline span.\n\n'
        printf '```\n[text](alsogone.md)\n```\n'
    } >a.md
    commit_all

    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 0 ]
}
