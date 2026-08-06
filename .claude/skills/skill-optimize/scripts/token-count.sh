#!/opt/homebrew/bin/bash
# when: you need the deterministic line-count proxy for a file's token size (I2 tiebreak);
#   used by score.sh to compare candidate SKILL.md sizes and break pass-rate ties in favor of
#   the shorter candidate.
# usage: token-count.sh <file>
# approved: no
set -euo pipefail
# token-count.sh <file>
# Returns a JSON {file, lines} using wc -l.
# Line count is the deterministic proxy for I2 (token size tiebreak).

if [[ $# -ne 1 ]]; then
    printf 'Usage: token-count.sh <file>\n' >&2
    exit 1
fi

FILE=$1

if [[ -z "$FILE" ]]; then
    printf 'token-count.sh: file argument must not be empty\n' >&2
    exit 1
fi

if [[ ! -f "$FILE" ]]; then
    printf 'token-count.sh: file not found: %s\n' "$FILE" >&2
    exit 1
fi

LINES=$(wc -l <"$FILE" | tr -d ' ')
printf '{"file":"%s","lines":%s}\n' "$FILE" "$LINES"
