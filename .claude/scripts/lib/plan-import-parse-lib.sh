#!/usr/bin/env bash
# plan-import-parse-lib.sh — plan-file readers for plan-import.sh.
# Not an executable. Sourced by the driver; no set -e (caller owns errexit).
# Do not clobber SCRIPT_DIR.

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
[[ -n "${_PLAN_IMPORT_PARSE_LIB_SOURCED:-}" ]] && return 0
_PLAN_IMPORT_PARSE_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-import-parse-lib.sh" || {
    unset _PLAN_IMPORT_PARSE_LIB_SOURCED
    return 1
}

plan_title() {
    sed -n 's/^# \(.*\)$/\1/p' "$1" | head -n1
}

plan_release() {
    sed -n 's/^> \*\*Release:\*\* *\([a-zA-Z]*\).*$/\1/p' "$1" |
        head -n1 | tr '[:upper:]' '[:lower:]'
}

plan_landed() {
    sed -n 's/^> \*\*Landed:\*\* *\([0-9][0-9.]*\).*$/\1/p' "$1" |
        grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | head -n1 || true
}

plan_type() {
    local file="$1" t
    t="$(sed -n 's/^> \*\*Type:\*\* *\([a-z-]*\).*$/\1/p' "$file" | head -n1)"
    if [[ "$t" == "tooling" || "$t" == "swift-macro" ]]; then
        printf '%s' "$t"
    elif grep -qiE 'tooling/meta plan|meta/tooling plan' "$file"; then
        printf 'tooling'
    else
        printf 'swift-macro'
    fi
}

plan_frontmatter_extra() {
    awk '
        /^---[[:space:]]*$/ { exit }
        /^## / { exit }
        /^> \*\*(Release|Landed|Type):\*\*/ { next }
        /^> \*\*[A-Za-z][A-Za-z ]*:\*\*/ { print }
    ' "$1"
}

plan_trailing_postamble() {
    awk '
        /^## Phase [0-9]/ { in_phase = 1; in_post = 0; next }
        in_phase && /^## / { in_phase = 0 }
        in_phase { next }
        /^## / && !in_phase { in_post = 1 }
        in_post { print }
    ' "$1"
}

plan_preamble() {
    awk '
        /^## Phase / { exit }
        /^## Phases at a Glance/ { skip = 1; next }
        skip && /^## / { skip = 0 }
        skip { next }
        /^# / && !seen_section { next }
        /^>/ && !seen_section { next }
        /^---[[:space:]]*$/ && !seen_section { next }
        /^[[:space:]]*$/ && !seen_section { next }
        /^## / { seen_section = 1 }
        { lines[n++] = $0 }
        END {
            end = n
            while (end > 0 && lines[end - 1] ~ /^[[:space:]]*$/) end--
            for (i = 0; i < end; i++) print lines[i]
        }
    ' "$1"
}

phase_numbers() {
    sed -n 's/^## Phase \([0-9][0-9.]*\).*$/\1/p' "$1"
}

phase_node_slug() {
    printf 'phase-%s' "${1//./-}"
}

phase_title() {
    local file="$1" n="$2"
    sed -n "s/^## Phase ${n//./\\.} *— *\(.*\)$/\1/p" "$file" | head -n1
}

phase_block() {
    local file="$1" n="$2"
    awk -v h="## Phase ${n} " '
        $0 ~ "^"h"— " || $0 == "## Phase "n {inb=1; print; next}
        inb && /^## / {inb=0}
        inb {print}
    ' "$file"
}

checklist_state() {
    local block="$1" markers
    markers="$(printf '%s\n' "$block" | grep -oE '^- \[[ x~!]\]' || true)"
    if [[ -z "$markers" ]]; then
        printf 'not-started'
        return 0
    fi
    if grep -qF '[!]' <<<"$markers"; then
        printf 'blocked'
    elif grep -qF '[~]' <<<"$markers"; then
        printf 'in-progress'
    elif grep -qF '[ ]' <<<"$markers"; then
        printf 'not-started'
    else
        printf 'complete'
    fi
}
