#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# prune-traces.bats — bats tests for scripts/prune-traces.sh
#
# Tests:
#   - K=2 prunes rounds 1..N-2, preserves last 2
#   - K=5 with only 3 rounds prunes nothing
#   - boundary: last round traces are always preserved
#   - non-empty guard: empty round_dir string does not cause rm -rf /
#   - retain.cfg absent: defaults to K=5

REAL_REPO="$(git rev-parse --show-toplevel)"
REAL_PRUNE_SCRIPT="$REAL_REPO/.claude/skills/skill-optimize/scripts/prune-traces.sh"

# Helper: create a synthetic corpus tree under FIXTURE_ROOT for testing.
# setup_corpus <skill> <rounds> [K]
setup_corpus() {
  local skill="$1"
  local rounds="$2"
  local corpus="$FIXTURE_ROOT/.claude/skills/skill-optimize/corpus/$skill"
  mkdir -p "$corpus/candidates"
  # Create retain.cfg if K provided as third argument
  if [[ $# -ge 3 ]]; then
    printf 'K=%s\n' "$3" >"$corpus/retain.cfg"
  fi
  # Create N round directories, each with traces/ and score.json
  local i
  for ((i = 1; i <= rounds; i++)); do
    mkdir -p "$corpus/candidates/round-$i/traces/item-01"
    printf 'trace content round %s\n' "$i" >"$corpus/candidates/round-$i/traces/item-01/build.txt"
    printf '{"round":%s}\n' "$i" >"$corpus/candidates/round-$i/score.json"
    printf 'candidate round %s\n' "$i" >"$corpus/candidates/round-$i/candidate.md"
  done
}

setup() {
  FIXTURE_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/prune-test-XXXXXX")"
  # Copy the script into the fixture so BASH_SOURCE self-location resolves
  # to the fixture's scripts/ dir and corpus paths navigate into the fixture.
  mkdir -p "$FIXTURE_ROOT/.claude/skills/skill-optimize/scripts"
  cp "$REAL_PRUNE_SCRIPT" "$FIXTURE_ROOT/.claude/skills/skill-optimize/scripts/prune-traces.sh"
  PRUNE_SCRIPT="$FIXTURE_ROOT/.claude/skills/skill-optimize/scripts/prune-traces.sh"
}

teardown() {
  rm -rf "$FIXTURE_ROOT"
}

@test "K=2: prunes rounds 1 and 2, preserves last 2 of 4" {
  setup_corpus "test-skill" 4 2
  local corpus="$FIXTURE_ROOT/.claude/skills/skill-optimize/corpus/test-skill"
  /opt/homebrew/bin/bash "$PRUNE_SCRIPT" "test-skill"
  # rounds 1 and 2 should have traces/ removed
  [ ! -d "$corpus/candidates/round-1/traces" ]
  [ ! -d "$corpus/candidates/round-2/traces" ]
  # rounds 3 and 4 should have traces/ preserved
  [ -d "$corpus/candidates/round-3/traces" ]
  [ -d "$corpus/candidates/round-4/traces" ]
  # score.json and candidate.md preserved for ALL rounds
  [ -f "$corpus/candidates/round-1/score.json" ]
  [ -f "$corpus/candidates/round-2/score.json" ]
  [ -f "$corpus/candidates/round-1/candidate.md" ]
  [ -f "$corpus/candidates/round-2/candidate.md" ]
}

@test "K=5 with 3 rounds: prunes nothing" {
  setup_corpus "test-skill-k5" 3 5
  local corpus="$FIXTURE_ROOT/.claude/skills/skill-optimize/corpus/test-skill-k5"
  /opt/homebrew/bin/bash "$PRUNE_SCRIPT" "test-skill-k5"
  # All 3 round traces should be preserved
  [ -d "$corpus/candidates/round-1/traces" ]
  [ -d "$corpus/candidates/round-2/traces" ]
  [ -d "$corpus/candidates/round-3/traces" ]
}

@test "boundary: last round traces always preserved with K=1" {
  setup_corpus "test-skill-k1" 3 1
  local corpus="$FIXTURE_ROOT/.claude/skills/skill-optimize/corpus/test-skill-k1"
  /opt/homebrew/bin/bash "$PRUNE_SCRIPT" "test-skill-k1"
  # rounds 1 and 2 pruned; round 3 (last) preserved
  [ ! -d "$corpus/candidates/round-1/traces" ]
  [ ! -d "$corpus/candidates/round-2/traces" ]
  [ -d "$corpus/candidates/round-3/traces" ]
}

@test "no retain.cfg: defaults to K=5, prunes nothing with 3 rounds" {
  # No third arg = no retain.cfg written
  setup_corpus "test-skill-default" 3
  local corpus="$FIXTURE_ROOT/.claude/skills/skill-optimize/corpus/test-skill-default"
  /opt/homebrew/bin/bash "$PRUNE_SCRIPT" "test-skill-default"
  # All traces preserved (3 < 5)
  [ -d "$corpus/candidates/round-1/traces" ]
  [ -d "$corpus/candidates/round-2/traces" ]
  [ -d "$corpus/candidates/round-3/traces" ]
}

@test "non-empty guard: script exits without error when no rounds exist" {
  setup_corpus "test-skill-empty" 0
  /opt/homebrew/bin/bash "$PRUNE_SCRIPT" "test-skill-empty"
  # Should exit 0 cleanly with nothing to prune
}
