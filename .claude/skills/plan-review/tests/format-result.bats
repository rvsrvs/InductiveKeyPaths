#!/usr/bin/env bats

setup() {
  REPO="$(git rev-parse --show-toplevel)"
  SCRIPT="$REPO/.claude/skills/plan-review/scripts/format-result.sh"
  WRITE="$REPO/.claude/skills/plan-review/scripts/write-result.sh"
  TMP="$(mktemp -d)"
}

teardown() {
  rm -rf "$TMP"
}

@test "format-result --json prints verdict and SUMMARY" {
  cat >"$TMP/r.json" <<'EOF'
{
  "status": "COMPLETE",
  "verdict": "Ready to implement",
  "findings": [],
  "designConcerns": [],
  "plan": "demo"
}
EOF
  run bash "$SCRIPT" --json "$TMP/r.json"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Ready to implement"* ]]
  [[ "$output" == *"No findings"* ]]
  [[ "$output" == *"SUMMARY"* ]]
  [[ "$output" == *"must=0"* ]]
}

@test "format-result groups Must fix rows" {
  cat >"$TMP/r.json" <<'EOF'
{
  "status": "COMPLETE",
  "verdict": "Needs fixes before implementation",
  "findings": [
    {"priority": "Must fix", "item": "Fix A", "location": "Phase 1"},
    {"priority": "Should fix", "item": "Fix B", "location": "Phase 2"}
  ],
  "designConcerns": [
    {"item": "Future X", "rationale": "Cannot fix in this plan"}
  ]
}
EOF
  run bash "$SCRIPT" --json "$TMP/r.json"
  [ "$status" -eq 0 ]
  [[ "$output" == *"### Must fix"* ]]
  [[ "$output" == *"### Should fix"* ]]
  [[ "$output" == *"Design concerns"* ]]
  [[ "$output" == *"must=1"* ]]
  [[ "$output" == *"should=1"* ]]
}

@test "write-result then format-result --json round-trip" {
  printf '%s' '{"verdict":"Needs revision","findings":[],"designConcerns":[]}' |
    bash "$WRITE" "$TMP/out.json"
  [ -f "$TMP/out.json" ]
  run bash "$SCRIPT" --json "$TMP/out.json"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Needs revision"* ]]
}

@test "format-result --journal uses last synth verdict" {
  cat >"$TMP/j.jsonl" <<'EOF'
{"seq":0,"result":{"output":{"findings":[]}}}
{"seq":1,"result":{"output":{"verdict":"Ready to implement","findings":[],"designConcerns":[]}}}
EOF
  run bash "$SCRIPT" --journal "$TMP/j.jsonl"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Ready to implement"* ]]
}
