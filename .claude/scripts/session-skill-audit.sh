#!/usr/bin/env bash
# when: at the end of a session (or on demand) to audit which skills were available
#   vs. which were actually invoked — surfaces missed skills and raw git/bash patterns
#   that should have been routed through an existing script.
# usage: session-skill-audit.sh [--since <tag-or-sha>]
#   --since <ref>  show git log since this ref (default: last merge commit on master)
#   Prints four sections: AVAILABLE SKILLS, SCRIPTS IN INDEX, RECENT COMMITS, SKILL INVOCATIONS.
#   The judgment synthesis (were the right skills used?) is an agent task that reads
#   this output — this script only provides the deterministic inventory.
# approved: yes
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

REPO="$(git rev-parse --show-toplevel)"
SINCE=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --since)
            SINCE="${2:?--since requires a value}"
            shift 2
            ;;
        -h | --help)
            sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *)
            echo "Error: unknown argument '$1'" >&2
            exit 1
            ;;
    esac
done

# Default --since: the commit where the current branch diverged from origin/master
if [[ -z "$SINCE" ]]; then
    SINCE="$(git merge-base HEAD origin/master 2>/dev/null || echo "HEAD~10")"
fi

echo "=== AVAILABLE SKILLS ==="
skill_dir="$REPO/.claude/skills"
if [[ -d "$skill_dir" ]]; then
    while IFS= read -r skill_md; do
        skill_name="$(basename "$(dirname "$skill_md")")"
        # Extract SDO description from SKILL.md frontmatter
        description="$(awk '/^---/{p++} p==1 && /^description:/{sub(/^description: */,""); print; exit}' "$skill_md" 2>/dev/null || true)"
        printf '  %-35s %s\n' "$skill_name" "${description:-(no description)}"
    done < <(find "$skill_dir" -name "SKILL.md" | sort)
else
    echo "  (skills directory not found at $skill_dir)"
fi

echo ""
echo "=== SCRIPTS IN INDEX ==="
index="$REPO/.claude/scripts/INDEX.md"
if [[ -f "$index" ]]; then
    grep -E '^\|' "$index" | grep -v '^\| kind' | grep -v '^\|---' || echo "  (no script rows in INDEX.md)"
else
    echo "  (INDEX.md not found — run build-executable-index.sh)"
fi

echo ""
echo "=== RECENT COMMITS (since divergence from origin/master) ==="
git log --oneline "${SINCE}..HEAD" 2>/dev/null || git log --oneline -10

echo ""
echo "=== SKILL INVOCATIONS IN RECENT COMMITS ==="
git log --format="%s%n%b" "${SINCE}..HEAD" 2>/dev/null |
    grep -v '://' |
    grep -v '\.claude/' |
    grep -oE '(^| )/([a-z][-a-z]+)' | grep -oE '/[a-z][-a-z]+' |
    sort | uniq -c | sort -rn || echo "  (none found)"

echo ""
echo "NOTE: judgment synthesis (were the right skills used, what was bypassed)"
echo "  is an agent task — pass this output to a fresh-context agent for analysis."
