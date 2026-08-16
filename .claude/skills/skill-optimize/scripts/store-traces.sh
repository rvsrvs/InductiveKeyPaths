#!/usr/bin/env bash
# when: you need to record a verbatim scoring artifact (build, test, law-verify, or oracle output)
#   into the skill-optimize corpus trace directory for a specific skill/round/item; called inline
#   by score.sh after each rollout phase to satisfy D8 trace storage.
# usage: store-traces.sh <skill> <round> <item-id> <artifact-kind> <content-file>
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
# store-traces.sh <skill> <round> <item-id> <artifact-kind> <content-file>
# Writes content-file into candidates/round-N/traces/item-id/kind.txt
#
# Arguments:
#   skill        — skill name (e.g. law-verify)
#   round        — round number (integer, e.g. 1)
#   item-id      — item identifier (e.g. item-01)
#   artifact-kind — artifact type: build, test, law-verify, oracle
#   content-file — path to the file whose content is to be stored (verbatim, D3)

if [[ $# -ne 5 ]]; then
	printf 'Usage: store-traces.sh <skill> <round> <item-id> <artifact-kind> <content-file>\n' >&2
	exit 1
fi

SKILL=$1
ROUND=$2
ITEM=$3
KIND=$4
CONTENT=$5

if [[ -z "$SKILL" ]]; then
	printf 'store-traces.sh: skill must not be empty\n' >&2
	exit 1
fi

if [[ -z "$ROUND" ]]; then
	printf 'store-traces.sh: round must not be empty\n' >&2
	exit 1
fi

if [[ -z "$ITEM" ]]; then
	printf 'store-traces.sh: item-id must not be empty\n' >&2
	exit 1
fi

if [[ -z "$KIND" ]]; then
	printf 'store-traces.sh: artifact-kind must not be empty\n' >&2
	exit 1
fi

if [[ ! -f "$CONTENT" ]]; then
	printf 'store-traces.sh: content-file not found: %s\n' "$CONTENT" >&2
	exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="${SCRIPT_DIR}/../corpus/$SKILL/candidates/round-$ROUND/traces/$ITEM"
mkdir -p "$DEST"
cp "$CONTENT" "$DEST/$KIND.txt"
