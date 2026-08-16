#!/usr/bin/env bash
# when: the plan-review workflow needs its evaluation-dimension list and the shared verification
#   preamble, or you want that list on the command line — enumerate every
#   references/dimensions/*.md and print it, with verify-preamble.md, as one JSON object.
# usage: plan-review-context.sh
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
# plan-review-context.sh — the dimension list and the verification preamble (A5).
#
# WHAT IT REPLACES. `DIMENSIONS` was a six-entry array of prompt literals in plan-review.js and
# again in plan-review.rhai, and `VERIFY_PREAMBLE` was a seventh literal concatenated onto each
# of them — two copies of roughly 90 lines of prompt text, kept in step by hand. The briefs are
# files now (references/dimensions/*.md), the preamble is a file, and this script lists them.
# Same disposition as skill-review's rule families in the same step, and for the same reason: a
# list that exists in three places has two copies and one source.
#
# Output — one JSON object:
#   { "dimensionDir": …, "preamble": <verify-preamble.md verbatim>, "dimensions": [key…],
#     "dimensionCount": n }
#
# `dimensionCount` is emitted so a spec can guard on an empty dimensions directory without a
# `length` operator, which Rec H's closed grammar deliberately excludes.
#
# Exit codes:
#   0 — object printed (dimensionCount may be 0)
#   1 — the skill's references/ directory is missing, so the object would be a lie

SCRIPT_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SKILL_DIR="${SCRIPT_DIR%/scripts}"
readonly DIMENSIONS_DIR="$SKILL_DIR/references/dimensions"
readonly PREAMBLE="$SKILL_DIR/references/verify-preamble.md"

command -v yq >/dev/null 2>&1 || {
    echo "plan-review-context: yq is not installed (brew install yq)" >&2
    exit 1
}
[[ -f "$PREAMBLE" ]] || {
    echo "plan-review-context: no verify-preamble.md at $PREAMBLE" >&2
    exit 1
}
[[ -d "$DIMENSIONS_DIR" ]] || {
    echo "plan-review-context: no dimensions directory at $DIMENSIONS_DIR" >&2
    exit 1
}

dimensions=()
while IFS= read -r path; do
    name="${path##*/}"
    dimensions+=("${name%.md}")
done < <(find "$DIMENSIONS_DIR" -maxdepth 1 -type f -name '*.md' | sort)

# mikefarah yq has no `--arg`; values reach the expression through the environment (strenv).
PR_DIR="$DIMENSIONS_DIR" \
    PR_PREAMBLE="$PREAMBLE" \
    PR_DIMENSIONS="$(printf '%s\n' "${dimensions[@]+"${dimensions[@]}"}")" \
    yq -n -o=json \
    '.dimensionDir = strenv(PR_DIR)
     | .preamble = load_str(strenv(PR_PREAMBLE))
     | .dimensions = (strenv(PR_DIMENSIONS) | split("\n") | map(select(. != "")))
     | .dimensionCount = (.dimensions | length)'
