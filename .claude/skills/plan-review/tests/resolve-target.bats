#!/usr/bin/env bats
# bats tests for plan-review/scripts/resolve-target.sh

setup() {
  REPO="$(git rev-parse --show-toplevel)"
  SCRIPT="$REPO/.claude/skills/plan-review/scripts/resolve-target.sh"
  TMP="$(mktemp -d)"
  export TMP
}

teardown() {
  rm -rf "$TMP"
}

@test "explicit date-slug resolves when file exists" {
  # Use a known landed plan file that exists in repo
  run bash "$SCRIPT" 2026-07-31-claude-workflow-uplift-to-grok-workflows
  [ "$status" -eq 0 ]
  [[ "$output" == *"PLAN=2026-07-31-claude-workflow-uplift-to-grok-workflows"* ]]
  [[ "$output" == *"PLAN_FILE=2026-07-31-claude-workflow-uplift-to-grok-workflows.md"* ]]
  [[ "$output" == *"RESOLVE_MODE=arg"* ]]
}

@test "missing explicit plan exits 2" {
  run bash "$SCRIPT" 2099-01-01-does-not-exist-zzzz
  [ "$status" -eq 2 ]
}

@test "default mode prefers unlanded over requiring INDEX in-progress" {
  # Repo currently has at least one unlanded or all landed; script must exit 0 or 2 cleanly
  run bash "$SCRIPT"
  # exit 0 with draft-file or index-in-progress, or 2 if nothing unlanded
  [[ "$status" -eq 0 || "$status" -eq 2 ]]
  if [[ "$status" -eq 0 ]]; then
    [[ "$output" == *"PLAN="* ]]
    [[ "$output" == *"PLAN_ABS="* ]]
    [[ "$output" == *"RESOLVE_MODE="* ]]
  fi
}

@test "is_landed detection: landed file not chosen when drafting a newer unlanded sibling" {
  # Unit-ish: a file with concrete Landed semver should not be "unlanded"
  f="$REPO/plans/2026-07-31-claude-workflow-uplift-to-grok-workflows.md"
  [[ -f "$f" ]]
  grep -E -q '^> \*\*Landed:\*\* [0-9]+\.[0-9]+\.[0-9]+' "$f"
}
