#!/usr/bin/env bash
# Check whether a skill's local graph.mmd is current.
# Prints one of: MISSING | STALE:<reason> | CURRENT
#
# A graph is stale when the skill's own SKILL.md or any skill it directly
# invokes has been modified since graph.mmd was last written.
#
# The argument is either a bare skill name or a path to the skill directory or
# its SKILL.md; the skill name is derived here so callers pass through whatever
# they hold.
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

arg=${1:?Usage: graph-stale.sh SKILL_NAME|PATH}
arg=${arg%/}                          # drop any trailing slash
[[ "$arg" == *.md ]] && arg=${arg%/*} # drop a trailing /SKILL.md filename
SKILL=${arg##*/}                      # remaining basename is the skill name
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS_DIR="${SCRIPT_DIR}/../.."
GRAPH_FILE="${SKILLS_DIR}/$SKILL/assets/graph.mmd"

if [[ ! -f "$GRAPH_FILE" ]]; then
	echo "MISSING"
	exit 0
fi

# Skill's own SKILL.md newer than graph?
skill_md="${SKILLS_DIR}/$SKILL/SKILL.md"
if [[ -f "$skill_md" ]] && [[ "$skill_md" -nt "$GRAPH_FILE" ]]; then
	echo "STALE:$SKILL (own SKILL.md)"
	exit 0
fi

# Any directly invoked skill newer than graph?
while IFS= read -r line; do
	target=$(awk '{print $3}' <<<"$line")
	target_md="${SKILLS_DIR}/$target/SKILL.md"
	if [[ -f "$target_md" ]] && [[ "$target_md" -nt "$GRAPH_FILE" ]]; then
		echo "STALE:$target"
		exit 0
	fi
done < <(/opt/homebrew/bin/bash "${SCRIPT_DIR}/find-edges.sh" 2>/dev/null |
	grep "^${SKILL} --> " || true)

echo "CURRENT"
