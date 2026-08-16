#!/usr/bin/env bash
# when: you are running the deterministic half of a skill-optimize scoring round — applying a
#   candidate SKILL.md against held-out corpus items, capturing verbatim build/test/law-verify/oracle
#   traces (D8), and aggregating results into score.json; invoked by the skill-optimize SKILL.md loop.
# usage: score.sh <skill> <candidate-path> [<N>] [--oracle-mode swift]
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
# score.sh <skill> <candidate-path> [<N>] [--oracle-mode swift]
#
# Runs the deterministic scoring pipeline for a candidate SKILL.md against the
# held-out corpus items for the named skill.
#
# Arguments:
#   skill          — skill name (e.g. law-verify); must have a corpus/ directory
#   candidate-path — path to the candidate SKILL.md being evaluated
#   N              — (optional) round number; auto-detected from candidates/ if omitted
#   --oracle-mode swift — compile oracle.swift via swiftc and record real exit codes

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source-path=SCRIPTDIR source=lib/score-args-lib.sh
source "$SCRIPT_DIR/lib/score-args-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/score-item-lib.sh
source "$SCRIPT_DIR/lib/score-item-lib.sh"

export SKILL CANDIDATE_PATH ROUND ORACLE_MODE
export CORPUS CANDIDATES_DIR ROUND_DIR ITEMS_DIR SCRIPT_DIR
score_parse_args "$@" || exit 1
score_resolve_paths || exit 1
mkdir -p "$ROUND_DIR"
cp "$CANDIDATE_PATH" "$ROUND_DIR/candidate.md"
item_dirs=()
score_collect_items || exit 1

candidate_tokens=$("$SCRIPT_DIR/token-count.sh" "$CANDIDATE_PATH" | grep -o '"lines":[0-9]*' | cut -d: -f2 || echo 0)
export candidate_tokens
SCRATCH_DIR=$(mktemp -d "${TMPDIR:-/tmp}/skill-optimize-score-XXXXXX")
export SCRATCH_DIR
# shellcheck disable=SC2064
trap "rm -rf '$SCRATCH_DIR'" EXIT

items_json_lines=()
total_passes_correct=0
total_fails_broken=0
total_items=0

for item_dir in "${item_dirs[@]}"; do
	score_item_setup
	score_item_oracle
	score_item_result
done

score_write_json
