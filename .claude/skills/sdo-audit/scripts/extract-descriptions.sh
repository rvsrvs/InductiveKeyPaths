#!/opt/homebrew/bin/bash
# when: auditing a set of skill descriptions for SDO (WHEN-only) compliance
# usage: extract-descriptions.sh [--dir SKILLS_DIR]
# approved: no
set -euo pipefail
# Top-level: emit FILE, CHARS, DESCRIPTION records for each SKILL.md under a skills dir.

usage() {
    cat <<'EOF'
Usage: extract-descriptions.sh [--dir SKILLS_DIR]

Print one tab-separated record per SKILL.md:
  FILE<TAB>CHARS<TAB>DESCRIPTION

Default SKILLS_DIR is $PWD/.claude/skills.
EOF
}

SKILLS_DIR=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --help | -h)
            usage
            exit 0
            ;;
        --dir)
            SKILLS_DIR="${2:?ERROR: --dir requires a path}"
            shift 2
            ;;
        *)
            echo "ERROR: unknown argument $1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

if [[ -z "$SKILLS_DIR" ]]; then
    SKILLS_DIR="${PWD}/.claude/skills"
fi

if [[ ! -d "$SKILLS_DIR" ]]; then
    echo "ERROR: skills directory not found: $SKILLS_DIR" >&2
    exit 1
fi

if ! command -v yq >/dev/null 2>&1; then
    echo "ERROR: yq not found. Install with: brew install yq" >&2
    exit 1
fi

shopt -s nullglob
found=0
for skill_md in "$SKILLS_DIR"/*/SKILL.md; do
    found=1
    desc="$(yq --front-matter=extract '.description // ""' "$skill_md")"
    # Collapse YAML folded newlines so each record is one line.
    desc="${desc//$'\n'/ }"
    desc="${desc//$'\t'/ }"
    chars="${#desc}"
    printf '%s\t%s\t%s\n' "$skill_md" "$chars" "$desc"
done

if [[ "$found" -eq 0 ]]; then
    echo "ERROR: no SKILL.md files under $SKILLS_DIR" >&2
    exit 1
fi
