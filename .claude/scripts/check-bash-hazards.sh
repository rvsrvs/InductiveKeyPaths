#!/usr/bin/env bash
# when: you are committing or reviewing a .sh file and must fail on `cmd | while read`
#   or warn about circular source without an include guard
# usage: check-bash-hazards.sh [file ...]   (no args → git-tracked *.sh)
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

REPO="$(git rev-parse --show-toplevel)"
cd "$REPO"

files=()
if [[ $# -gt 0 ]]; then
    files=("$@")
else
    while IFS= read -r f; do
        files+=("$f")
    done < <(git ls-files '*.sh')
fi

[[ ${#files[@]} -gt 0 ]] || exit 0

rc=0

flag_pipe_while() {
    local file="$1" raw stripped lineno=0
    while IFS= read -r raw || [[ -n "$raw" ]]; do
        lineno=$((lineno + 1))
        stripped="${raw%%#*}"
        if [[ "$stripped" =~ [|][[:space:]]*while[[:space:]]+(IFS=[[:space:]]+)?read ]]; then
            echo "ERROR: $file:$lineno: pipe-to-while-read (use process substitution)" >&2
            rc=1
        fi
    done <"$file"
}

file_has_include_guard() {
    grep -qE '[A-Za-z_][A-Za-z0-9_]*_SOURCED=' "$1"
}

sourced_basenames() {
    local file="$1"
    grep -E '^[[:space:]]*source[[:space:]]+' "$file" |
        sed -E 's/^[[:space:]]*source[[:space:]]+//; s/[[:space:]]*#.*$//' |
        sed -E 's/^["'\'']//; s/["'\'']$//' |
        awk -F/ '{ print $NF }' |
        sed -E 's/["'\'']$//' || true
}

declare -A HAZARD_GRAPH=()

warn_circular_sources() {
    local f base deps d start
    HAZARD_GRAPH=()
    for f in "${files[@]}"; do
        [[ -f "$f" ]] || continue
        base="$(basename "$f")"
        deps=""
        while IFS= read -r d; do
            [[ -n "$d" ]] || continue
            deps+="${d} "
        done < <(sourced_basenames "$f")
        HAZARD_GRAPH["$base"]="$deps"
    done
    for start in "${!HAZARD_GRAPH[@]}"; do
        _hazard_walk "$start" ""
    done
}

_hazard_walk() {
    local node="$1" stack="$2"
    local dep
    case " $stack " in
        *" $node "*)
            if ! _cycle_has_guard "$stack $node"; then
                echo "WARN: circular source ${stack} -> ${node}" >&2
            fi
            return 0
            ;;
    esac
    stack="${stack} ${node}"
    for dep in ${HAZARD_GRAPH[$node]:-}; do
        [[ -n "$dep" ]] || continue
        _hazard_walk "$dep" "$stack"
    done
}

_cycle_has_guard() {
    local token f
    for token in $1; do
        for f in "${files[@]}"; do
            if [[ "$(basename "$f")" == "$token" ]] && file_has_include_guard "$f"; then
                return 0
            fi
        done
    done
    return 1
}

for f in "${files[@]}"; do
    [[ -f "$f" ]] || continue
    flag_pipe_while "$f"
done
warn_circular_sources
exit "$rc"
