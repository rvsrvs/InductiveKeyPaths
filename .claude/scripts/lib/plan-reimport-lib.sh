#!/usr/bin/env bash
# plan-reimport-lib.sh — sourceable git-bug write helpers for plan-reimport.sh.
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
[[ -n "${_PLAN_REIMPORT_LIB_SOURCED:-}" ]] && return 0
_PLAN_REIMPORT_LIB_SOURCED=1
# Isolation: refuse live-tree resolution under BATS without PROJECT_ROOT.
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-reimport-lib.sh" || {
    unset _PLAN_REIMPORT_LIB_SOURCED
    return 1
}

# Driver-owned globals (plan-reimport.sh assigns these before reimport_run).
: "${plan_file:=}"
: "${dry_run:=false}"
: "${no_project:=false}"
: "${tmpdir:=}"
: "${ENUMERATE:=}"
: "${LABELS:=}"
: "${PLAN_BUG:=}"
: "${PLAN_PROJECT:=}"

if ! declare -F die >/dev/null 2>&1; then
    die() {
        echo "plan-reimport: error: $*" >&2
        exit 1
    }
fi
if ! declare -F log >/dev/null 2>&1; then
    log() { echo "plan-reimport: $*" >&2; }
fi

reimport_find_plan_bug() {
    slug="$(basename "$plan_file" .md)"
    log "slug: $slug"
    # Use plan-bug-enumerate.sh for ref-based lookup (git bug bug ls bleve index is stale on
    # git-bug 0.10.1 and cannot be used for slug filtering — D6 from plan-dag-hardening).
    # --status all: a landed plan's plan-bug is closed, and this script must be able to
    # reimport a closed plan's edits (e.g. a stub-comment repair on an already-landed
    # plan) just as well as an open one — plan-bug-enumerate.sh defaults to open-only.
    bug_id="$(/opt/homebrew/bin/bash "$ENUMERATE" --kind plan --status all \
        --label "slug:${slug}" 2>/dev/null | awk 'NR==1{print $1}')"
    [[ -n "$bug_id" ]] || die "no plan-bug found for slug: $slug"
    log "plan-bug: $bug_id"
}

reimport_read_comments() {
    local cid first_line node
    bug_json="$(with_store_lock git bug bug show "$bug_id" --format json 2>/dev/null)"
    [[ -n "$bug_json" ]] || die "could not read plan-bug $bug_id"

    postamble_header="$(/opt/homebrew/bin/bash "$LABELS" postamble-header)"

    preamble_cid=""
    postamble_cid=""
    declare -gA phase_cid # phase_cid[phase-N]  = comment id
    declare -gA phase_hdr # phase_hdr[phase-N]  = stored header line
    phase_cid=()
    phase_hdr=()

    while IFS=$'\t' read -r cid first_line; do
        if [[ "$first_line" == "<!-- node: "* ]]; then
            node="$(/opt/homebrew/bin/bash "$LABELS" parse-header --node "$first_line" 2>/dev/null || true)"
            if [[ -n "$node" ]]; then
                phase_cid["$node"]="$cid"
                phase_hdr["$node"]="$first_line"
            fi
        elif [[ "$first_line" == "$postamble_header" ]]; then
            # Last one wins (comments are read oldest-first; a repaired postamble
            # may have been appended more than once) — matches the preamble's
            # "last non-phase comment supersedes" model.
            postamble_cid="$cid"
        elif [[ -z "$preamble_cid" ]]; then
            preamble_cid="$cid"
        fi
    done < <(printf '%s' "$bug_json" |
        jq -r '.comments[] | [.id, (.message | split("\n")[0])] | @tsv')

    [[ -n "$preamble_cid" ]] || die "no preamble comment found in bug $bug_id"
    log "preamble comment: $preamble_cid"
    for n in "${!phase_cid[@]}"; do
        log "phase $n → comment ${phase_cid[$n]}"
    done
    [[ -n "$postamble_cid" ]] && log "postamble comment: $postamble_cid"
    return 0
}

reimport_update_preamble() {
    if [[ -s "$tmpdir/preamble.md" ]]; then
        if $dry_run; then
            log "[dry-run] update preamble comment $preamble_cid ($(wc -c <"$tmpdir/preamble.md") bytes)"
        else
            log "updating preamble comment $preamble_cid"
            # -m (not -F): git-bug's -F reader strips any line starting with '#'
            # (git's comment-char convention), silently destroying markdown
            # headings ('## Overview', '### Delivered vs. deferred', …) in the
            # preamble.
            with_store_lock git bug bug comment edit "$preamble_cid" \
                --non-interactive -m "$(cat "$tmpdir/preamble.md")"
        fi
    else
        log "preamble is empty — skipping preamble update"
    fi
}

reimport_update_one_phase() {
    local phase_file="$1" prev="${2:-}" node combined
    node="$(basename "$phase_file" .md)"

    if [[ -n "${phase_cid[$node]+x}" ]]; then
        # Existing comment: rebuild as stored header + new body
        combined="$tmpdir/combined-${node}.md"
        {
            printf '%s\n\n' "${phase_hdr[$node]}"
            cat "$phase_file"
        } >"$combined"
        if $dry_run; then
            log "[dry-run] update phase $node comment ${phase_cid[$node]} ($(wc -c <"$phase_file") bytes body)"
        else
            log "updating phase $node comment ${phase_cid[$node]}"
            # -m (not -F): git-bug's -F reader strips any line starting with
            # '#' (git's comment-char convention), silently destroying
            # markdown headings ('## Phase N', '### Checklist') in the body.
            with_store_lock git bug bug comment edit "${phase_cid[$node]}" \
                --non-interactive -m "$(cat "$combined")"
        fi
    else
        # New phase comment (e.g. phase-0 was never in git-bug). Linear
        # chain: first node is a DAG root; later nodes depend on previous.
        if $dry_run; then
            log "[dry-run] add new phase comment for $node"
        else
            log "adding new phase comment for $node"
            /opt/homebrew/bin/bash "$PLAN_BUG" phase-add \
                --plan "$bug_id" --node "$node" --deps "$prev" \
                --body-file "$phase_file"
        fi
    fi
}

reimport_update_phases() {
    local phase_file prev=""
    for phase_file in "$tmpdir"/phase-*.md; do
        [[ -f "$phase_file" ]] || continue
        reimport_update_one_phase "$phase_file" "$prev"
        prev="$(basename "$phase_file" .md)"
    done
}

reimport_update_postamble() {
    local combined
    if [[ -s "$tmpdir/postamble.md" ]]; then
        combined="$tmpdir/combined-postamble.md"
        {
            printf '%s\n\n' "$postamble_header"
            cat "$tmpdir/postamble.md"
        } >"$combined"
        if [[ -n "$postamble_cid" ]]; then
            if $dry_run; then
                log "[dry-run] update postamble comment $postamble_cid ($(wc -c <"$tmpdir/postamble.md") bytes body)"
            else
                log "updating postamble comment $postamble_cid"
                with_store_lock git bug bug comment edit "$postamble_cid" \
                    --non-interactive -m "$(cat "$combined")"
            fi
        else
            if $dry_run; then
                log "[dry-run] add new postamble comment"
            else
                log "adding new postamble comment"
                with_store_lock git bug bug comment new "$bug_id" -m "$(cat "$combined")"
            fi
        fi
    elif [[ -n "$postamble_cid" ]]; then
        # Postamble section removed from the .md. git-bug comments are CRDT
        # append-only (no delete) — leave the stale comment in place but say so
        # loudly; a future reprojection will keep re-emitting it until it is
        # edited by hand.
        log "WARN: postamble section removed from $plan_file but comment $postamble_cid still exists in git-bug (comments cannot be deleted; edit it by hand if the removal was intentional)"
    fi
}

reimport_write_projection() {
    # --force: this reimport has JUST made git-bug authoritative for $plan_file's
    # content (sections 4-6 above already pushed it), so the file being "modified
    # since the last projection" is exactly this reimport's own input, not
    # unrelated drift. Without --force, plan-project.sh's staleness guard
    # (lib/plan-projection-guard.sh) refuses to overwrite any plan that already
    # has a sentinel from a prior projection — i.e. every plan reimported more
    # than once — with a message that tells the caller to "push the edit into
    # git-bug first" even though that write just succeeded above (bug found
    # during /verify on PR #233's own diff).
    if ! $no_project; then
        if $dry_run; then
            log "[dry-run] would run plan-project.sh plan $bug_id"
        else
            log "writing canonical projection"
            /opt/homebrew/bin/bash "$PLAN_PROJECT" plan "$bug_id" --force
            log "projection written to plans/${slug}.md"
        fi
    fi
}

reimport_run() {
    reimport_find_plan_bug
    reimport_read_comments
    tmpdir="$(mktemp -d)"
    trap 'rm -rf "$tmpdir"' EXIT
    reimport_parse_plan_md
    reimport_normalize_sections
    reimport_update_preamble
    reimport_update_phases
    reimport_update_postamble
    reimport_write_projection
    log "done"
}
