#!/usr/bin/env bats

setup() {
  REPO="$(git rev-parse --show-toplevel)"
  SCRIPT="$REPO/.claude/skills/log-bug/scripts/file-bug.sh"
}

@test "file-bug usage without args exits 1" {
  run bash "$SCRIPT"
  [ "$status" -eq 1 ]
  [[ "$output" == *"Usage"* ]]
}

@test "file-bug usage without labels exits 1" {
  run bash "$SCRIPT" -t "t" -m "m"
  [ "$status" -eq 1 ]
}

# Live git-bug create is integration-level and mutates the store; smoke the help path only
# in unit bats. Import/create paths are covered by plan-import.bats and manual plan-review.
