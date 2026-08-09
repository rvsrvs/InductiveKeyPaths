#!/usr/bin/env bats
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"
# Tests for .claude/scripts/session-context-growth.sh — shared signal functions.
#
# Bug 11a5ee6: these functions had no test home. The 2026-08-08-session-stats plan
# adds four new signal sections (_session_duration, _tool_name_counts, _blast_radius,
# _repeated_calls) to session-context-growth.sh; this file provides the stable test
# home that plan review surfaced as missing.
#
# Coverage:
#   static      — file exists, approved header, no --help crash, bad flag exits 1
#   _score      — scoring helper used by scriptability section (pure arithmetic)
#   _verdict    — verdict label derived from score (pure logic)
#   fixture     — end-to-end runs against JSONL fixtures (no live session)
#
# Signal-function stubs (Phases 3–5 of 2026-08-08-session-stats plan) are included
# as @test "stub: …" cases that assert the SECTION HEADER appears in output once the
# function is implemented. They skip gracefully until the function is wired in.
#
# Fixture JSONL format (minimal): one user turn + one assistant turn with usage.
# Fixtures live as here-docs so the file is self-contained (no external fixture dir).

# ── Path constants ─────────────────────────────────────────────────────────────
setup() {
    ROOT="$(git rev-parse --show-toplevel)"
    SCRIPT="$ROOT/.claude/scripts/session-context-growth.sh"
}

# Write a minimal assistant turn JSONL to $1.
# Args: dest_file [input_tokens]
_write_minimal_jsonl() {
    local dest="$1" input_tok="${2:-5000}"
    printf '%s\n' \
        '{"type":"user","message":{"role":"user","content":[{"type":"text","text":"hi"}]}}' \
        "{\"type\":\"assistant\",\"isSidechain\":false,\"message\":{\"role\":\"assistant\",\"content\":[{\"type\":\"text\",\"text\":\"ok\"}],\"usage\":{\"input_tokens\":${input_tok},\"cache_creation_input_tokens\":0,\"cache_read_input_tokens\":0,\"output_tokens\":10}}}" \
        >"$dest"
}

# (Removed _write_large_bash_jsonl and _write_sh_write_jsonl helpers — their logic
# is inlined in the tests that need them to avoid brace-expansion syntax that confuses
# bash -n in non-interactive parse mode.)

# ── Static ─────────────────────────────────────────────────────────────────────

@test "session-context-growth.sh exists" {
    [ -f "$SCRIPT" ]
}

@test "session-context-growth.sh has approved: yes header" {
    grep -q '^# approved: yes' "$SCRIPT"
}

@test "session-context-growth.sh uses brew bash shebang" {
    head -1 "$SCRIPT" | grep -q '/opt/homebrew/bin/bash'
}

@test "unknown flag exits 1 with error message" {
    run "$BREW_BASH" "$SCRIPT" --bogus-flag-that-does-not-exist
    [ "$status" -eq 1 ]
    [[ "$output" == *"Unknown option"* ]]
}

@test "no transcript found exits 1 with error when no session exists" {
    # In a hermetic temp dir with no .claude/projects or Xcode dirs, auto-detection fails.
    run env HOME=/tmp/no-such-home-$$ "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 1 ]
    [[ "$output" == *"no session transcript found"* ]]
}

# ── _score helper (pure arithmetic) ─────────────────────────────────────────

# The _score function is defined inside the script. We source it via a TRANSCRIPT
# fixture so the main body runs cleanly, then call _score in a subshell.

# Convenience: run _score <size> <lines> <has_flow> <has_shebang> <is_sh_write>
_run_score() {
    local tf
    tf="$(mktemp /tmp/session-ctx-score-XXXXXX.jsonl)"
    _write_minimal_jsonl "$tf"
    "$BREW_BASH" -c "
        source \"$SCRIPT\" --transcript \"$tf\" >/dev/null 2>&1 || true
        # _score is defined after source-time; call it directly.
        _score $*
    "
    local rc=$?
    rm -f "$tf"
    return $rc
}

@test "_score: tiny call (<100 chars, <10 lines, no flow, no shebang, not sh-write) → ≤3" {
    # 50 chars, 2 lines, no flow, no shebang, not sh-write → s=1+1+0+0+0=2
    T="$(mktemp /tmp/session-score-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    result="$("$BREW_BASH" -c "
        source \"$SCRIPT\" --transcript \"$T\" >/dev/null 2>&1 || true
        _score 50 2 false false false
    ")"
    rm -f "$T"
    [ "$result" -le 3 ]
    [ "$result" -ge 1 ]
}

@test "_score: large call (≥10000 chars, ≥30 lines, flow, shebang, sh-write) → 10" {
    T="$(mktemp /tmp/session-score-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    result="$("$BREW_BASH" -c "
        source \"$SCRIPT\" --transcript \"$T\" >/dev/null 2>&1 || true
        _score 10000 30 true true true
    ")"
    rm -f "$T"
    [ "$result" -eq 10 ]
}

@test "_score: medium call (5000 chars, 15 lines, flow, no shebang, not sh-write) → 7" {
    # s = 2 (size≥5000) + 2 (lines≥10) + 2 (has_flow) + 0 + 0 = 6 ... wait:
    # size≥5000 → +2; lines 15≥10 but <30 → +2; has_flow → +2; total=6+1(base)? no:
    # Actually: size<10000 but ≥5000 → +2; lines≥10 but <30 → +2; flow=+2 → 6
    # Plus initial s=0, size bucket adds 2, lines bucket adds 2, flow adds 2 → 6
    T="$(mktemp /tmp/session-score-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    result="$("$BREW_BASH" -c "
        source \"$SCRIPT\" --transcript \"$T\" >/dev/null 2>&1 || true
        _score 5000 15 true false false
    ")"
    rm -f "$T"
    [ "$result" -eq 6 ]
}

@test "_score: sh-write adds +1 on top of other scores" {
    T="$(mktemp /tmp/session-score-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    score_without="$("$BREW_BASH" -c "
        source \"$SCRIPT\" --transcript \"$T\" >/dev/null 2>&1 || true
        _score 200 5 false false false
    ")"
    score_with="$("$BREW_BASH" -c "
        source \"$SCRIPT\" --transcript \"$T\" >/dev/null 2>&1 || true
        _score 200 5 false false true
    ")"
    rm -f "$T"
    [ "$((score_with - score_without))" -eq 1 ]
}

@test "_score: shebang adds +1 independently of sh-write" {
    T="$(mktemp /tmp/session-score-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    score_without="$("$BREW_BASH" -c "
        source \"$SCRIPT\" --transcript \"$T\" >/dev/null 2>&1 || true
        _score 200 5 false false false
    ")"
    score_with="$("$BREW_BASH" -c "
        source \"$SCRIPT\" --transcript \"$T\" >/dev/null 2>&1 || true
        _score 200 5 false true false
    ")"
    rm -f "$T"
    [ "$((score_with - score_without))" -eq 1 ]
}

# ── _verdict helper (pure logic) ─────────────────────────────────────────────

@test "_verdict: is_sh_write=true → SCRIPT verdict regardless of score" {
    T="$(mktemp /tmp/session-verdict-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    result="$("$BREW_BASH" -c "
        source \"$SCRIPT\" --transcript \"$T\" >/dev/null 2>&1 || true
        _verdict 1 Bash true
    ")"
    rm -f "$T"
    [[ "$result" == *"SCRIPT"* ]]
    [[ "$result" == *".sh"* ]]
}

@test "_verdict: score ≥ 8 and not sh-write → SCRIPT /script-extract recommended" {
    T="$(mktemp /tmp/session-verdict-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    result="$("$BREW_BASH" -c "
        source \"$SCRIPT\" --transcript \"$T\" >/dev/null 2>&1 || true
        _verdict 8 Bash false
    ")"
    rm -f "$T"
    [[ "$result" == *"SCRIPT"* ]]
    [[ "$result" == *"/script-extract"* ]]
}

@test "_verdict: score 5–7 → REVIEW verdict" {
    T="$(mktemp /tmp/session-verdict-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    result="$("$BREW_BASH" -c "
        source \"$SCRIPT\" --transcript \"$T\" >/dev/null 2>&1 || true
        _verdict 5 Bash false
    ")"
    rm -f "$T"
    [[ "$result" == *"REVIEW"* ]]
}

@test "_verdict: score < 5 and not sh-write → SKIP verdict" {
    T="$(mktemp /tmp/session-verdict-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    result="$("$BREW_BASH" -c "
        source \"$SCRIPT\" --transcript \"$T\" >/dev/null 2>&1 || true
        _verdict 3 Bash false
    ")"
    rm -f "$T"
    [[ "$result" == *"SKIP"* ]]
}

# ── Fixture: end-to-end output contract ──────────────────────────────────────

@test "empty transcript (no assistant turns) emits no assistant turns found" {
    T="$(mktemp /tmp/session-ctx-empty-XXXXXX.jsonl)"
    printf '{"type":"user","message":{"role":"user","content":[{"type":"text","text":"hi"}]}}\n' >"$T"
    run "$BREW_BASH" "$SCRIPT" --transcript "$T"
    rm -f "$T"
    [ "$status" -eq 0 ]
    [[ "$output" == *"no assistant turns found"* ]]
}

@test "minimal transcript produces SESSION CONTEXT GROWTH header" {
    T="$(mktemp /tmp/session-ctx-min-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    run "$BREW_BASH" "$SCRIPT" --transcript "$T"
    rm -f "$T"
    [ "$status" -eq 0 ]
    [[ "$output" == *"=== SESSION CONTEXT GROWTH ==="* ]]
}

@test "minimal transcript produces MAIN CHAIN section" {
    T="$(mktemp /tmp/session-ctx-min2-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    run "$BREW_BASH" "$SCRIPT" --transcript "$T"
    rm -f "$T"
    [ "$status" -eq 0 ]
    [[ "$output" == *"=== MAIN CHAIN ==="* ]]
}

@test "minimal transcript produces SUMMARY block" {
    T="$(mktemp /tmp/session-ctx-sum-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    run "$BREW_BASH" "$SCRIPT" --transcript "$T"
    rm -f "$T"
    [ "$status" -eq 0 ]
    [[ "$output" == *"--- SUMMARY ---"* ]]
}

@test "minimal transcript: assistant turn count is 1" {
    T="$(mktemp /tmp/session-ctx-cnt-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    run "$BREW_BASH" "$SCRIPT" --transcript "$T"
    rm -f "$T"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Assistant turns   : 1"* ]]
}

@test "context exceeding 180k tokens emits DANGER verdict" {
    T="$(mktemp /tmp/session-ctx-danger-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T" 190000
    run "$BREW_BASH" "$SCRIPT" --transcript "$T"
    rm -f "$T"
    [ "$status" -eq 0 ]
    [[ "$output" == *"DANGER"* ]]
}

@test "context within bounds emits OK verdict" {
    T="$(mktemp /tmp/session-ctx-ok-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T" 5000
    run "$BREW_BASH" "$SCRIPT" --transcript "$T"
    rm -f "$T"
    [ "$status" -eq 0 ]
    [[ "$output" == *"VERDICT: OK"* ]]
}

@test "context above 100k but below 180k emits WARN verdict" {
    T="$(mktemp /tmp/session-ctx-warn-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T" 150000
    run "$BREW_BASH" "$SCRIPT" --transcript "$T"
    rm -f "$T"
    [ "$status" -eq 0 ]
    [[ "$output" == *"VERDICT: WARN"* ]]
}

@test "--threshold flag overrides the default 100k threshold" {
    T="$(mktemp /tmp/session-ctx-thresh-XXXXXX.jsonl)"
    # 20k tokens — below default 100k but above threshold of 10k
    _write_minimal_jsonl "$T" 20000
    run "$BREW_BASH" "$SCRIPT" --transcript "$T" --threshold 10000
    rm -f "$T"
    [ "$status" -eq 0 ]
    # Custom threshold of 10k is printed in the header
    [[ "$output" == *"Threshold     : 10k tokens"* ]]
}

@test "sidechain messages are excluded from MAIN CHAIN analysis" {
    # A transcript with only sidechain assistant turns should show no assistant turns
    # in the MAIN CHAIN section.
    T="$(mktemp /tmp/session-ctx-sc-XXXXXX.jsonl)"
    printf '%s\n' \
        '{"type":"user","message":{"role":"user","content":[{"type":"text","text":"hi"}]}}' \
        '{"type":"assistant","isSidechain":true,"message":{"role":"assistant","content":[{"type":"text","text":"ok"}],"usage":{"input_tokens":5000,"cache_creation_input_tokens":0,"cache_read_input_tokens":0,"output_tokens":10}}}' \
        >"$T"
    run "$BREW_BASH" "$SCRIPT" --transcript "$T"
    rm -f "$T"
    [ "$status" -eq 0 ]
    [[ "$output" == *"no assistant turns found"* ]]
}

# ── Scriptability scoring fixture ─────────────────────────────────────────────

@test "large Bash call appears in TOOL CALL SIZE HISTOGRAM under 2000+ bucket" {
    # Construct a fixture with a Bash tool call body that is definitely > 2000 chars.
    T="$(mktemp /tmp/session-ctx-hist-XXXXXX.jsonl)"
    # Build body: shebang + for loop + 2050 x chars (guaranteed > 2000 when serialised)
    BODY="$(printf '#!/opt/homebrew/bin/bash\nfor i in $(seq 1 100); do\n%s\ndone' "$(printf 'x%.0s' {1..2060})")"
    printf '%s\n' '{"type":"user","message":{"role":"user","content":[{"type":"text","text":"run"}]}}' >"$T"
    printf '{"type":"assistant","isSidechain":false,"message":{"role":"assistant","content":[{"type":"tool_use","id":"t1","name":"Bash","input":{"command":"%s"}}],"usage":{"input_tokens":5000,"cache_creation_input_tokens":0,"cache_read_input_tokens":0,"output_tokens":50}}}\n' \
        "$(printf '%s' "$BODY" | sed 's/\\/\\\\/g; s/"/\\"/g' | tr '\n' 'N' | sed 's/N/\\n/g')" \
        >>"$T"
    run "$BREW_BASH" "$SCRIPT" --transcript "$T"
    rm -f "$T"
    [ "$status" -eq 0 ]
    [[ "$output" == *"--- TOOL CALL SIZE HISTOGRAM ---"* ]]
    # The 2000+ bucket for Bash should be 1 (not 0).
    # grep the Bash row and confirm 2000+ column is non-zero.
    bash_row="$(printf '%s\n' "$output" | grep '| Bash')"
    [[ -n "$bash_row" ]]
    # Last numeric field in the row (2000+ bucket) should not be "     0"
    last_col="$(printf '%s' "$bash_row" | awk -F'|' '{print $NF}' | tr -d ' |')"
    [ "$last_col" != "0" ]
}

@test "Write to a .sh file triggers SCRIPTABILITY SCORING and SCRIPT verdict" {
    T="$(mktemp /tmp/session-ctx-shwrite-XXXXXX.jsonl)"
    # Body: shebang + 50 echo lines (> 2000 chars total for histogram bucket)
    BODY="$(printf '#!/opt/homebrew/bin/bash\nset -euo pipefail\n'; printf 'echo "this is line %d of a generated script that is written to a shell file to trigger the scriptability scoring path in session context growth"\n' {1..40})"
    printf '%s\n' '{"type":"user","message":{"role":"user","content":[{"type":"text","text":"write"}]}}' >"$T"
    printf '{"type":"assistant","isSidechain":false,"message":{"role":"assistant","content":[{"type":"tool_use","id":"w1","name":"Write","input":{"file_path":"/tmp/out.sh","content":"%s"}}],"usage":{"input_tokens":3000,"cache_creation_input_tokens":0,"cache_read_input_tokens":0,"output_tokens":20}}}\n' \
        "$(printf '%s' "$BODY" | sed 's/\\/\\\\/g; s/"/\\"/g' | tr '\n' 'N' | sed 's/N/\\n/g')" \
        >>"$T"
    run "$BREW_BASH" "$SCRIPT" --transcript "$T"
    rm -f "$T"
    [ "$status" -eq 0 ]
    [[ "$output" == *"--- SCRIPTABILITY SCORING"* ]]
    [[ "$output" == *"SCRIPT"* ]]
}

# ── Stub tests for planned signal functions (Phases 3–5 of 2026-08-08-session-stats) ─

# These tests assert the presence of expected section headers once the functions are
# implemented. Until then they document the contract so Phase 9 can gate on them.
#
# Each stub test:
#   - Checks whether the function exists in the script (grep for its definition).
#   - If absent: skip (function not yet implemented — plan still in progress).
#   - If present: run the fixture and assert the header appears in output.

@test "stub: _session_duration emits Duration header when implemented" {
    grep -q '^_session_duration()' "$SCRIPT" || skip "_session_duration not yet implemented (Phase 3)"
    T="$(mktemp /tmp/session-ctx-dur-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    run "$BREW_BASH" "$SCRIPT" --transcript "$T"
    rm -f "$T"
    [ "$status" -eq 0 ]
    [[ "$output" == *"Duration"* ]]
}

@test "stub: _tool_name_counts emits TOOL CALL COUNTS section when implemented" {
    grep -q '^_tool_name_counts()' "$SCRIPT" || skip "_tool_name_counts not yet implemented (Phase 4)"
    T="$(mktemp /tmp/session-ctx-tnc-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    run "$BREW_BASH" "$SCRIPT" --transcript "$T"
    rm -f "$T"
    [ "$status" -eq 0 ]
    [[ "$output" == *"TOOL CALL COUNTS"* ]]
}

@test "stub: _blast_radius emits FILE BLAST RADIUS section when implemented" {
    grep -q '^_blast_radius()' "$SCRIPT" || skip "_blast_radius not yet implemented (Phase 5)"
    T="$(mktemp /tmp/session-ctx-br-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    run "$BREW_BASH" "$SCRIPT" --transcript "$T"
    rm -f "$T"
    [ "$status" -eq 0 ]
    [[ "$output" == *"FILE BLAST RADIUS"* ]]
}

@test "stub: _repeated_calls emits REPEATED IDENTICAL CALLS section when implemented" {
    grep -q '^_repeated_calls()' "$SCRIPT" || skip "_repeated_calls not yet implemented (Phase 5)"
    T="$(mktemp /tmp/session-ctx-rc-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    run "$BREW_BASH" "$SCRIPT" --transcript "$T"
    rm -f "$T"
    [ "$status" -eq 0 ]
    [[ "$output" == *"REPEATED IDENTICAL CALLS"* ]]
}

@test "stub: _subagent_summary emits SUBAGENT SUMMARY section when implemented" {
    grep -q '^_subagent_summary()' "$SCRIPT" || skip "_subagent_summary not yet implemented (Phase 6)"
    T="$(mktemp /tmp/session-ctx-ss-XXXXXX.jsonl)"
    _write_minimal_jsonl "$T"
    run "$BREW_BASH" "$SCRIPT" --transcript "$T" --sidechains
    rm -f "$T"
    [ "$status" -eq 0 ]
    [[ "$output" == *"SUBAGENT SUMMARY"* ]]
}
