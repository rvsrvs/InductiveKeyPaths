#!/usr/bin/env bash
# plan-project-render-lib.sh — sourceable render/cmd helpers for plan-project.sh.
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
[[ -n "${_PLAN_PROJECT_RENDER_LIB_SOURCED:-}" ]] && return 0
_PLAN_PROJECT_RENDER_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-project-render-lib.sh" || {
    unset _PLAN_PROJECT_RENDER_LIB_SOURCED
    return 1
}

_render_plan_header() {
    local json="$1" slug title release landed preamble
    slug="$(label_value "$json" "slug:")"
    [[ -n "$slug" ]] || die "plan-bug has no slug: label; cannot name the projection"
    title="$(printf '%s' "$json" | jq -r '.title')"
    release="$(label_value "$json" "release:")"
    landed="$(label_value "$json" "landed:")"
    printf '# %s\n\n' "$title"
    printf '> **Release:** %s\n' "${release:-_unset_}"
    if [[ -n "$landed" ]]; then
        printf '> **Landed:** %s\n' "$landed"
    else
        printf '> **Landed:** _assigned at land_\n'
    fi
    printf '>\n> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.\n'
    printf '> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.\n\n'
    printf -- '---\n\n'
    preamble="$(printf '%s' "$json" | plan_preamble_body)"
    if [[ -n "${preamble//[[:space:]]/}" ]]; then
        printf '%s\n\n' "$(printf '%s' "$preamble" | normalize_blanks)"
        printf -- '---\n\n'
    fi
}

_render_plan_glance() {
    local json="$1" order="$2" n state marker
    printf '## Phases at a Glance\n\n'
    printf '| Phase | Status |\n|---|---|\n'
    while IFS= read -r n; do
        [[ -n "$n" ]] || continue
        state="$(node_state "$json" "$n")"
        marker="$(state_marker "$state")"
        printf '| %s | %s %s |\n' "$n" "$marker" "$state"
    done <<<"$order"
    printf '\n'
}

_render_plan_phases() {
    local json="$1" order="$2" n state marker deps body
    while IFS= read -r n; do
        [[ -n "$n" ]] || continue
        state="$(node_state "$json" "$n")"
        marker="$(state_marker "$state")"
        deps="$(node_deps "$json" "$n")"
        body="$(node_body "$json" "$n")"
        body="$(sync_checklist_markers "$body" "$state")"
        printf -- '---\n\n'
        printf '## Phase `%s` — %s\n\n' "$n" "$marker"
        if [[ -n "$deps" ]]; then
            printf '> **Depends on:** %s\n\n' "$deps"
        else
            printf '> **Depends on:** _none (root)_\n\n'
        fi
        printf '%s\n\n' "$(printf '%s' "${body}" | normalize_blanks)"
    done <<<"$order"
}

_render_plan_postamble() {
    local json="$1" postamble
    postamble="$(printf '%s' "$json" | plan_postamble_body)"
    if [[ -n "${postamble//[[:space:]]/}" ]]; then
        printf -- '---\n\n'
        printf '%s\n\n' "$(printf '%s' "$postamble" | normalize_blanks)"
    fi
}

render_plan() {
    local json="$1" nodes order
    nodes="$(printf '%s' "$json" | node_slugs)"
    order="$(topo_sort "$json" "$nodes")"
    _render_plan_header "$json"
    _render_plan_glance "$json" "$order"
    _render_plan_phases "$json" "$order"
    _render_plan_postamble "$json"
}

cmd_plan() {
    local id="" to_stdout=false force=false
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --stdout) to_stdout=true && shift ;;
            --force) force=true && shift ;;
            -*) die "plan: unknown flag '$1'" ;;
            *) id="$1" && shift ;;
        esac
    done
    [[ -n "$id" ]] || die "plan: a plan-bug id is required"
    local json out slug
    json="$(plan_json "$id")"
    slug="$(label_value "$json" "slug:")"
    [[ -n "$slug" ]] || die "plan: plan-bug has no slug: label"
    out="$(render_plan "$json")"
    if $to_stdout; then
        printf '%s' "$out"
        printf '\n'
    else
        local repo dest
        repo="$(subject_repo_root)"
        dest="$repo/plans/$slug.md"
        $force || projection_guard_check "$dest" || die "plan: refusing to overwrite $dest (see above)"
        printf '%s' "$out" >"$dest"
        printf '\n' >>"$dest"
        projection_guard_commit "$dest"
        echo "Wrote $dest" >&2
    fi
}

index_sort_key() {
    local slug="$1" landed="${2:-}" date pend ver
    if [[ "$slug" =~ ^([0-9]{4}-[0-9]{2}-[0-9]{2})- ]]; then
        date="${BASH_REMATCH[1]}"
    else
        date="9999-99-99"
    fi
    if [[ -n "$landed" && "$landed" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
        pend=0
        printf -v ver '%05d.%05d.%05d' \
            "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}"
    else
        pend=1
        ver="00000.00000.00000"
    fi
    printf '%s\t%d\t%s\t%s' "$date" "$pend" "$ver" "$slug"
}

_index_row_from_labels() {
    local labels="$1" title="$2"
    local slug="" landed="" lab status version tagcell link skey
    while IFS= read -r lab; do
        case "$lab" in
            slug:*) slug="${lab#slug:}" ;;
            landed:*) landed="${lab#landed:}" ;;
        esac
    done < <(printf '%s' "$labels" | tr ',' '\n')
    [[ -n "$slug" ]] || return 1
    if [[ -n "$landed" ]]; then
        status="complete"
        version="$landed"
        tagcell="[${landed}](${TAG_URL_BASE}/${landed})"
    else
        status="in-progress"
        version="— (pending)"
        tagcell="—"
    fi
    link="[${slug}](${slug}.md)"
    skey="$(index_sort_key "$slug" "$landed")"
    printf '%s\t| %s | %s | %s | %s | %s |\n' "$skey" "$link" "$title" "$version" "$status" "$tagcell"
}

render_index() {
    printf '# InductiveKeyPath — Plans Index\n\n'
    printf '> Generated projection of every `kind:plan` git-bug — do not edit by hand.\n'
    printf '> Sorted by plan date, then landed version (pending last).\n'
    printf '> Whole store only: regenerate with `plan-project.sh index` (or `plan-index.sh` under a complete kind:plan graph).\n\n'
    printf '| Plan | Title | Version | Status | Tag |\n'
    printf '|---|---|---|---|---|\n'
    local -a rows=()
    local id st labels title row
    # shellcheck disable=SC2034
    while IFS=$'\t' read -r id st labels title; do
        [[ -n "$id" ]] || continue
        row="$(_index_row_from_labels "$labels" "$title")" || continue
        rows+=("$row")
    done < <(/opt/homebrew/bin/bash "$ENUMERATE" --kind plan 2>/dev/null)
    if ((${#rows[@]} > 0)); then
        printf '%s\n' "${rows[@]}" |
            LC_ALL=C sort -t $'\t' -k1,1 -k2,2n -k3,3 -k4,4 |
            cut -f5-
    fi
}

cmd_index() {
    local to_stdout=false force=false
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --stdout) to_stdout=true && shift ;;
            --force) force=true && shift ;;
            *) die "index: unknown argument '$1'" ;;
        esac
    done
    local out
    out="$(render_index)"
    if $to_stdout; then
        printf '%s\n' "$out"
    else
        local repo dest
        repo="$(subject_repo_root)"
        dest="$repo/plans/INDEX.md"
        $force || projection_guard_check "$dest" || die "index: refusing to overwrite $dest (see above)"
        printf '%s\n' "$out" >"$dest"
        projection_guard_commit "$dest"
        echo "Wrote $dest" >&2
    fi
}

cmd_ready() {
    local id="${1:-}"
    [[ -n "$id" ]] || die "ready: a plan-bug id is required"
    local json nodes order n state deps d dep_state blocking ready_count=0 blocked_count=0
    json="$(plan_json "$id")"
    nodes="$(printf '%s' "$json" | node_slugs)"
    order="$(topo_sort "$json" "$nodes")"
    while IFS= read -r n; do
        [[ -n "$n" ]] || continue
        state="$(node_state "$json" "$n")"
        [[ "$state" == "complete" ]] && continue
        deps="$(node_deps "$json" "$n")"
        blocking=""
        while IFS= read -r d; do
            dep_state="$(node_state "$json" "$d")"
            if [[ "$dep_state" != "complete" ]]; then
                blocking="$d"
                break
            fi
        done < <(split_deps "$deps")
        if [[ -n "$blocking" ]]; then
            printf 'BLOCKED %s (waiting on %s)\n' "$n" "$blocking"
            blocked_count=$((blocked_count + 1))
        else
            printf 'READY %s\n' "$n"
            ready_count=$((ready_count + 1))
        fi
    done <<<"$order"
    printf '# %d ready, %d blocked\n' "$ready_count" "$blocked_count"
}
