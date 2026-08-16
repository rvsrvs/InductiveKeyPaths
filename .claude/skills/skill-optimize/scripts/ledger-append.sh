#!/usr/bin/env bash
# when: an accepted skill-optimize candidate edit needs to be recorded in the corpus audit trail;
#   call after human approval to append a ledger row summarising the round, pass-rate, and
#   mining revision to corpus/<skill>/ledger.md.
# usage: ledger-append.sh <skill> <score-json-path> <summary>
# approved: no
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
# ledger-append.sh <skill> <score-json-path> <summary>
#
# Reads the score.json at the given path, formats a ledger row:
#   | <round> | <summary> | <pass-rate> | <mining-rev> | <date> |
# and appends it to corpus/<skill>/ledger.md below the table header.
#
# Validates that score.json is non-empty and contains the required fields
# (skill, round, pass_rate) before writing. Exits non-zero on malformed input.
#
# Arguments:
#   skill          — skill name (e.g. law-verify)
#   score-json-path — path to the score.json for the accepted round
#   summary        — short human-readable description of the accepted edit

if [[ $# -ne 3 ]]; then
	printf 'Usage: ledger-append.sh <skill> <score-json-path> <summary>\n' >&2
	exit 1
fi

SKILL=$1
SCORE_JSON=$2
SUMMARY=$3

if [[ -z "$SKILL" ]]; then
	printf 'ledger-append.sh: skill must not be empty\n' >&2
	exit 1
fi

if [[ -z "$SCORE_JSON" ]]; then
	printf 'ledger-append.sh: score-json-path must not be empty\n' >&2
	exit 1
fi

if [[ -z "$SUMMARY" ]]; then
	printf 'ledger-append.sh: summary must not be empty\n' >&2
	exit 1
fi

if [[ ! -f "$SCORE_JSON" ]]; then
	printf 'ledger-append.sh: score.json not found: %s\n' "$SCORE_JSON" >&2
	exit 1
fi

# Validate non-empty
if [[ ! -s "$SCORE_JSON" ]]; then
	printf 'ledger-append.sh: score.json is empty: %s\n' "$SCORE_JSON" >&2
	exit 1
fi

# Extract required fields using grep+sed (no jq dependency)
extract_field() {
	local field="$1"
	local json_file="$2"
	# Match "field": value or "field": "value"
	grep -o "\"${field}\":[[:space:]]*[^,}]*" "$json_file" |
		head -1 |
		sed 's/^"[^"]*":[[:space:]]*//' |
		tr -d '"' |
		tr -d '[:space:]' ||
		true
}

round_val=$(extract_field "round" "$SCORE_JSON")
pass_rate_val=$(extract_field "pass_rate" "$SCORE_JSON")
skill_val=$(extract_field "skill" "$SCORE_JSON")

if [[ -z "$round_val" ]]; then
	printf 'ledger-append.sh: score.json missing required field "round": %s\n' "$SCORE_JSON" >&2
	exit 1
fi

if [[ -z "$pass_rate_val" ]]; then
	printf 'ledger-append.sh: score.json missing required field "pass_rate": %s\n' "$SCORE_JSON" >&2
	exit 1
fi

if [[ -z "$skill_val" ]]; then
	printf 'ledger-append.sh: score.json missing required field "skill": %s\n' "$SCORE_JSON" >&2
	exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CORPUS="${SCRIPT_DIR}/../corpus/$SKILL"

if [[ ! -d "$CORPUS" ]]; then
	printf 'ledger-append.sh: corpus directory not found: %s\n' "$CORPUS" >&2
	exit 1
fi

LEDGER="$CORPUS/ledger.md"
if [[ ! -f "$LEDGER" ]]; then
	printf 'ledger-append.sh: ledger.md not found: %s\n' "$LEDGER" >&2
	exit 1
fi

# Extract most recent mining-revision from ledger.md (the last <!-- mining-revision: SHA --> comment)
mining_rev="—"
while IFS= read -r line; do
	if [[ "$line" == *'<!-- mining-revision:'* ]]; then
		candidate_rev="${line#*<!-- mining-revision: }"
		candidate_rev="${candidate_rev%% *}"
		candidate_rev="${candidate_rev%-->}"
		candidate_rev="${candidate_rev%' -->'}"
		# Take the first 8 chars as a short SHA
		mining_rev="${candidate_rev:0:8}"
	fi
done <"$LEDGER"

DATE=$(date '+%Y-%m-%d')

# Format the ledger row
NEW_ROW="| ${round_val} | ${SUMMARY} | ${pass_rate_val} | ${mining_rev} | ${DATE} |"

# Append the row below the table header (after the |---|---|---|---|---| separator line)
# Strategy: append to end of file (ledger rows accumulate below the header)
printf '%s\n' "$NEW_ROW" >>"$LEDGER"

printf 'ledger-append.sh: appended round %s to %s\n' "$round_val" "$LEDGER"
