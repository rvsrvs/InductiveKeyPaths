#!/usr/bin/env bash
# consistency-greps.sh — deterministic confirmations for vision-consistency-review.
#
# Backs the manual review in references/dispatch-prompt.md with fast, greppable
# invariants over the Swift sources. Two tiers:
#
#   Prohibitions — constructs removed by the Evolution.md protocol-stack removals
#     (Plans 2.8/2.9/2.14). Any occurrence in a *.swift source is a HARD failure;
#     the script exits non-zero. These are stable invariants.
#   Shape        — presence/count checks that orient the reviewer (how many @GADT
#     families, operators, {CaseName}Path structs). Informational only; never fail,
#     because the shipped surface legitimately evolves plan to plan.
#
# Scope is *.swift only: DocC/markdown may discuss removed constructs as history.
#
# Usage:
#   consistency-greps.sh          # audit the current repo (root discovered via git)
#   VCR_ROOT=/path/to/tree consistency-greps.sh   # audit an alternate tree (tests)
#
# Exit status: 0 if every prohibition holds; 1 if any prohibited construct is present.
#
# Extend by adding a check_absent line (new prohibition) or report_count line (new
# shape check). Keep prohibitions to genuinely-removed constructs so the gate stays
# stable as the API grows.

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

ROOT="${VCR_ROOT:-$(git rev-parse --show-toplevel)}"
SRC="$ROOT/Sources"

fail=0

# check_absent LABEL PATTERN — a prohibited construct; any *.swift match is a hard failure.
check_absent() {
    local label="$1" pattern="$2" hits
    hits=$(grep -rnE --include='*.swift' "$pattern" "$SRC" 2>/dev/null || true)
    if [[ -n "$hits" ]]; then
        printf 'FAIL  %s — prohibited construct present:\n%s\n' "$label" "$hits"
        fail=1
    else
        printf 'PASS  %s — absent\n' "$label"
    fi
}

# report_count LABEL PATTERN — informational shape check; prints a total, never fails.
report_count() {
    local label="$1" pattern="$2" total
    # `|| true`: grep exits 1 on zero matches, which pipefail would otherwise treat
    # as a script-aborting failure — a zero count is a valid informational result.
    total=$(grep -rcE --include='*.swift' "$pattern" "$SRC" 2>/dev/null | awk -F: '{ s += $NF } END { print s + 0 }' || true)
    printf 'INFO  %s — %s match(es)\n' "$label" "$total"
}

echo "== Prohibitions (Evolution.md protocol-stack removals; hard-fail) =="
check_absent "removed *Types protocols (Plan 2.8)" 'LensTypes|PrismTypes|OpticPathTypes|OpticTypes'
check_absent "AnyInductive* wrappers (Plan 2.9)" 'struct AnyInductiveKeyPath|struct AnyInductiveCasePath'
check_absent "First associated type (Plan 2.14)" 'associatedtype First'
check_absent "phantom classify surface" 'classifyMixed|func classify\b'
check_absent "generated Prisms namespace" 'enum Prisms'

echo
echo "== Shape (informational; evolves plan to plan) =="
report_count "@GADT-generated call sites" '@GADT\(namespace:'
report_count "{CaseName}Path: DependentTypes" 'Path: DependentTypes'
report_count "extensional operators (>=~ <=~ >~ <~)" 'infix operator (>=~|<=~|>~|<~)'

echo
if [[ "$fail" -ne 0 ]]; then
    echo "RESULT: prohibition failure(s) detected." >&2
    exit 1
fi
echo "RESULT: all prohibitions hold."
