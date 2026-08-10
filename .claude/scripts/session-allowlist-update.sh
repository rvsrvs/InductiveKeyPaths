#!/opt/homebrew/bin/bash
# when: session-audit handoff — append one or more allowlist patterns to
#   settings.json .permissions.allow[]. Skips patterns already present.
#   Accepts patterns as positional arguments or one-per-line on stdin.
# usage: session-allowlist-update.sh [<pattern> ...] [--settings <path>]
# portability: any
# approved: yes
set -euo pipefail

REPO="$(git rev-parse --show-toplevel)"
SETTINGS="$REPO/.claude/settings.json"
PATTERNS=()

# Argument handling: collect positional patterns and optional --settings override
while [[ $# -gt 0 ]]; do
	case "$1" in
	--settings)
		SETTINGS="$2"
		shift 2
		;;
	--settings=*)
		SETTINGS="${1#--settings=}"
		shift
		;;
	--)
		shift
		PATTERNS+=("$@")
		break
		;;
	-*)
		echo "Unknown option: $1" >&2
		exit 1
		;;
	*)
		PATTERNS+=("$1")
		shift
		;;
	esac
done

# If no positional patterns and stdin is a pipe, read one pattern per line
if [[ ${#PATTERNS[@]} -eq 0 ]] && [[ ! -t 0 ]]; then
	while IFS= read -r line; do
		[[ -n "$line" ]] && PATTERNS+=("$line")
	done
fi

if [[ ! -f "$SETTINGS" ]]; then
	echo "ERROR: settings file not found: $SETTINGS" >&2
	exit 1
fi

if [[ ${#PATTERNS[@]} -eq 0 ]]; then
	echo "No patterns supplied — nothing to do." >&2
	exit 0
fi

if ! command -v jq >/dev/null 2>&1; then
	echo "ERROR: jq required but not found (brew install jq)" >&2
	exit 1
fi

TMP="$(mktemp "${SETTINGS}.tmp.XXXXXX")"

for pattern in "${PATTERNS[@]}"; do
	# Check whether pattern is already present before modifying
	already_present="$(jq --arg p "$pattern" \
		'.permissions.allow | map(select(. == $p)) | length' \
		"$SETTINGS")"

	if [[ "$already_present" -gt 0 ]]; then
		printf 'Skipped: %s  (already present)\n' "$pattern"
		continue
	fi

	jq --arg p "$pattern" \
		'.permissions.allow |= (. + [$p] | unique)' \
		"$SETTINGS" >"$TMP"

	if ! jq . "$TMP" >/dev/null 2>&1; then
		echo "ERROR: jq produced invalid JSON for pattern: $pattern" >&2
		rm -f "$TMP"
		exit 1
	fi

	mv "$TMP" "$SETTINGS"
	printf 'Added:   %s\n' "$pattern"
done

# Clean up temp file if it still exists (e.g., all patterns were skipped)
rm -f "$TMP"
