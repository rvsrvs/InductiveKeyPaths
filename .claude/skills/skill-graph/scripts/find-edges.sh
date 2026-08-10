#!/opt/homebrew/bin/bash
# Discovers invocation edges among skills.
# Prints one "SOURCE --> TARGET" line per edge found.
# portability: any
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
