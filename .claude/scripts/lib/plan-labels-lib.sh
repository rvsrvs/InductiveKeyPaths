#!/usr/bin/env bash
# plan-labels-lib.sh — sourceable command helpers for plan-labels.sh.
# Not an executable. No set -e. Do not clobber SCRIPT_DIR.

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
[[ -n "${_PLAN_LABELS_LIB_SOURCED:-}" ]] && return 0
_PLAN_LABELS_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-labels-lib.sh" || {
    unset _PLAN_LABELS_LIB_SOURCED
    return 1
}

if ! declare -F die >/dev/null 2>&1; then
    die() {
        echo "Error: $1" >&2
        exit 1
    }
fi

# Exit 0 iff the single argument is a well-formed reserved label.
cmd_validate_label() {
    local label="${1:-}"
    [[ -n "$label" ]] || return 1
    case "$label" in
        kind:*) [[ "${label#kind:}" =~ ^(plan|bug)$ ]] ;;
        type:*) [[ "${label#type:}" =~ ^(swift-macro|tooling)$ ]] ;;
        slug:*) [[ "${label#slug:}" =~ $DATE_SLUG_RE ]] ;;
        release:*) [[ "${label#release:}" =~ ^(major|minor|patch)$ ]] ;;
        landed:*) [[ "${label#landed:}" =~ $SEMVER_RE ]] ;;
        priority:*) [[ "${label#priority:}" =~ ^(high|med|low)$ ]] ;;
        phase/*)
            local rest="${label#phase/}"
            local slug="${rest%%:*}" state="${rest#*:}"
            [[ "$rest" == *:* ]] || return 1
            [[ "$slug" =~ $PHASE_SLUG_RE ]] || return 1
            state_ok "$state"
            ;;
        *) return 1 ;;
    esac
}

# Print the canonical write-once header for a node slug and optional deps.
cmd_header() {
    local slug="${1:-}" deps="${2:-}"
    [[ "$slug" =~ $PHASE_SLUG_RE ]] || die "node slug must be a kebab token, got '$slug'"
    if [[ -n "$deps" ]]; then
        local d
        while IFS= read -r d; do
            [[ "$d" =~ $PHASE_SLUG_RE ]] || die "dep '$d' must be a kebab token"
        done < <(printf '%s\n' "$deps" | tr ',' '\n')
    fi
    printf '<!-- node: %s --><!-- deps: %s -->\n' "$slug" "$deps"
}

# _read_body <arg> — echo the argument's file contents if it names a readable
# file, else echo the argument literally. Lets every body command take either.
_read_body() {
    if [[ -f "$1" ]]; then
        cat "$1"
    else
        printf '%s' "$1"
    fi
}

# _first_line <body> — the first physical line, with any trailing CR stripped.
_first_line() {
    local first
    first="$(printf '%s\n' "$1" | head -n1)"
    printf '%s' "${first%$'\r'}"
}

cmd_parse_header() {
    local field="${1:-}" arg="${2:-}"
    [[ "$field" =~ ^--(node|deps)$ ]] || die "parse-header expects --node or --deps, got '$field'"
    local body first
    body="$(_read_body "$arg")"
    first="$(_first_line "$body")"
    [[ "$first" =~ $HEADER_RE ]] || die "comment does not open with a well-formed node header"
    if [[ "$field" == "--node" ]]; then
        printf '%s\n' "${BASH_REMATCH[1]}"
    else
        printf '%s\n' "${BASH_REMATCH[3]}"
    fi
}

# Exit 0 iff the body opens with a well-formed header line.
cmd_validate_comment() {
    local arg="${1:-}" body first
    body="$(_read_body "$arg")"
    first="$(_first_line "$body")"
    [[ "$first" =~ $HEADER_RE ]]
}

# Print the canonical marker line that opens a postamble comment.
cmd_postamble_header() {
    printf '%s\n' "$POSTAMBLE_HEADER"
}

# Exit 0 iff the body's first line is exactly the postamble marker.
cmd_is_postamble() {
    local arg="${1:-}" body first
    body="$(_read_body "$arg")"
    first="$(_first_line "$body")"
    [[ "$first" == "$POSTAMBLE_HEADER" ]]
}
