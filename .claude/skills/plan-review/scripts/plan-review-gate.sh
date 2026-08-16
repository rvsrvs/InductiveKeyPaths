#!/usr/bin/env bash
# when: the plan-review workflow has a synthesized verdict and must apply the actionability gate
#   — promote every design concern missing an owner, a resolution path, or a defer horizon to a
#   Must-fix finding, and downgrade a "Ready to implement" verdict that no longer holds.
# usage: plan-review-gate.sh < '{"verdict":…,"findings":[…],"designConcerns":[…]}'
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
# plan-review-gate.sh — the actionability gate (A5).
#
# WHAT IT REPLACES, in plan-review.js: a loop over `synth.designConcerns` partitioning them into
# two arrays, an array spread building `promotedFindings`, a `promoted` flag, and a ternary that
# downgraded the verdict. Partition, spread, flag, ternary — all of them shape, none of them
# judgement. The judgement is upstream: the synthesizing agent decides what a design concern IS,
# and leaves a field empty when the plan does not say. This script only enforces the rule that
# an unfilable concern blocks the plan.
#
# Input — on stdin, the synthesizer's whole result:
#   { "verdict": …, "findings": [ {priority,item,location} … ],
#     "designConcerns": [ {item,rationale,owner,resolutionPath,deferHorizon} … ] }
# Output — the same shape, gated:
#   { "verdict": …, "findings": […], "designConcerns": […], "promoted": true|false,
#     "promotedCount": n }
#
# `designConcerns` on the way out holds only the concerns that survived — the actionable ones.
# The rest appear as Must-fix findings naming themselves, which is what makes them visible to
# the author rather than filed as an unactionable bug.
#
# Exit codes:
#   0 — object printed
#   1 — stdin did not parse, or is not an object with `verdict`

[[ $# -eq 0 ]] || {
    echo "plan-review-gate: takes no arguments; the payload arrives on stdin" >&2
    exit 1
}
command -v yq >/dev/null 2>&1 || {
    echo "plan-review-gate: yq is not installed (brew install yq)" >&2
    exit 1
}

payload="$(cat)"
[[ -n "${payload//[[:space:]]/}" ]] || {
    echo "plan-review-gate: empty payload on stdin" >&2
    exit 1
}

# A concern is unfilable when ANY of the three actionability fields is empty or absent — the
# synthesizing agent is told to leave them as empty strings rather than invent them.
#
# Two passes, and deliberately so: mikefarah yq has no `if/then/else`, and the `select`-plus-
# alternative idiom that stands in for one does NOT work when the branch value is a string
# literal — `false | select(.) | "x"` yields "x", because a literal does not depend on the
# filtered input. So the count comes out of yq and the verdict is chosen in bash, where a
# conditional is a conditional.
UNFILABLE_FILTER='(.designConcerns // [] | map(select(. != null))
    | map(select((.owner // "") == "" or (.resolutionPath // "") == "" or (.deferHorizon // "") == "")))'

promoted_count="$(printf '%s' "$payload" | yq -p=json -o=json "$UNFILABLE_FILTER | length")"

verdict="$(printf '%s' "$payload" | yq -p=json -o=json '.verdict // ""')"
verdict="${verdict%\"}"
verdict="${verdict#\"}"
if ((promoted_count > 0)) && [[ "$verdict" == "Ready to implement" ]]; then
    verdict="Needs fixes before implementation"
fi

# shellcheck disable=SC2016  # $name is a yq variable, not a shell expansion — single quotes are required.
printf '%s' "$payload" | PRG_VERDICT="$verdict" yq -p=json -o=json '
    . as $root
    | (.designConcerns // [] | map(select(. != null))) as $concerns
    | ($concerns | map(select(
          (.owner // "") == "" or (.resolutionPath // "") == "" or (.deferHorizon // "") == ""
      ))) as $unfilable
    | ($concerns | map(select(
          (.owner // "") != "" and (.resolutionPath // "") != "" and (.deferHorizon // "") != ""
      ))) as $filable
    | {
        "verdict": strenv(PRG_VERDICT),
        "findings": (($root.findings // []) + ($unfilable | map({
            "priority": "Must fix",
            "item": "Design concern \"" + .item + "\" cannot be actionably filed — supply owner, resolution path, and defer horizon before this plan can proceed.",
            "location": "plan-review: actionability gate"
        }))),
        "designConcerns": $filable,
        "promoted": (($unfilable | length) > 0),
        "promotedCount": ($unfilable | length)
      }
'
