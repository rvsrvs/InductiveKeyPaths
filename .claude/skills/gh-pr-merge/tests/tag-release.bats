#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for gh-pr-merge/scripts/tag-release.sh — the land-time compute → tag →
# push → retry-on-collision driver (Plan 3.2 Phase 4).
#
# `git push origin <tag>` is atomic and rejects a duplicate tag. These tests
# replace `git` with a PATH shim that forwards every subcommand to the real git
# except `push` and `fetch`:
#   push  — scripted to fail a configurable number of times before succeeding,
#           simulating a parallel plan-final merge grabbing the version first.
#           On a scripted rejection it records the colliding tag in a "remote"
#           file (it does NOT plant it locally, since tag-release.sh then deletes
#           its own local tag of that name).
#   fetch — re-plants every recorded "remote" tag locally, mirroring how a real
#           `git fetch --tags` pulls back the competitor's tag after the reject.
# The retry's `next-version.sh` recompute then sees the bumped max.
load 'lib/test-utils.bash'
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

TAG_RELEASE="${_GH_PR_MERGE_DIR}/scripts/tag-release.sh"

# Build a temp repo with one tag and a `git` shim on PATH. FAIL_PUSHES controls
# how many push attempts the shim rejects before the first success.
setup_repo() {
    local base_tag="$1" fail_pushes="$2"
    TMP="$(mktemp -d)"
    REAL_GIT="$(command -v git)"
    (
        cd "$TMP" || exit 1
        "$REAL_GIT" init --quiet
        "$REAL_GIT" config user.email t@t.t
        "$REAL_GIT" config user.name t
        "$REAL_GIT" commit --quiet --allow-empty -m init
        "$REAL_GIT" tag "$base_tag"
    )
    mkdir "$TMP/bin"
    cat >"$TMP/bin/git" <<SHIM
#!/usr/bin/env bash
# git shim: forward to the real git except scripted 'push' / 'fetch'.
STATE="$TMP/push_attempts"
REMOTE="$TMP/remote_tags"
FAIL_PUSHES=$fail_pushes
if [[ "\$1" == "push" ]]; then
    n=0
    [[ -f "\$STATE" ]] && n="\$(cat "\$STATE")"
    n=\$((n + 1))
    echo "\$n" >"\$STATE"
    if (( n <= FAIL_PUSHES )); then
        # Simulate a competitor holding this version: record it as a remote tag
        # (a later 'fetch' re-plants it), then reject the push.
        tag="\${!#}"
        echo "\$tag" >>"\$REMOTE"
        echo "! [rejected] \$tag (already exists)" >&2
        exit 1
    fi
    exit 0
fi
if [[ "\$1" == "fetch" ]]; then
    # Pull back every recorded competitor tag, as a real fetch --tags would.
    if [[ -f "\$REMOTE" ]]; then
        while read -r t; do "$REAL_GIT" tag "\$t" 2>/dev/null || true; done <"\$REMOTE"
    fi
    exit 0
fi
exec "$REAL_GIT" "\$@"
SHIM
    chmod +x "$TMP/bin/git"
}

teardown() {
    [[ -n "${TMP:-}" ]] && rm -rf "$TMP"
    return 0
}

# ---------------------------------------------------------------------------
# Success on first push: prints TAGGED= with the bumped version
# ---------------------------------------------------------------------------

@test "clean push: minor bump of 0.3.0 tags and prints TAGGED=0.4.0" {
    setup_repo 0.3.0 0
    run "$BREW_BASH" -c "cd '$TMP' && PATH='$TMP/bin:$PATH' "$BREW_BASH" '$TAG_RELEASE' --bump minor --message 'Plan X complete'"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" TAGGED)" = "0.4.0" ]
}

# ---------------------------------------------------------------------------
# Collision then success: retry recomputes against the bumped max
# ---------------------------------------------------------------------------

@test "one collision: retry recomputes 0.4.0 → 0.5.0 and prints TAGGED=0.5.0" {
    setup_repo 0.3.0 1
    run "$BREW_BASH" -c "cd '$TMP' && PATH='$TMP/bin:$PATH' "$BREW_BASH" '$TAG_RELEASE' --bump minor --message 'Plan X complete'"
    [ "$status" -eq 0 ]
    # First attempt computes 0.4.0, push rejected + 0.4.0 planted locally; the
    # retry recomputes against the new max 0.4.0 → 0.5.0 and succeeds.
    [ "$(emitted "$output" TAGGED)" = "0.5.0" ]
}

# ---------------------------------------------------------------------------
# --plan-label: the annotated tag message carries a `plan: <label>` trailer
# (Plan 3.8 D2, tag→plan binding). The shim's push succeeds, so the annotated
# tag object persists locally and its message is asserted exactly.
# ---------------------------------------------------------------------------

@test "--plan-label appends the exact 'plan: <label>' tag-message trailer" {
    setup_repo 0.3.0 0
    run "$BREW_BASH" -c "cd '$TMP' && PATH='$TMP/bin:$PATH' "$BREW_BASH" '$TAG_RELEASE' --bump minor --message 'Plan 3.8 complete — date-slug naming' --plan-label Plan3.8"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" TAGGED)" = "0.4.0" ]
    # Read the annotated tag's message body from the local tag object.
    local msg
    msg="$(cd "$TMP" && "$REAL_GIT" tag -l --format='%(contents)' 0.4.0)"
    [ "$msg" = "$(printf 'Plan 3.8 complete — date-slug naming\n\nplan: Plan3.8\n')" ]
}

@test "no --plan-label: tag message has no 'plan:' trailer" {
    setup_repo 0.3.0 0
    run "$BREW_BASH" -c "cd '$TMP' && PATH='$TMP/bin:$PATH' "$BREW_BASH" '$TAG_RELEASE' --bump minor --message 'Plan X complete'"
    [ "$status" -eq 0 ]
    local msg
    msg="$(cd "$TMP" && "$REAL_GIT" tag -l --format='%(contents)' 0.4.0)"
    [[ "$msg" != *"plan:"* ]]
}

# ---------------------------------------------------------------------------
# Retry budget exhausted: non-zero exit with a message
# ---------------------------------------------------------------------------

@test "exhausted retries: exits 1 with a message" {
    setup_repo 0.3.0 9
    run "$BREW_BASH" -c "cd '$TMP' && PATH='$TMP/bin:$PATH' "$BREW_BASH" '$TAG_RELEASE' --bump minor --message 'Plan X complete' --max-retries 2"
    [ "$status" -eq 1 ]
    [[ "$output" == *"could not push a unique version tag"* ]]
}

# ---------------------------------------------------------------------------
# Bad input: missing required args
# ---------------------------------------------------------------------------

@test "missing --message exits 1" {
    run "$BREW_BASH" "$TAG_RELEASE" --bump minor
    [ "$status" -eq 1 ]
    [[ "$output" == *"--bump and --message required"* ]]
}

@test "missing --bump exits 1" {
    run "$BREW_BASH" "$TAG_RELEASE" --message "x"
    [ "$status" -eq 1 ]
    [[ "$output" == *"--bump and --message required"* ]]
}

# ---------------------------------------------------------------------------
# --commit: tag an explicit SHA (not HEAD) so land never tags the pre-squash tip
# ---------------------------------------------------------------------------

@test "--commit tags the given SHA even when HEAD is a different commit" {
    setup_repo 0.3.0 0
    # Second commit becomes HEAD; first commit is the "merge" we want tagged.
    merge_sha="$("$REAL_GIT" -C "$TMP" rev-parse HEAD)"
    "$REAL_GIT" -C "$TMP" commit --quiet --allow-empty -m tip
    tip_sha="$("$REAL_GIT" -C "$TMP" rev-parse HEAD)"
    [[ "$merge_sha" != "$tip_sha" ]]
    run "$BREW_BASH" -c "cd '$TMP' && PATH='$TMP/bin:$PATH' "$BREW_BASH" '$TAG_RELEASE' \
        --bump minor --message 'land' --commit '$merge_sha'"
    [ "$status" -eq 0 ]
    [ "$(emitted "$output" TAGGED)" = "0.4.0" ]
    tagged="$("$REAL_GIT" -C "$TMP" rev-list -n1 0.4.0)"
    [ "$tagged" = "$merge_sha" ]
    [ "$tagged" != "$tip_sha" ]
    # HEAD unchanged
    [ "$("$REAL_GIT" -C "$TMP" rev-parse HEAD)" = "$tip_sha" ]
}

@test "--commit with a missing SHA exits 1 without tagging HEAD" {
    setup_repo 0.3.0 0
    tip_sha="$("$REAL_GIT" -C "$TMP" rev-parse HEAD)"
    run "$BREW_BASH" -c "cd '$TMP' && PATH='$TMP/bin:$PATH' "$BREW_BASH" '$TAG_RELEASE' \
        --bump minor --message 'land' --commit deadbeefdeadbeefdeadbeefdeadbeefdeadbeef"
    [ "$status" -eq 1 ]
    [[ "$output" == *"not a commit object"* ]]
    # No new version tag planted on HEAD
    [ "$("$REAL_GIT" -C "$TMP" tag --list 0.4.0 | wc -l | tr -d ' ')" -eq 0 ]
    [ "$("$REAL_GIT" -C "$TMP" rev-parse HEAD)" = "$tip_sha" ]
}

@test "unknown argument exits 1" {
    run "$BREW_BASH" "$TAG_RELEASE" --bump minor --message x --bogus y
    [ "$status" -eq 1 ]
    [[ "$output" == *"unknown argument"* ]]
}
