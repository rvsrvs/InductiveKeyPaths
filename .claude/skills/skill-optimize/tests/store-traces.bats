#!/usr/bin/env bats
# store-traces.bats — bats tests for scripts/store-traces.sh
#
# Tests:
#   - path construction: correct directory created for skill/round/item/kind
#   - subsequent write overwrites cleanly (no duplicate content)
#   - missing content file exits non-zero
#   - empty argument validation

REPO="$(git rev-parse --show-toplevel)"
STORE_SCRIPT="$REPO/.claude/skills/skill-optimize/scripts/store-traces.sh"

setup() {
  TEST_CORPUS="$(mktemp -d "${TMPDIR:-/tmp}/store-test-XXXXXX")"
  FAKE_REPO="$TEST_CORPUS/fake_repo"
  mkdir -p "$FAKE_REPO/.claude/skills/skill-optimize/corpus"
  # Create git wrapper that returns FAKE_REPO for git rev-parse --show-toplevel
  local git_wrapper="$TEST_CORPUS/git"
  printf '#!/opt/homebrew/bin/bash\nif [[ "$*" == "rev-parse --show-toplevel" ]]; then printf "%s" "%s"; else exec /usr/bin/git "$@"; fi\n' "$FAKE_REPO" > "$git_wrapper"
  chmod +x "$git_wrapper"
  # Prepend TEST_CORPUS to PATH so our git wrapper intercepts git calls
  export PATH="$TEST_CORPUS:$PATH"
}

teardown() {
  rm -rf "$TEST_CORPUS"
}

@test "path construction: creates correct directory for skill/round/item/kind" {
  local content_file="$TEST_CORPUS/content.txt"
  printf 'hello trace\n' > "$content_file"
  # Create the skill corpus directory in the fake repo
  mkdir -p "$FAKE_REPO/.claude/skills/skill-optimize/corpus/my-skill"
  /opt/homebrew/bin/bash "$STORE_SCRIPT" "my-skill" "1" "item-01" "build" "$content_file"
  local expected="$FAKE_REPO/.claude/skills/skill-optimize/corpus/my-skill/candidates/round-1/traces/item-01/build.txt"
  [ -f "$expected" ]
  run cat "$expected"
  [ "$output" = "hello trace" ]
}

@test "path construction: different artifact kinds go to separate files" {
  local build_file="$TEST_CORPUS/build.txt"
  local test_file="$TEST_CORPUS/test.txt"
  printf 'build output\n' > "$build_file"
  printf 'test output\n' > "$test_file"
  mkdir -p "$FAKE_REPO/.claude/skills/skill-optimize/corpus/my-skill"
  /opt/homebrew/bin/bash "$STORE_SCRIPT" "my-skill" "2" "item-02" "build" "$build_file"
  /opt/homebrew/bin/bash "$STORE_SCRIPT" "my-skill" "2" "item-02" "test" "$test_file"
  local base="$FAKE_REPO/.claude/skills/skill-optimize/corpus/my-skill/candidates/round-2/traces/item-02"
  [ -f "$base/build.txt" ]
  [ -f "$base/test.txt" ]
  run cat "$base/build.txt"
  [ "$output" = "build output" ]
  run cat "$base/test.txt"
  [ "$output" = "test output" ]
}

@test "subsequent write overwrites cleanly" {
  local content_file="$TEST_CORPUS/content.txt"
  printf 'first write\n' > "$content_file"
  mkdir -p "$FAKE_REPO/.claude/skills/skill-optimize/corpus/my-skill"
  /opt/homebrew/bin/bash "$STORE_SCRIPT" "my-skill" "3" "item-01" "oracle" "$content_file"
  local dest="$FAKE_REPO/.claude/skills/skill-optimize/corpus/my-skill/candidates/round-3/traces/item-01/oracle.txt"
  [ -f "$dest" ]
  run cat "$dest"
  [ "$output" = "first write" ]
  # Overwrite with new content
  printf 'second write\n' > "$content_file"
  /opt/homebrew/bin/bash "$STORE_SCRIPT" "my-skill" "3" "item-01" "oracle" "$content_file"
  run cat "$dest"
  [ "$output" = "second write" ]
}

@test "missing content file exits non-zero" {
  run /opt/homebrew/bin/bash "$STORE_SCRIPT" "my-skill" "1" "item-01" "build" "/nonexistent/path/content.txt"
  [ "$status" -ne 0 ]
}

@test "missing arguments exits non-zero" {
  run /opt/homebrew/bin/bash "$STORE_SCRIPT" "my-skill"
  [ "$status" -ne 0 ]
}

@test "all four artifact kinds stored for an item" {
  mkdir -p "$FAKE_REPO/.claude/skills/skill-optimize/corpus/multi-kind"
  local kinds=("build" "test" "law-verify" "oracle")
  local kind
  for kind in "${kinds[@]}"; do
    local f="$TEST_CORPUS/${kind}.txt"
    printf '%s trace content\n' "$kind" > "$f"
    /opt/homebrew/bin/bash "$STORE_SCRIPT" "multi-kind" "1" "item-01" "$kind" "$f"
  done
  local base="$FAKE_REPO/.claude/skills/skill-optimize/corpus/multi-kind/candidates/round-1/traces/item-01"
  for kind in "${kinds[@]}"; do
    [ -f "$base/${kind}.txt" ]
  done
}
