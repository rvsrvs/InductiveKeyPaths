#!/usr/bin/env bash
# when: after editing any .grok/workflows/*.rhai — structural contract suite
# usage: run-tests.sh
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
# Rhai workflow source-contract runner (mirror of .claude/workflows/tests/run-tests.sh).
# Asserts route/state contracts over .rhai source — not live agent quality.
# General live-harness coverage remains the deferred workflow-testing plan (f38d50b).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WF_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "== Rhai inventory + no-stub + parity =="
/opt/homebrew/bin/bats "$SCRIPT_DIR/common.bats"

echo "== issue-family contracts =="
/opt/homebrew/bin/bats "$SCRIPT_DIR/issue-family.bats"

echo "== plan-family contracts =="
/opt/homebrew/bin/bats "$SCRIPT_DIR/plan-family.bats"

echo "== other-family contracts =="
/opt/homebrew/bin/bats "$SCRIPT_DIR/other-family.bats"

echo "== all Rhai workflow contract suites passed ($WF_DIR) =="
