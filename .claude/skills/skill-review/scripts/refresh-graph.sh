#!/usr/bin/env bash
# Refresh the local invocation graph for a skill if stale.
# Accepts a bare skill name or a path to the skill directory or its SKILL.md.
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

arg=${1:?Usage: refresh-graph.sh SKILL_NAME|PATH}
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_GRAPH_SCRIPTS="${SCRIPT_DIR}/../../skill-graph/scripts"

STALE=$(/opt/homebrew/bin/bash "${SKILL_GRAPH_SCRIPTS}/graph-stale.sh" "$arg")
if [[ "$STALE" == "CURRENT" ]]; then
	echo "Local graph is current — no refresh needed."
else
	/opt/homebrew/bin/bash "${SKILL_GRAPH_SCRIPTS}/generate-focus-graph.sh" "$arg"
	echo "Local graph regenerated (was: $STALE)"
fi
