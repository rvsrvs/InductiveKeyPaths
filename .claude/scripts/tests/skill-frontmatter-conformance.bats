#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests that SKILL.md frontmatter files do not carry the `version:` and `date:`
# fields that are non-standard per the skill-creator spec (which only defines
# name, description, sources, and allowed-tools as valid frontmatter fields).
#
# Bug f86806a8: issue-fix/SKILL.md and issue-fix-sweep/SKILL.md (and four other
# skills: issue-create, issue-triage, obsidian-cli, obsidian-defuddle) each had
# `version:` and/or `date:` fields in their frontmatter. On the UNFIXED tree the
# grep commands in tests 1 and 2 would produce output; after commit 6d334110 they
# are silent (pass). Tests 3-6 demonstrate the fix on the specific affected files.

SKILLS_DIR="$(git rev-parse --show-toplevel)/.claude/skills"

# ---------------------------------------------------------------------------
# 1. No skill may declare a `version:` frontmatter field (global)
#    UNFIXED: six SKILL.md files each had a `version: x.y.z` line.
#    FIXED (commit 6d334110): those lines deleted from all files.
# ---------------------------------------------------------------------------
@test "no SKILL.md declares a non-standard version: field" {
    local found
    found="$(grep -rl '^version:' "${SKILLS_DIR}"/*/SKILL.md 2>/dev/null || true)"
    [[ -z "$found" ]]
}

# ---------------------------------------------------------------------------
# 2. No skill may declare a `date:` frontmatter field (global)
#    UNFIXED: the same six files each had a `date: YYYY-MM-DD` line.
#    FIXED (commit 6d334110): those lines deleted from all files.
# ---------------------------------------------------------------------------
@test "no SKILL.md declares a non-standard date: field" {
    local found
    found="$(grep -rl '^date:' "${SKILLS_DIR}"/*/SKILL.md 2>/dev/null || true)"
    [[ -z "$found" ]]
}

# ---------------------------------------------------------------------------
# 3-6. File-level regression: originally reported affected files must not
#      contain version: or date: after the fix.
# ---------------------------------------------------------------------------
@test "issue-fix/SKILL.md has no version: or date: frontmatter" {
    local f="${SKILLS_DIR}/issue-fix/SKILL.md"
    ! grep -qE '^(version|date):' "$f"
}

@test "issue-fix-sweep/SKILL.md has no version: or date: frontmatter" {
    local f="${SKILLS_DIR}/issue-fix-sweep/SKILL.md"
    ! grep -qE '^(version|date):' "$f"
}

@test "issue-create/SKILL.md has no version: or date: frontmatter" {
    local f="${SKILLS_DIR}/issue-create/SKILL.md"
    ! grep -qE '^(version|date):' "$f"
}

@test "issue-triage/SKILL.md has no version: or date: frontmatter" {
    local f="${SKILLS_DIR}/issue-triage/SKILL.md"
    ! grep -qE '^(version|date):' "$f"
}

@test "obsidian-cli/SKILL.md has no version: or date: frontmatter" {
    local f="${SKILLS_DIR}/obsidian-cli/SKILL.md"
    ! grep -qE '^(version|date):' "$f"
}

@test "obsidian-defuddle/SKILL.md has no version: or date: frontmatter" {
    local f="${SKILLS_DIR}/obsidian-defuddle/SKILL.md"
    ! grep -qE '^(version|date):' "$f"
}
