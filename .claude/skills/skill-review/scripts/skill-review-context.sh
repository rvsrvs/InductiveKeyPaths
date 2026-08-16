#!/usr/bin/env bash
# when: the skill-review workflow needs the enforceable rule-family list and the vocabulary
#   preamble, or you want that list on the command line — enumerate every references/rules/*.md
#   and print it, with criteria.md, as one JSON object.
# usage: skill-review-context.sh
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
# skill-review-context.sh — the deterministic half of the skill-review workflow (A5).
#
# WHAT IT REPLACES. The rule-family list used to exist three times: one file per family under
# references/rules/, a `RULE_FAMILIES` literal in skill-review.js, and another in
# skill-review.rhai — with check-rule-families-sync.sh existing solely to keep the three in
# lockstep. The directory is the only one of the three that is a source; the other two were
# copies, and the checker was the cost of having them. Listing a directory is a `find`, so it
# belongs here, and the copies (and their checker) go away.
#
# The per-family *title* is gone too, rather than moved: every rule file's H1 is its title, and
# the reviewing agent reads that file anyway. A fourth copy of the same twelve strings would
# have been the same mistake one layer down.
#
# Output — one JSON object:
#   { "skillDir": …, "preamble": <criteria.md verbatim>, "families": [key…], "familyCount": n }
#
# `familyCount` is emitted so a spec can guard on an empty rules directory without a `length`
# operator, which Rec H's closed grammar deliberately excludes.
#
# Exit codes:
#   0 — object printed (familyCount may be 0)
#   1 — the skill's references/ directory is missing, so the object would be a lie

SCRIPT_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SKILL_DIR="${SCRIPT_DIR%/scripts}"
readonly RULES_DIR="$SKILL_DIR/references/rules"
readonly CRITERIA="$SKILL_DIR/references/criteria.md"

command -v yq >/dev/null 2>&1 || {
    echo "skill-review-context: yq is not installed (brew install yq)" >&2
    exit 1
}
[[ -f "$CRITERIA" ]] || {
    echo "skill-review-context: no criteria.md at $CRITERIA" >&2
    exit 1
}
[[ -d "$RULES_DIR" ]] || {
    echo "skill-review-context: no rules directory at $RULES_DIR" >&2
    exit 1
}

families=()
while IFS= read -r path; do
    name="${path##*/}"
    families+=("${name%.md}")
done < <(find "$RULES_DIR" -maxdepth 1 -type f -name '*.md' | sort)

# mikefarah yq has no `--arg`; values reach the expression through the environment (strenv).
SR_SKILL_DIR="$SKILL_DIR" \
    SR_CRITERIA="$CRITERIA" \
    SR_FAMILIES="$(printf '%s\n' "${families[@]+"${families[@]}"}")" \
    yq -n -o=json \
    '.skillDir = strenv(SR_SKILL_DIR)
     | .preamble = load_str(strenv(SR_CRITERIA))
     | .families = (strenv(SR_FAMILIES) | split("\n") | map(select(. != "")))
     | .familyCount = (.families | length)'
