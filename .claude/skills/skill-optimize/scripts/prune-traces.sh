#!/usr/bin/env bash
# when: you need to enforce the K-round rolling retention window for a skill's trace artifacts;
#   run after each score.sh invocation or on a maintenance pass to keep disk usage bounded
#   per the D10 prune policy (default K=5, overridable via retain.cfg).
# usage: prune-traces.sh <skill>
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
# prune-traces.sh <skill>
# Deletes traces/ for rounds outside K window; preserves score.json + candidate.md
#
# Reads K from corpus/<skill>/retain.cfg (default K=5).
# Enumerates round-*/ directories, keeps the most-recent K rounds' traces intact,
# and removes the traces/ subdirectory for all older rounds.
# score.json and candidate.md in each round directory are NEVER deleted.

if [[ $# -ne 1 ]]; then
	printf 'Usage: prune-traces.sh <skill>\n' >&2
	exit 1
fi

SKILL=$1

if [[ -z "$SKILL" ]]; then
	printf 'prune-traces.sh: skill must not be empty\n' >&2
	exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CORPUS="${SCRIPT_DIR}/../corpus/$SKILL"

if [[ ! -d "$CORPUS" ]]; then
	printf 'prune-traces.sh: corpus directory not found: %s\n' "$CORPUS" >&2
	exit 1
fi

# Read K from retain.cfg (default 5)
K=5
if [[ -f "$CORPUS/retain.cfg" ]]; then
	cfg_k=$(grep '^K=' "$CORPUS/retain.cfg" | cut -d= -f2 || true)
	if [[ -n "$cfg_k" ]]; then
		K=$cfg_k
	fi
fi

CANDIDATES_DIR="$CORPUS/candidates"
if [[ ! -d "$CANDIDATES_DIR" ]]; then
	# Nothing to prune
	exit 0
fi

# Enumerate round dirs sorted numerically (round-1, round-2, ..., round-N)
rounds=()
while IFS= read -r d; do
	rounds+=("$d")
done < <(find "$CANDIDATES_DIR" -maxdepth 1 -name 'round-*' -type d | while IFS= read -r p; do
	n="${p##*round-}"
	printf '%d\t%s\n' "$n" "$p"
done | sort -k1 -n | cut -f2)

total=${#rounds[@]}

# Nothing to prune when we have <= K rounds
if [[ $total -le $K ]]; then
	exit 0
fi

prune_count=$((total - K))

for ((i = 0; i < prune_count; i++)); do
	round_dir="${rounds[$i]}"
	# Non-empty guard: only proceed when round_dir is set and is a directory
	if [[ -z "$round_dir" ]]; then
		continue
	fi
	if [[ ! -d "$round_dir" ]]; then
		continue
	fi
	traces_dir="$round_dir/traces"
	# Non-empty guard before rm -rf: traces_dir must be non-empty string and exist as a directory
	if [[ -n "$traces_dir" && -d "$traces_dir" ]]; then
		rm -rf "$traces_dir"
	fi
done
