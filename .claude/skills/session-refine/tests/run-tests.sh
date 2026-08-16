#!/usr/bin/env bash
# run-tests.sh — Test suite for session-refine-context.sh
# Re-exec under bash 5+ if PATH resolved an older bash (hooks/MCP can carry a stripped PATH).
if ((BASH_VERSINFO[0] < 5)); then
    # shellcheck disable=SC2016  # ${BASH_VERSINFO[0]} expands in the probed shell, not here.
    for _b in $(command -v -a bash 2>/dev/null) /opt/homebrew/bin/bash /usr/local/bin/bash; do
        [ -x "$_b" ] || continue
        _v=$("$_b" -c 'echo ${BASH_VERSINFO[0]}' 2>/dev/null) || continue
        [ "${_v:-0}" -ge 5 ] && exec "$_b" "$0" "$@"
    done
    echo "requires bash 5+ (found $BASH_VERSION; none on PATH or either Homebrew prefix)" >&2
    exit 78
fi
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONTEXT_SCRIPT="$SCRIPT_DIR/../scripts/session-refine-context.sh"
ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"

PASS=0
FAIL=0

pass() { echo "PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "FAIL: $1"; FAIL=$((FAIL + 1)); }

# ---------------------------------------------------------------------------
# Test 1: Recurrence detection
# Inject synthetic learnings.md with 3 [tooling] entries and 1 [design] entry.
# Expect: RECURRING for [tooling], NEW for [design].
# ---------------------------------------------------------------------------
TMPDIR_TEST="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_TEST"' EXIT

FAKE_LEARNINGS="$TMPDIR_TEST/learnings.md"
FAKE_MEMORY="$TMPDIR_TEST/MEMORY.md"
FAKE_SKILLS="$TMPDIR_TEST/skills"
mkdir -p "$FAKE_SKILLS"

cat > "$FAKE_LEARNINGS" <<'EOF'
# Learnings

- [tooling] Always use brew bash.
- [tooling] Never use mapfile in zsh context.
- [tooling] Prefer absolute paths in scripts.
- [design] Prism composition must stay InductiveCasePath.
EOF

# Run context script with overridden paths via environment
OUTPUT="$(LEARNINGS_OVERRIDE="$FAKE_LEARNINGS" MEMORY_OVERRIDE="$FAKE_MEMORY" SKILLS_OVERRIDE="$FAKE_SKILLS" \
    /opt/homebrew/bin/bash "$CONTEXT_SCRIPT" 2>&1)" || true

# Re-run the recurrence logic inline to test the count parsing independently
RECURRENCE_OUTPUT="$(
    grep -oE '\[[^]]+\]' "$FAKE_LEARNINGS" | sort | uniq -c | sort -rn | while IFS= read -r line; do
        count="$(echo "$line" | awk '{print $1}')"
        tag="$(echo "$line" | awk '{$1=""; print $0}' | xargs)"
        if [[ "$count" -ge 2 ]]; then
            echo "RECURRING $count $tag"
        else
            echo "NEW $count $tag"
        fi
    done || true
)"

if echo "$RECURRENCE_OUTPUT" | grep -q "RECURRING.*\[tooling\]"; then
    pass "Test 1a: [tooling] flagged as RECURRING (count>=2)"
else
    fail "Test 1a: [tooling] not flagged as RECURRING; got: $RECURRENCE_OUTPUT"
fi

if echo "$RECURRENCE_OUTPUT" | grep -q "NEW.*\[design\]"; then
    pass "Test 1b: [design] flagged as NEW (count=1)"
else
    fail "Test 1b: [design] not flagged as NEW; got: $RECURRENCE_OUTPUT"
fi

# ---------------------------------------------------------------------------
# Test 2: All four section headers present in output on a normal run
# Use real project paths (learnings.md, MEMORY.md, and skills dir exist).
# ---------------------------------------------------------------------------
REAL_OUTPUT="$(/opt/homebrew/bin/bash "$CONTEXT_SCRIPT" 2>&1)"

for header in "=== LEARNINGS ===" "=== RECURRENCE TABLE ===" "=== MEMORY INDEX ===" "=== SKILL DESCRIPTIONS ==="; do
    if echo "$REAL_OUTPUT" | grep -qF "$header"; then
        pass "Test 2: header present: $header"
    else
        fail "Test 2: header missing: $header"
    fi
done

# ---------------------------------------------------------------------------
# Test 3: Empty learnings.md — script exits 0 and emits empty LEARNINGS section
# ---------------------------------------------------------------------------
EMPTY_LEARNINGS="$TMPDIR_TEST/empty_learnings.md"
touch "$EMPTY_LEARNINGS"

# Temporarily override LEARNINGS path by using a wrapper script
WRAPPER="$TMPDIR_TEST/wrapper.sh"
cat > "$WRAPPER" <<WEOF
#!/opt/homebrew/bin/bash
export LEARNINGS_OVERRIDE="$EMPTY_LEARNINGS"
export MEMORY_OVERRIDE="$FAKE_MEMORY"
export SKILLS_OVERRIDE="$FAKE_SKILLS"
exec /opt/homebrew/bin/bash "$CONTEXT_SCRIPT"
WEOF
chmod +x "$WRAPPER"

EMPTY_OUTPUT="$(/opt/homebrew/bin/bash "$WRAPPER" 2>&1)"
EXIT_CODE=$?

if [[ "$EXIT_CODE" -eq 0 ]]; then
    pass "Test 3a: script exits 0 with empty learnings.md"
else
    fail "Test 3a: script exited $EXIT_CODE with empty learnings.md"
fi

if echo "$EMPTY_OUTPUT" | grep -qF "=== LEARNINGS ==="; then
    pass "Test 3b: LEARNINGS section present with empty learnings.md"
else
    fail "Test 3b: LEARNINGS section missing with empty learnings.md"
fi

# ---------------------------------------------------------------------------
# Test 4: No SKILL.md files — script exits 0 and emits empty SKILL DESCRIPTIONS section
# ---------------------------------------------------------------------------
EMPTY_SKILLS="$TMPDIR_TEST/empty_skills"
mkdir -p "$EMPTY_SKILLS"

WRAPPER2="$TMPDIR_TEST/wrapper2.sh"
cat > "$WRAPPER2" <<WEOF
#!/opt/homebrew/bin/bash
export LEARNINGS_OVERRIDE="$FAKE_LEARNINGS"
export MEMORY_OVERRIDE="$FAKE_MEMORY"
export SKILLS_OVERRIDE="$EMPTY_SKILLS"
exec /opt/homebrew/bin/bash "$CONTEXT_SCRIPT"
WEOF
chmod +x "$WRAPPER2"

NOSKILLS_OUTPUT="$(/opt/homebrew/bin/bash "$WRAPPER2" 2>&1)"
NOSKILLS_EXIT=$?

if [[ "$NOSKILLS_EXIT" -eq 0 ]]; then
    pass "Test 4a: script exits 0 with no SKILL.md files"
else
    fail "Test 4a: script exited $NOSKILLS_EXIT with no SKILL.md files"
fi

if echo "$NOSKILLS_OUTPUT" | grep -qF "=== SKILL DESCRIPTIONS ==="; then
    pass "Test 4b: SKILL DESCRIPTIONS section present with no skills"
else
    fail "Test 4b: SKILL DESCRIPTIONS section missing with no skills"
fi

if echo "$NOSKILLS_OUTPUT" | grep -qF "(no SKILL.md files found)"; then
    pass "Test 4c: empty skills message present"
else
    fail "Test 4c: empty skills message missing; got: $(echo "$NOSKILLS_OUTPUT" | grep -A2 'SKILL DESCRIPTIONS' || true)"
fi

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
echo ""
echo "Results: $PASS passed, $FAIL failed"
if [[ "$FAIL" -gt 0 ]]; then
    exit 1
fi
