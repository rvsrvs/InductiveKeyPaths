#!/usr/bin/env bash
# Discovers invocation edges among skills.
# Prints one "SOURCE --> TARGET" line per edge found.
# portability: any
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

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS_DIR="${SCRIPT_DIR}/../.."

mapfile -t ALL_SKILLS < <(ls "$SKILLS_DIR")

for source in "${ALL_SKILLS[@]}"; do
	skill_file="$SKILLS_DIR/$source/SKILL.md"
	[[ -f "$skill_file" ]] || continue

	for target in "${ALL_SKILLS[@]}"; do
		[[ "$source" == "$target" ]] && continue

		# Match invocation patterns:
		#   /target (slash-invocation)
		#   `target` skill  (backtick + "skill")
		#   Invoke the `target`
		#   invoke `target`
		#   Run `/target`
		if grep -qE "(^|[^a-z-])/${target}([^a-z-]|$)|\`${target}\`[[:space:]]skill|Invoke[^.]*\`${target}\`|Run[^.]*\`/${target}\`" \
			"$skill_file" 2>/dev/null; then
			echo "${source} --> ${target}"
		fi
	done
done
