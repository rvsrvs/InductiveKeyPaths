#!/usr/bin/env bats
# Tests for post-merge.sh classification (no network / no real tag).
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    POST_MERGE="$ROOT/.claude/skills/gh-pr-merge/scripts/post-merge.sh"
    FAKE_BIN="$(mktemp -d)"
    # Fake gh: reads fixture JSON from GH_PR_FIXTURE
    cat >"$FAKE_BIN/gh" <<'EOF'
#!/opt/homebrew/bin/bash
set -euo pipefail
if [[ "${1:-}" == "pr" && "${2:-}" == "view" ]]; then
    cat "${GH_PR_FIXTURE:?}"
    exit 0
fi
echo "unexpected gh $*" >&2
exit 1
EOF
    chmod +x "$FAKE_BIN/gh"
    export PATH="$FAKE_BIN:$PATH"
}

teardown() {
    rm -rf "$FAKE_BIN"
}

@test "non-plan PR title → NO_TAG=true exit 0" {
    export GH_PR_FIXTURE
    GH_PR_FIXTURE="$(mktemp)"
    cat >"$GH_PR_FIXTURE" <<'JSON'
{"state":"MERGED","title":"gh-pr-create: require plan-land-prep for plan-final PRs","mergeCommit":{"oid":"abc"},"url":"https://example/pr/118"}
JSON
    run "$BREW_BASH" "$POST_MERGE" --pr 118
    rm -f "$GH_PR_FIXTURE"
    [ "$status" -eq 0 ]
    [[ "$output" == *"CLASS=NON_PLAN"* ]]
    [[ "$output" == *"NO_TAG=true"* ]]
    [[ "$output" == *"STATUS=no-tag-ordinary-merge"* ]]
}

@test "plan-final PR title → would call tag-after-merge (CLASS=PLAN_FINAL)" {
    export GH_PR_FIXTURE
    GH_PR_FIXTURE="$(mktemp)"
    cat >"$GH_PR_FIXTURE" <<'JSON'
{"state":"MERGED","title":"Plan 2026-08-02-example · Phase 6 — land 0.3.25","mergeCommit":{"oid":"def"},"url":"https://example/pr/109"}
JSON
    # Intercept tag-after-merge by putting a fake earlier on PATH is hard (absolute path).
    # Instead assert classification lines before exec: run with bash -x is noisy.
    # Stub: replace tag-after-merge temporarily is invasive. Parse only: if CLASS is set
    # before exec, we need a --classify-only flag OR fake the tag-after script.
    # Add env POST_MERGE_CLASSIFY_ONLY for tests.
    run env POST_MERGE_CLASSIFY_ONLY=1 "$BREW_BASH" "$POST_MERGE" --pr 109
    rm -f "$GH_PR_FIXTURE"
    [ "$status" -eq 0 ]
    [[ "$output" == *"CLASS=PLAN_FINAL"* ]]
    [[ "$output" == *"PLAN_LABEL=2026-08-02-example"* ]]
    [[ "$output" == *"PROSPECTIVE_VERSION=0.3.25"* ]]
    [[ "$output" == *"NO_TAG=false"* ]]
}

@test "not MERGED → exit 1" {
    export GH_PR_FIXTURE
    GH_PR_FIXTURE="$(mktemp)"
    cat >"$GH_PR_FIXTURE" <<'JSON'
{"state":"OPEN","title":"WIP","mergeCommit":null,"url":"https://example/pr/1"}
JSON
    run "$BREW_BASH" "$POST_MERGE" --pr 1
    rm -f "$GH_PR_FIXTURE"
    [ "$status" -eq 1 ]
}
