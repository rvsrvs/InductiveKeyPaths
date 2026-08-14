#!/opt/homebrew/bin/bash
# when: you are running the deterministic half of a skill-optimize scoring round — applying a
#   candidate SKILL.md against held-out corpus items, capturing verbatim build/test/law-verify/oracle
#   traces (D8), and aggregating results into score.json; invoked by the skill-optimize SKILL.md loop.
# usage: score.sh <skill> <candidate-path> [<N>] [--oracle-mode swift]
# approved: no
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
