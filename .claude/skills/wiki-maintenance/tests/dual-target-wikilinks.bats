#!/usr/bin/env bats
# Isolation: child scripts inherit BATS_TEST_FILENAME; require a fixture root.
export PROJECT_ROOT="${PROJECT_ROOT:-${BATS_TEST_TMPDIR:-${BATS_FILE_TMPDIR:-/tmp/ikp-bats-isolation}}}"
# Tests for dual-target-wikilinks.sh

SCRIPT="${BATS_TEST_DIRNAME}/../scripts/dual-target-wikilinks.sh"
BREW_BASH="/opt/homebrew/bin/bash"

setup() {
    VAULT="$(mktemp -d)"
}

teardown() {
    rm -rf "$VAULT"
}

# ── Helpers ───────────────────────────────────────────────────────────────────

# Write a file with content that may contain literal newlines.
# Usage: write_file <path> <<'EOF' ... EOF
write_file() {
    cat > "$1"
}

# ── to-github: non-table lines ────────────────────────────────────────────────

@test "to-github: [[NS/Page]] → [[NS-Page]] on non-table line" {
    write_file "$VAULT/Home.md" <<'EOF'
See [[Optics/Lens]] for more.
EOF
    run "$BREW_BASH" "$SCRIPT" to-github "$VAULT"
    [ "$status" -eq 0 ]
    grep -q '\[\[Optics-Lens\]\]' "$VAULT/Home.md"
    ! grep -q 'Optics/Lens' "$VAULT/Home.md"
}

@test "to-github: [[NS/Page|Label]] → [[NS-Page|Label]] on non-table line" {
    write_file "$VAULT/Home.md" <<'EOF'
Read [[Optics/Prism|the prism page]].
EOF
    run "$BREW_BASH" "$SCRIPT" to-github "$VAULT"
    [ "$status" -eq 0 ]
    grep -q '\[\[Optics-Prism|the prism page\]\]' "$VAULT/Home.md"
}

@test "to-github: already github-form line unchanged" {
    write_file "$VAULT/Home.md" <<'EOF'
Read [[Optics-Lens]].
EOF
    run "$BREW_BASH" "$SCRIPT" to-github "$VAULT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"already github"* ]]
    grep -q '\[\[Optics-Lens\]\]' "$VAULT/Home.md"
}

# ── to-github: table lines ────────────────────────────────────────────────────

@test "to-github: [[NS/Page|Label]] in table → [Label](NS-Page)" {
    write_file "$VAULT/Home.md" <<'EOF'
| [[Optics/Lens|Lens]] | desc |
EOF
    run "$BREW_BASH" "$SCRIPT" to-github "$VAULT"
    [ "$status" -eq 0 ]
    grep -q '\[Lens\](Optics-Lens)' "$VAULT/Home.md"
    ! grep -q '[[' "$VAULT/Home.md"
}

@test "to-github: [[NS/Page]] in table → [NS-Page](NS-Page)" {
    write_file "$VAULT/Home.md" <<'EOF'
| [[TypeTheory/Yoneda]] | embedding |
EOF
    run "$BREW_BASH" "$SCRIPT" to-github "$VAULT"
    [ "$status" -eq 0 ]
    grep -q '\[TypeTheory-Yoneda\](TypeTheory-Yoneda)' "$VAULT/Home.md"
}

# ── to-obsidian: non-table lines ──────────────────────────────────────────────

@test "to-obsidian: [[NS-Page]] → [[NS/Page]] on non-table line" {
    write_file "$VAULT/Home.md" <<'EOF'
See [[Optics-Lens]] for more.
EOF
    run "$BREW_BASH" "$SCRIPT" to-obsidian "$VAULT"
    [ "$status" -eq 0 ]
    grep -q '\[\[Optics/Lens\]\]' "$VAULT/Home.md"
    ! grep -q 'Optics-Lens' "$VAULT/Home.md"
}

@test "to-obsidian: [[NS-Page|Label]] → [[NS/Page|Label]] on non-table line" {
    write_file "$VAULT/Home.md" <<'EOF'
Read [[Optics-Prism|the prism page]].
EOF
    run "$BREW_BASH" "$SCRIPT" to-obsidian "$VAULT"
    [ "$status" -eq 0 ]
    grep -q '\[\[Optics/Prism|the prism page\]\]' "$VAULT/Home.md"
}

@test "to-obsidian: already obsidian-form line unchanged" {
    write_file "$VAULT/Home.md" <<'EOF'
See [[Optics/Lens]].
EOF
    run "$BREW_BASH" "$SCRIPT" to-obsidian "$VAULT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"already obsidian"* ]]
    grep -q '\[\[Optics/Lens\]\]' "$VAULT/Home.md"
}

# ── to-obsidian: table lines ──────────────────────────────────────────────────

@test "to-obsidian: [[NS-Page|Label]] in table → [Label](NS/Page)" {
    write_file "$VAULT/Home.md" <<'EOF'
| [[Optics-Lens|Lens]] | desc |
EOF
    run "$BREW_BASH" "$SCRIPT" to-obsidian "$VAULT"
    [ "$status" -eq 0 ]
    grep -q '\[Lens\](Optics/Lens)' "$VAULT/Home.md"
}

@test "to-obsidian: [[NS-Page]] in table → [NS-Page](NS/Page)" {
    write_file "$VAULT/Home.md" <<'EOF'
| [[TypeTheory-Yoneda]] | embedding |
EOF
    run "$BREW_BASH" "$SCRIPT" to-obsidian "$VAULT"
    [ "$status" -eq 0 ]
    grep -q '\[TypeTheory-Yoneda\](TypeTheory/Yoneda)' "$VAULT/Home.md"
}

# ── to-github also rewrites log.md ────────────────────────────────────────────

@test "to-github: rewrites log.md when present" {
    write_file "$VAULT/log.md" <<'EOF'
Entry: [[Development/Plan1]] progress.
EOF
    run "$BREW_BASH" "$SCRIPT" to-github "$VAULT"
    [ "$status" -eq 0 ]
    grep -q '\[\[Development-Plan1\]\]' "$VAULT/log.md"
}

@test "to-github: absent log.md is silently skipped" {
    write_file "$VAULT/Home.md" <<'EOF'
See [[Optics/Lens]].
EOF
    # log.md intentionally not created
    run "$BREW_BASH" "$SCRIPT" to-github "$VAULT"
    [ "$status" -eq 0 ]
}

# ── label-home: same as to-obsidian ──────────────────────────────────────────

@test "label-home: behaves the same as to-obsidian" {
    write_file "$VAULT/Home.md" <<'EOF'
See [[Optics-Lens]].
EOF
    run "$BREW_BASH" "$SCRIPT" label-home "$VAULT"
    [ "$status" -eq 0 ]
    grep -q '\[\[Optics/Lens\]\]' "$VAULT/Home.md"
}

# ── ensure-aliases ────────────────────────────────────────────────────────────

@test "ensure-aliases: adds aliases to nested file with frontmatter" {
    mkdir -p "$VAULT/Optics"
    write_file "$VAULT/Optics/Lens.md" <<'EOF'
---
title: Lens
---

# Lens
EOF
    run "$BREW_BASH" "$SCRIPT" ensure-aliases "$VAULT"
    [ "$status" -eq 0 ]
    grep -q 'aliases:.*Optics-Lens' "$VAULT/Optics/Lens.md"
    [[ "$output" == *"aliases: updated Optics/Lens.md"* ]]
}

@test "ensure-aliases: skips if alias already present" {
    mkdir -p "$VAULT/Optics"
    write_file "$VAULT/Optics/Lens.md" <<'EOF'
---
title: Lens
aliases: [Optics-Lens]
---

# Lens
EOF
    run "$BREW_BASH" "$SCRIPT" ensure-aliases "$VAULT"
    [ "$status" -eq 0 ]
    [[ "$output" == *"aliases updated on 0 nested pages"* ]]
}

@test "ensure-aliases: skips root-level files (no slash in path)" {
    write_file "$VAULT/Home.md" <<'EOF'
---
title: Home
---

# Home
EOF
    run "$BREW_BASH" "$SCRIPT" ensure-aliases "$VAULT"
    [ "$status" -eq 0 ]
    ! grep -q 'aliases:' "$VAULT/Home.md"
    [[ "$output" == *"aliases updated on 0 nested pages"* ]]
}

@test "ensure-aliases: skips files with no frontmatter" {
    mkdir -p "$VAULT/Optics"
    write_file "$VAULT/Optics/Bare.md" <<'EOF'
# No frontmatter here

Just prose.
EOF
    run "$BREW_BASH" "$SCRIPT" ensure-aliases "$VAULT"
    [ "$status" -eq 0 ]
    ! grep -q 'aliases:' "$VAULT/Optics/Bare.md"
}

@test "ensure-aliases: appends to existing empty aliases list" {
    mkdir -p "$VAULT/Optics"
    write_file "$VAULT/Optics/Lens.md" <<'EOF'
---
title: Lens
aliases: []
---

# Lens
EOF
    run "$BREW_BASH" "$SCRIPT" ensure-aliases "$VAULT"
    [ "$status" -eq 0 ]
    grep -q 'aliases:.*Optics-Lens' "$VAULT/Optics/Lens.md"
}

@test "ensure-aliases: appends to existing non-empty aliases list" {
    mkdir -p "$VAULT/Optics"
    write_file "$VAULT/Optics/Lens.md" <<'EOF'
---
title: Lens
aliases: [van Laarhoven]
---

# Lens
EOF
    run "$BREW_BASH" "$SCRIPT" ensure-aliases "$VAULT"
    [ "$status" -eq 0 ]
    grep -q 'van Laarhoven' "$VAULT/Optics/Lens.md"
    grep -q 'Optics-Lens' "$VAULT/Optics/Lens.md"
}

@test "ensure-aliases: skips .git/ subdirectory" {
    mkdir -p "$VAULT/.git/info"
    write_file "$VAULT/.git/info/note.md" <<'EOF'
---
title: Note
---
EOF
    run "$BREW_BASH" "$SCRIPT" ensure-aliases "$VAULT"
    [ "$status" -eq 0 ]
    ! grep -q 'aliases:' "$VAULT/.git/info/note.md"
}

@test "ensure-aliases: skips .claude/ subdirectory" {
    mkdir -p "$VAULT/.claude/skills/wiki"
    write_file "$VAULT/.claude/skills/wiki/SKILL.md" <<'EOF'
---
title: Skill
---
EOF
    run "$BREW_BASH" "$SCRIPT" ensure-aliases "$VAULT"
    [ "$status" -eq 0 ]
    ! grep -q 'aliases:' "$VAULT/.claude/skills/wiki/SKILL.md"
}

# ── Unknown mode ──────────────────────────────────────────────────────────────

@test "unknown mode exits 2" {
    run "$BREW_BASH" "$SCRIPT" bad-mode "$VAULT"
    [ "$status" -eq 2 ]
    [[ "$output" == *"unknown mode"* ]]
}

@test "no arguments exits with usage error" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -ne 0 ]
}
