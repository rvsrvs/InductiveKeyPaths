#!/usr/bin/env bash
# when: the plan-review workflow has its per-dimension review results and must decide which
#   Must-fix findings go to the adversarial verify pass — flatten the results, dedupe the
#   Must-fixes by (item + location), and cap the fan-out.
# usage: plan-review-findings.sh [--max N] < <per-dimension results as a JSON array>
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
# plan-review-findings.sh — the flatten, the dedupe and the cap (A5).
#
# WHAT IT REPLACES, in plan-review.js: `liveReviews.flatMap(r => r.findings)`, a `keyOf` closure
# building `${item} ${location}`.toLowerCase(), a `Set`-based dedupe loop over the Must-fixes,
# and `mustFix.slice(0, MAX_VERIFY_AGENTS)`. A flatten, a case fold, a set and a slice — four
# of the operations Rec H's grammar excludes, in the one place plan-review spends real money
# (each surviving Must-fix costs an adversarial verify agent).
#
# The cap is a *defensive* bound, not a policy: a plan that genuinely has more than --max
# Must-fix findings is a plan that needs revising, and the workflow says so rather than fanning
# out an unbounded number of agents. `capped` is emitted so the spec can log that fact without
# a comparison operator over two counts.
#
# Input — on stdin, the fan-out's results: a JSON array of objects each carrying `findings`.
# Output — one JSON object:
#   { "allFindings": […], "allCount": n, "mustFix": […], "mustFixCount": n,
#     "dedupedCount": n, "capped": true|false }
#
# `mustFix` is the deduped set truncated to --max; `dedupedCount` is its size BEFORE the cap, so
# "n findings, verifying the first m" is reportable.
#
# Exit codes:
#   0 — object printed (any count may be 0)
#   1 — bad arguments, or stdin did not parse as a JSON array

MAX=12
while [[ $# -gt 0 ]]; do
    case "$1" in
        --max)
            MAX="${2:?--max requires a value}"
            shift 2
            ;;
        *)
            echo "plan-review-findings: unknown argument: $1" >&2
            exit 1
            ;;
    esac
done
[[ "$MAX" =~ ^[0-9]+$ ]] || {
    echo "plan-review-findings: --max must be a non-negative integer" >&2
    exit 1
}
command -v yq >/dev/null 2>&1 || {
    echo "plan-review-findings: yq is not installed (brew install yq)" >&2
    exit 1
}

payload="$(cat)"
[[ -n "${payload//[[:space:]]/}" ]] || payload='[]'

# shellcheck disable=SC2016  # $name is a yq variable, not a shell expansion — single quotes are required.
printf '%s' "$payload" | PRF_MAX="$MAX" yq -p=json -o=json '
    (strenv(PRF_MAX) | tonumber) as $max
    | [.[] | select(. != null) | .findings // [] | .[]] as $all
    | ($all | map(select(.priority == "Must fix"))
            | unique_by(.item + " " + .location | downcase)) as $deduped
    | {
        "allFindings": $all,
        "allCount": ($all | length),
        "mustFix": [$deduped | to_entries | .[] | select(.key < $max) | .value],
        "dedupedCount": ($deduped | length),
        "capped": (($deduped | length) > $max)
      }
    | .mustFixCount = (.mustFix | length)
'
