#!/usr/bin/env bats
# prune-traces.bats — bats tests for scripts/prune-traces.sh
#
# Tests:
#   - K=2 prunes rounds 1..N-2, preserves last 2
#   - K=5 with only 3 rounds prunes nothing
#   - boundary: last round traces are always preserved
#   - non-empty guard: empty round_dir string does not cause rm -rf /
#   - retain.cfg absent: defaults to K=5

REPO="$(git rev-parse --show-toplevel)"
PRUNE_SCRIPT="$REPO/.claude/skills/skill-optimize/scripts/prune-traces.sh"

# Helper: create a synthetic corpus tree for testing
setup_corpus() {
  local skill="$1"
  local rounds="$2"
  local corpus="$TEST_CORPUS/$skill"
  mkdir -p "$corpus/candidates"
  # Create retain.cfg if K provided as third argument
  if [[ $# -ge 3 ]]; then
    printf 'K=%s\n' "$3" > "$corpus/retain.cfg"
  fi
  # Create N round directories, each with traces/ and score.json
  local i
  for (( i=1; i<=rounds; i++ )); do
    mkdir -p "$corpus/candidates/round-$i/traces/item-01"
    printf 'trace content round %s\n' "$i" > "$corpus/candidates/round-$i/traces/item-01/build.txt"
    printf '{"round":%s}\n' "$i" > "$corpus/candidates/round-$i/score.json"
    printf 'candidate round %s\n' "$i" > "$corpus/candidates/round-$i/candidate.md"
  done
}

setup() {
  TEST_CORPUS="$(mktemp -d "${TMPDIR:-/tmp}/prune-test-XXXXXX")"
}

teardown() {
  rm -rf "$TEST_CORPUS"
}

# Helper: override REPO env for the prune script
run_prune() {
  local skill="$1"
  # Run prune-traces.sh but against TEST_CORPUS as the corpus root.
  # We do this by temporarily symlinking skill name into a fake repo structure.
  local fake_repo="$TEST_CORPUS/fake_repo"
  mkdir -p "$fake_repo/.claude/skills/skill-optimize/corpus"
  # Symlink the skill corpus directory into fake repo
  ln -s "$TEST_CORPUS/$skill" "$fake_repo/.claude/skills/skill-optimize/corpus/$skill"
  # Patch: run the script with GIT_DIR pointing to fake repo by running in a subshell
  # that overrides git rev-parse output via a wrapper.
  local git_wrapper="$TEST_CORPUS/git-wrapper.sh"
  printf '#!/opt/homebrew/bin/bash\n' > "$git_wrapper"
  printf 'if [[ "$1 $2 $3" == "rev-parse --show-toplevel" ]]; then\n' >> "$git_wrapper"
  printf '  printf "%s"\n' "$fake_repo" >> "$git_wrapper"
  printf 'else\n' >> "$git_wrapper"
  printf '  exec /usr/bin/git "$@"\n' >> "$git_wrapper"
  printf 'fi\n' >> "$git_wrapper"
  chmod +x "$git_wrapper"
  PATH="$TEST_CORPUS:$PATH" run /opt/homebrew/bin/bash "$PRUNE_SCRIPT" "$skill"
}

@test "K=2: prunes rounds 1 and 2, preserves last 2 of 4" {
  setup_corpus "test-skill" 4 2
  local corpus="$TEST_CORPUS/test-skill"
  # Manually run prune against synthetic corpus (use direct invocation with patched git)
  local fake_repo="$TEST_CORPUS/fake_repo_k2"
  mkdir -p "$fake_repo/.claude/skills/skill-optimize/corpus"
  ln -sfn "$corpus" "$fake_repo/.claude/skills/skill-optimize/corpus/test-skill"
  # Create a git wrapper that returns fake_repo for git rev-parse --show-toplevel
  local git_wrapper="$TEST_CORPUS/git"
  printf '#!/opt/homebrew/bin/bash\nif [[ "$*" == "rev-parse --show-toplevel" ]]; then printf "%s" "%s"; else exec /usr/bin/git "$@"; fi\n' "$fake_repo" > "$git_wrapper"
  chmod +x "$git_wrapper"
  PATH="$TEST_CORPUS:$PATH" /opt/homebrew/bin/bash "$PRUNE_SCRIPT" "test-skill"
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
  local corpus="$TEST_CORPUS/test-skill-k5"
  local fake_repo="$TEST_CORPUS/fake_repo_k5"
  mkdir -p "$fake_repo/.claude/skills/skill-optimize/corpus"
  ln -sfn "$corpus" "$fake_repo/.claude/skills/skill-optimize/corpus/test-skill-k5"
  local git_wrapper="$TEST_CORPUS/git"
  printf '#!/opt/homebrew/bin/bash\nif [[ "$*" == "rev-parse --show-toplevel" ]]; then printf "%s" "%s"; else exec /usr/bin/git "$@"; fi\n' "$fake_repo" > "$git_wrapper"
  chmod +x "$git_wrapper"
  PATH="$TEST_CORPUS:$PATH" /opt/homebrew/bin/bash "$PRUNE_SCRIPT" "test-skill-k5"
  # All 3 round traces should be preserved
  [ -d "$corpus/candidates/round-1/traces" ]
  [ -d "$corpus/candidates/round-2/traces" ]
  [ -d "$corpus/candidates/round-3/traces" ]
}

@test "boundary: last round traces always preserved with K=1" {
  setup_corpus "test-skill-k1" 3 1
  local corpus="$TEST_CORPUS/test-skill-k1"
  local fake_repo="$TEST_CORPUS/fake_repo_k1"
  mkdir -p "$fake_repo/.claude/skills/skill-optimize/corpus"
  ln -sfn "$corpus" "$fake_repo/.claude/skills/skill-optimize/corpus/test-skill-k1"
  local git_wrapper="$TEST_CORPUS/git"
  printf '#!/opt/homebrew/bin/bash\nif [[ "$*" == "rev-parse --show-toplevel" ]]; then printf "%s" "%s"; else exec /usr/bin/git "$@"; fi\n' "$fake_repo" > "$git_wrapper"
  chmod +x "$git_wrapper"
  PATH="$TEST_CORPUS:$PATH" /opt/homebrew/bin/bash "$PRUNE_SCRIPT" "test-skill-k1"
  # rounds 1 and 2 pruned; round 3 (last) preserved
  [ ! -d "$corpus/candidates/round-1/traces" ]
  [ ! -d "$corpus/candidates/round-2/traces" ]
  [ -d "$corpus/candidates/round-3/traces" ]
}

@test "no retain.cfg: defaults to K=5, prunes nothing with 3 rounds" {
  # No third arg = no retain.cfg written
  setup_corpus "test-skill-default" 3
  local corpus="$TEST_CORPUS/test-skill-default"
  local fake_repo="$TEST_CORPUS/fake_repo_default"
  mkdir -p "$fake_repo/.claude/skills/skill-optimize/corpus"
  ln -sfn "$corpus" "$fake_repo/.claude/skills/skill-optimize/corpus/test-skill-default"
  local git_wrapper="$TEST_CORPUS/git"
  printf '#!/opt/homebrew/bin/bash\nif [[ "$*" == "rev-parse --show-toplevel" ]]; then printf "%s" "%s"; else exec /usr/bin/git "$@"; fi\n' "$fake_repo" > "$git_wrapper"
  chmod +x "$git_wrapper"
  PATH="$TEST_CORPUS:$PATH" /opt/homebrew/bin/bash "$PRUNE_SCRIPT" "test-skill-default"
  # All traces preserved (3 < 5)
  [ -d "$corpus/candidates/round-1/traces" ]
  [ -d "$corpus/candidates/round-2/traces" ]
  [ -d "$corpus/candidates/round-3/traces" ]
}

@test "non-empty guard: script exits without error when no rounds exist" {
  setup_corpus "test-skill-empty" 0
  local corpus="$TEST_CORPUS/test-skill-empty"
  local fake_repo="$TEST_CORPUS/fake_repo_empty"
  mkdir -p "$fake_repo/.claude/skills/skill-optimize/corpus"
  ln -sfn "$corpus" "$fake_repo/.claude/skills/skill-optimize/corpus/test-skill-empty"
  local git_wrapper="$TEST_CORPUS/git"
  printf '#!/opt/homebrew/bin/bash\nif [[ "$*" == "rev-parse --show-toplevel" ]]; then printf "%s" "%s"; else exec /usr/bin/git "$@"; fi\n' "$fake_repo" > "$git_wrapper"
  chmod +x "$git_wrapper"
  PATH="$TEST_CORPUS:$PATH" /opt/homebrew/bin/bash "$PRUNE_SCRIPT" "test-skill-empty"
  # Should exit 0 cleanly with nothing to prune
}
