#!/opt/homebrew/bin/bash
# when: markdown-review (and optionally git-commit) must report relative .md link cycles
# usage: source .claude/scripts/lib/check-doc-links-cycles.sh
# approved: yes

[[ -n "${_CHECK_DOC_LINKS_CYCLES_SOURCED:-}" ]] && return 0
_CHECK_DOC_LINKS_CYCLES_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test-isolation.sh"
require_test_isolation "check-doc-links-cycles.sh" || {
    unset _CHECK_DOC_LINKS_CYCLES_SOURCED
    return 1
}

declare -A DOC_CYCLE_EDGES=()
declare -A DOC_CYCLE_MEMO=()

doc_cycle_relpath() {
    local root="$1" abs="$2"
    printf '%s' "${abs#"$root"/}"
}

doc_cycle_build_edges() {
    local root="$1"
    shift
    local file abs dir target path resolved rel to
    DOC_CYCLE_EDGES=()
    for file in "$@"; do
        abs="$root/$file"
        [ -f "$abs" ] || abs="$file"
        [ -f "$abs" ] || continue
        dir="$(dirname "$abs")"
        rel="$file"
        while IFS= read -r target; do
            [ -n "$target" ] || continue
            case "$target" in
                http://* | https://* | mailto:* | /*) continue ;;
            esac
            path="${target%%#*}"
            [ -n "$path" ] || continue
            resolved="$(resolve_md_file "$dir" "$root" "$path" || true)"
            [ -n "$resolved" ] || continue
            to="$(doc_cycle_relpath "$root" "$resolved")"
            [[ "$to" == "$resolved" && "$resolved" == "$root/"* ]] && to="${resolved#"$root"/}"
            DOC_CYCLE_EDGES["$rel"]+="${to} "
        done < <(extract_targets "$abs")
    done
}

doc_cycle_walk() {
    local node="$1" stack="$2"
    local dep
    if [[ -n "${DOC_CYCLE_MEMO[$node]:-}" ]]; then
        return 0
    fi
    case " $stack " in
        *" $node "*)
            echo "CYCLE: ${stack} -> ${node}"
            failures=$((failures + 1))
            return 0
            ;;
    esac
    stack="${stack} ${node}"
    for dep in ${DOC_CYCLE_EDGES[$node]:-}; do
        [[ -n "$dep" ]] || continue
        doc_cycle_walk "$dep" "$stack"
    done
    DOC_CYCLE_MEMO["$node"]=1
}

check_doc_cycles() {
    local root="$1"
    shift
    DOC_CYCLE_MEMO=()
    doc_cycle_build_edges "$root" "$@"
    local start
    for start in "${!DOC_CYCLE_EDGES[@]}"; do
        doc_cycle_walk "$start" ""
    done
}
