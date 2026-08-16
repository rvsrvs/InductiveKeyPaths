#!/usr/bin/env bash
# plan-final-tag-lib.sh — sourceable helpers for plan-final-tag.sh.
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
[[ -n "${_PLAN_FINAL_TAG_LIB_SOURCED:-}" ]] && return 0
_PLAN_FINAL_TAG_LIB_SOURCED=1
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/../../../../scripts/lib/test-isolation.sh"
require_test_isolation "plan-final-tag-lib.sh" || {
    unset _PLAN_FINAL_TAG_LIB_SOURCED
    return 1
}

usage() {
    echo "Usage: plan-final-tag.sh --title \"Plan M · Phase N — <Title>\"" >&2
    echo "       plan-final-tag.sh --plan M --phase N" >&2
    echo "       plan-final-tag.sh --stamp-landed --plan M --version X.Y.Z" >&2
    exit 1
}

# stamp_landed <plan-file> <version>
stamp_landed() {
    local file="$1" version="$2"
    grep -qE '^>[[:space:]]*\*\*Release:\*\*' "$file" || {
        echo "Error: no '> **Release:**' header in $file to anchor the Landed stamp" >&2
        return 1
    }
    local stamp="> **Landed:** ${version}"
    local tmp
    tmp="$(mktemp)"
    awk -v stamp="$stamp" '
        /^>[[:space:]]*\*\*Landed:\*\*/ { next }
        { print }
        /^>[[:space:]]*\*\*Release:\*\*/ { print stamp }
    ' "$file" >"$tmp"
    mv "$tmp" "$file"
}

# stamp_landed_label <bug-id> <version> — idempotent plan→tag label write.
stamp_landed_label() {
    local bug_id="$1" version="$2"
    local landed_label prior has_target=false
    landed_label="$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-labels.sh" emit landed "$version")" ||
        {
            echo "Error: '$version' is not a valid semver for a landed: label" >&2
            return 1
        }
    local priors=()
    while IFS= read -r prior; do
        [[ -n "$prior" ]] && priors+=("$prior")
    done < <(
        with_store_lock git bug bug show "$bug_id" --format json 2>/dev/null |
            jq -r '.labels[]? | select(startswith("landed:"))' || true
    )
    for prior in "${priors[@]+"${priors[@]}"}"; do
        if [[ "$prior" == "$landed_label" ]]; then
            has_target=true
            continue
        fi
        with_store_lock with_gitbug_lock git bug bug label rm "$bug_id" "$prior" || true
    done
    if [[ "$has_target" != true ]]; then
        with_store_lock with_gitbug_lock git bug bug label new "$bug_id" "$landed_label" || true
    fi
    return 0
}

resolve_plan_file_name() {
    if [[ "$PLAN" =~ ^[0-9]+(\.[0-9]+)*$ || "$PLAN" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+$ ]]; then
        /opt/homebrew/bin/bash "$PARSE_PLAN_ID" "$PLAN" | sed -n 's/^PLAN_FILE=//p'
    elif [[ "$PLAN" =~ ^([0-9]+)([a-z])$ ]]; then
        printf 'Plan%s.md' "$PLAN"
    else
        echo "Error: unrecognized plan id form: $PLAN" >&2
        return 1
    fi
}

run_stamp_landed() {
    local resolve landed_source landed_bug_id
    resolve="$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-resolve.sh" "$PLAN" 2>/dev/null || true)"
    landed_source="$(sed -n 's/^SOURCE=//p' <<<"$resolve")"
    landed_bug_id="$(sed -n 's/^PLAN_BUG_ID=//p' <<<"$resolve")"
    if [[ "$landed_source" == "gitbug" && -n "$landed_bug_id" ]]; then
        stamp_landed_label "$landed_bug_id" "$VERSION" || return 1
    fi
    stamp_landed "$PLAN_FILE" "$VERSION"
    echo "LANDED_STAMPED=${VERSION}"
    echo "PLAN_FILE=${PLAN_FILE}"
}

# derive_version_tag <plan-id> — Dewey rule from [[Development/Plan-Numbering]].
derive_version_tag() {
    local id="$1"
    if [[ "$id" =~ ^[0-9]+$ ]]; then
        echo "0.${id}.0"
    elif [[ "$id" =~ ^[0-9]+\.[0-9]+$ ]]; then
        echo "0.${id}"
    elif [[ "$id" =~ ^([0-9]+)([a-z])$ ]]; then
        local n="${BASH_REMATCH[1]}"
        local letter="${BASH_REMATCH[2]}"
        local ord
        ord=$(printf '%d' "'$letter")
        local index=$((ord - 96))
        echo "0.${n}.${index}"
    else
        echo "Error: cannot derive a version tag for plan id: $id" >&2
        return 1
    fi
}

_read_release_label() {
    git bug bug show "$1" --format json 2>/dev/null |
        jq -r '.labels[]? | select(startswith("release:")) | sub("^release:"; "")' |
        head -n1
}

read_release_kind() {
    local resolve source bug_id kind
    resolve="$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-resolve.sh" "$PLAN" 2>/dev/null || true)"
    source="$(sed -n 's/^SOURCE=//p' <<<"$resolve")"
    bug_id="$(sed -n 's/^PLAN_BUG_ID=//p' <<<"$resolve")"
    if [[ "$source" == "gitbug" && -n "$bug_id" ]]; then
        kind="$(with_store_lock _read_release_label "$bug_id")"
        if [[ "$kind" =~ ^(major|minor|patch)$ ]]; then
            printf '%s' "$kind"
            return 0
        fi
    fi
    grep -oiE '^>[[:space:]]*\*\*Release:\*\*[[:space:]]*(major|minor|patch)' "$PLAN_FILE" |
        grep -oiE '(major|minor|patch)$' |
        head -1 |
        tr '[:upper:]' '[:lower:]'
}

emit_verdict() {
    echo "PLAN=${PLAN}"
    echo "PLAN_LABEL=${PLAN_LABEL}"
    echo "PHASE=${PHASE}"
    echo "MAX_PHASE=${MAX_PHASE}"
    echo "TITLE_FORM=${TITLE_FORM}"
    echo "IS_PLAN_FINAL=${IS_PLAN_FINAL}"
    if [[ "$IS_PLAN_FINAL" == "true" ]]; then
        RELEASE="$(read_release_kind || true)"
        if [[ -n "$RELEASE" ]]; then
            echo "RELEASE=${RELEASE}"
        else
            VERSION_TAG="$(derive_version_tag "$PLAN")"
            echo "VERSION_TAG=${VERSION_TAG}"
        fi
    fi
}
