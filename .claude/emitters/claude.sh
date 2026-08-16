#!/usr/bin/env bash
# when: you have a .claude/workflows/*.workflow.yaml spec and need the Claude host's dialect
#   (.claude/workflows/<name>.js) printed from it — the generated file is a build output, so this
#   is the only sanctioned way to produce or refresh one.
# usage: claude.sh <spec.workflow.yaml>   (prints JavaScript on stdout)
# portability: any
# approved: yes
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
# claude.sh — the Claude back end of the workflow emitter (HarnessRefactoring Rec J, step A3).
#
# A thin wrapper so Rec G's tree and every call site can say `emitters/claude.sh` while the actual
# printer is Swift. Resource resolution is relative to this script, so it works unchanged in the
# working tree (.claude/emitters + .claude/WorkflowSpec + .claude/schemas) and from an installed
# pack (core/emitters + core/WorkflowSpec + core/schemas).
#
# Exit codes: 0 — printed; 1 — the spec did not validate, or the printer refused a shape;
#             2 — usage; 78 — no bash 5.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source-path=SCRIPTDIR source=lib/emitter-lib.sh
source "$SCRIPT_DIR/lib/emitter-lib.sh"

emitter_main claude "$@"
