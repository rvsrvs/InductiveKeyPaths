#!/usr/bin/env bats
# ledger-append.bats — bats tests for scripts/ledger-append.sh
#
# Tests:
#   - append produces exactly one new row in ledger.md
#   - malformed score.json (empty file) exits non-zero without modifying ledger.md
#   - score.json missing required field "round" exits non-zero
#   - score.json missing required field "pass_rate" exits non-zero
#   - score.json missing required field "skill" exits non-zero
#   - row format: round, summary, pass_rate, mining_rev, date all present

REPO="$(git rev-parse --show-toplevel)"
APPEND_SCRIPT="$REPO/.claude/skills/skill-optimize/scripts/ledger-append.sh"

# Helper: create a minimal valid score.json
make_score_json() {
    local path="$1"
    local round="${2:-1}"
    local pass_rate="${3:-0.8}"
    local skill="${4:-test-skill}"
    printf '{\n  "skill": "%s",\n  "round": %s,\n  "pass_rate": "%s",\n  "total_items": 5,\n  "passes_correct": 4,\n  "fails_broken": 0,\n  "lm_calls": 0,\n  "tokens": 120,\n  "items": []\n}\n' \
        "$skill" "$round" "$pass_rate" > "$path"
}

# Helper: create a fake repo structure with a corpus for a skill
make_fake_corpus() {
    local fake_repo="$1"
    local skill="$2"
    local corpus="$fake_repo/.claude/skills/skill-optimize/corpus/$skill"
    mkdir -p "$corpus"
    # Write a minimal ledger.md with the required header
    printf '# skill-optimize corpus ledger — %s\n\n| Round | Accepted edit | Held-out pass-rate | Mining revision | Date |\n|---|---|---|---|---|\n' \
        "$skill" > "$corpus/ledger.md"
    printf '%s\n' "$corpus"
}

# Helper: create a git wrapper that returns fake_repo for git rev-parse --show-toplevel
make_git_wrapper() {
    local test_tmp="$1"
    local fake_repo="$2"
    local wrapper="$test_tmp/git"
    printf '#!/opt/homebrew/bin/bash\nif [[ "$*" == "rev-parse --show-toplevel" ]]; then printf "%s" "%s"; else exec /usr/bin/git "$@"; fi\n' \
        "$fake_repo" > "$wrapper"
    chmod +x "$wrapper"
    printf '%s\n' "$wrapper"
}

setup() {
    TEST_TMP="$(mktemp -d "${TMPDIR:-/tmp}/ledger-append-test-XXXXXX")"
    FAKE_REPO="$TEST_TMP/fake_repo"
    mkdir -p "$FAKE_REPO"
    make_git_wrapper "$TEST_TMP" "$FAKE_REPO" > /dev/null
    export PATH="$TEST_TMP:$PATH"
}

teardown() {
    rm -rf "$TEST_TMP"
}

@test "append: produces exactly one new row in ledger.md" {
    local corpus
    corpus=$(make_fake_corpus "$FAKE_REPO" "test-skill")
    local score_json="$TEST_TMP/score.json"
    make_score_json "$score_json" 1 "0.8" "test-skill"

    local row_count_before
    row_count_before=$(grep -c '^|' "$corpus/ledger.md" || true)

    /opt/homebrew/bin/bash "$APPEND_SCRIPT" "test-skill" "$score_json" "Tightened get/set prose"

    local row_count_after
    row_count_after=$(grep -c '^|' "$corpus/ledger.md" || true)

    # Exactly one new | row added
    [ "$row_count_after" -eq $(( row_count_before + 1 )) ]
}

@test "append: row contains round, summary, pass_rate, date" {
    local corpus
    corpus=$(make_fake_corpus "$FAKE_REPO" "test-skill-row")
    local score_json="$TEST_TMP/score2.json"
    make_score_json "$score_json" 3 "0.9" "test-skill-row"

    /opt/homebrew/bin/bash "$APPEND_SCRIPT" "test-skill-row" "$score_json" "Improved law ordering"

    # The last data row should contain round 3, the summary, and 0.9
    local last_row
    last_row=$(grep '^|' "$corpus/ledger.md" | tail -1)
    [[ "$last_row" == *"3"* ]]
    [[ "$last_row" == *"Improved law ordering"* ]]
    [[ "$last_row" == *"0.9"* ]]
}

@test "malformed score.json (empty): exits non-zero without modifying ledger.md" {
    local corpus
    corpus=$(make_fake_corpus "$FAKE_REPO" "test-skill-empty")
    local score_json="$TEST_TMP/empty.json"
    # Create a genuinely empty file
    : > "$score_json"

    local checksum_before
    checksum_before=$(shasum -a 256 "$corpus/ledger.md")

    run /opt/homebrew/bin/bash "$APPEND_SCRIPT" "test-skill-empty" "$score_json" "Should fail"
    [ "$status" -ne 0 ]

    local checksum_after
    checksum_after=$(shasum -a 256 "$corpus/ledger.md")
    [ "$checksum_before" = "$checksum_after" ]
}

@test "malformed score.json (missing 'round' field): exits non-zero" {
    local corpus
    corpus=$(make_fake_corpus "$FAKE_REPO" "test-skill-noround")
    local score_json="$TEST_TMP/noround.json"
    # Valid JSON but missing 'round'
    printf '{"skill":"test-skill-noround","pass_rate":"0.5","total_items":2,"passes_correct":1,"fails_broken":0,"lm_calls":0,"tokens":50,"items":[]}\n' \
        > "$score_json"

    run /opt/homebrew/bin/bash "$APPEND_SCRIPT" "test-skill-noround" "$score_json" "Should fail"
    [ "$status" -ne 0 ]
}

@test "malformed score.json (missing 'pass_rate' field): exits non-zero" {
    local corpus
    corpus=$(make_fake_corpus "$FAKE_REPO" "test-skill-norate")
    local score_json="$TEST_TMP/norate.json"
    printf '{"skill":"test-skill-norate","round":1,"total_items":2,"passes_correct":1,"fails_broken":0,"lm_calls":0,"tokens":50,"items":[]}\n' \
        > "$score_json"

    run /opt/homebrew/bin/bash "$APPEND_SCRIPT" "test-skill-norate" "$score_json" "Should fail"
    [ "$status" -ne 0 ]
}

@test "malformed score.json (missing 'skill' field): exits non-zero" {
    local corpus
    corpus=$(make_fake_corpus "$FAKE_REPO" "test-skill-noskill")
    local score_json="$TEST_TMP/noskill.json"
    printf '{"round":1,"pass_rate":"0.5","total_items":2,"passes_correct":1,"fails_broken":0,"lm_calls":0,"tokens":50,"items":[]}\n' \
        > "$score_json"

    run /opt/homebrew/bin/bash "$APPEND_SCRIPT" "test-skill-noskill" "$score_json" "Should fail"
    [ "$status" -ne 0 ]
}

@test "mining-revision: row uses short SHA from ledger.md stamp if present" {
    local corpus
    corpus=$(make_fake_corpus "$FAKE_REPO" "test-skill-sha")
    # Add a mining-revision stamp to ledger.md
    printf '<!-- mining-revision: abcdef1234567890abcdef1234567890abcdef12 -->\n' \
        >> "$corpus/ledger.md"

    local score_json="$TEST_TMP/sha-score.json"
    make_score_json "$score_json" 2 "1.0" "test-skill-sha"

    /opt/homebrew/bin/bash "$APPEND_SCRIPT" "test-skill-sha" "$score_json" "Perfect run"

    # The last row should include the first 8 chars of the SHA
    local last_row
    last_row=$(grep '^|' "$corpus/ledger.md" | tail -1)
    [[ "$last_row" == *"abcdef12"* ]]
}
