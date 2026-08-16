#!/usr/bin/env bash
# when: the plan-review workflow's adversarial verify pass has returned and its verdicts must be
#   applied to the finding set — re-price or drop each refuted Must-fix, leave everything else
#   alone, and compute the fallback verdict the synthesizer would otherwise be guessed for.
# usage: plan-review-adjust.sh < '{"findings":[…],"verdicts":[…]}'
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
# plan-review-adjust.sh — applying the verify verdicts (A5).
#
# WHAT IT REPLACES, in plan-review.js: a `Map` keyed by the same `${item} ${location}`
# case-folded key, a loop that spread-copied each refuted finding with a revised priority, and
# an `adjusted.some(f => …)` that guessed a verdict when the synthesizing agent returned
# nothing. A map, an object spread, a predicate over a collection — none of them expressible in
# Rec H's grammar, and all of them arithmetic over data rather than judgement about it.
#
# PAIRING. The old JS paired finding to verdict positionally, through a `.then` that closed over
# the finding. A fan-out's results cannot be paired positionally — a dropped agent comes back as
# null and the emitter filters it out, which shifts every index after it. So each verdict
# carries the `item` and `location` it judged, and the join here is by key. A verdict whose key
# matches no finding is ignored rather than guessed at.
#
# Input — on stdin, one object:
#   { "findings": [ {priority,item,location} … ],      the WHOLE finding set, not just Must-fix
#     "verdicts": [ {refuted,revisedPriority,item,location} … ] }
# Output — one JSON object:
#   { "findings": […], "count": n, "heuristicVerdict": … }
#
# `heuristicVerdict` is what the workflow returns if the synthesizing agent yields nothing: the
# same rule the old JS applied inline — anything actionable left means fixes are needed.
#
# Exit codes:
#   0 — object printed
#   1 — stdin did not parse, or is not an object with `findings`

[[ $# -eq 0 ]] || {
    echo "plan-review-adjust: takes no arguments; the payload arrives on stdin" >&2
    exit 1
}
command -v yq >/dev/null 2>&1 || {
    echo "plan-review-adjust: yq is not installed (brew install yq)" >&2
    exit 1
}

payload="$(cat)"
[[ -n "${payload//[[:space:]]/}" ]] || {
    echo "plan-review-adjust: empty payload on stdin" >&2
    exit 1
}

# mikefarah yq has no `if/then/else`. Where the two branches are *data* — a finding re-priced,
# or the finding unchanged — `select` plus the alternative operator stands in for one, because a
# failed `select` yields nothing and `//` takes over. Where a branch is a string *literal* that
# idiom silently fails (a literal does not depend on the filtered input), so the fallback verdict
# is chosen in bash below rather than in the filter.
#
# A refuted finding is re-priced to its revised priority — including the literal "drop" — and the
# drops are filtered out in the following step rather than special-cased in the join.
# shellcheck disable=SC2016  # $name is a yq variable, not a shell expansion — single quotes are required.
adjusted="$(printf '%s' "$payload" | yq -p=json -o=json '
    (.verdicts // [] | map(select(. != null))) as $verdicts
    | [
        .findings // [] | .[]
        | . as $f
        | ($verdicts
            | map(select(
                (.item + " " + .location | downcase) == ($f.item + " " + $f.location | downcase)))
            | .[0]) as $v
        | (($v
             | select($f.priority == "Must fix" and .refuted == true)
             | $f * {"priority": .revisedPriority}) // $f)
      ]
    | map(select(.priority != "drop"))
')"

# shellcheck disable=SC2016  # $name is a yq variable, not a shell expansion — single quotes are required.
actionable="$(printf '%s' "$adjusted" | yq -p=json -o=json '
    map(select(.priority == "Must fix" or .priority == "Should fix")) | length')"

heuristic="Ready to implement"
((actionable == 0)) || heuristic="Needs fixes before implementation"

# shellcheck disable=SC2016  # $name is a yq variable, not a shell expansion — single quotes are required.
printf '%s' "$adjusted" | PRA_VERDICT="$heuristic" yq -p=json -o=json '
    . as $adjusted
    | {
        "findings": $adjusted,
        "count": ($adjusted | length),
        "heuristicVerdict": strenv(PRA_VERDICT)
      }
'
