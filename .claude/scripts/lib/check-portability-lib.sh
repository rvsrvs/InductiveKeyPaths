#!/usr/bin/env bash
# check-portability-lib.sh — sourceable helpers for check-portability.sh.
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
[[ -n "${_CHECK_PORTABILITY_LIB_SOURCED:-}" ]] && return 0
_CHECK_PORTABILITY_LIB_SOURCED=1
# shellcheck source-path=SCRIPTDIR source=test-isolation.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/test-isolation.sh"
require_test_isolation "check-portability-lib.sh" || {
    unset _CHECK_PORTABILITY_LIB_SOURCED
    return 1
}

list_portable_skills() {
    local skills_dir="$1" self="$2" skill_md skill_dir skill_name fm_end result scope target
    [[ -d "$skills_dir" ]] || return 0
    while IFS= read -r -d '' skill_md; do
        skill_dir="$(dirname "$skill_md")"
        skill_name="$(basename "$skill_dir")"
        [[ "$skill_name" == pfw-* ]] && continue
        fm_end=$(awk 'NR>1 && /^---[[:space:]]*$/ {print NR; exit}' "$skill_md")
        [[ -z "${fm_end:-}" ]] && continue
        if ! sed -n "1,${fm_end}p" "$skill_md" | grep -qE '^portable:[[:space:]]*true'; then
            continue
        fi
        result=$("/opt/homebrew/bin/bash" "$self" "$skill_dir" 2>/dev/null) || true
        scope=$(printf '%s\n' "$result" | sed -n 's/^SCOPE=//p')
        [[ "$scope" != "portable" ]] && continue
        target="skills/${skill_name}"
        printf '%s\t%s\t%s\n' "skill" "$skill_dir" "$target"
    done < <(find "$skills_dir" -mindepth 2 -maxdepth 2 -name "SKILL.md" -print0 2>/dev/null | sort -z)
}

list_portable_scripts() {
    local scripts_dir="$1" self="$2" script_path script_name result scope target
    [[ -d "$scripts_dir" ]] || return 0
    while IFS= read -r -d '' script_path; do
        script_name="$(basename "$script_path")"
        [[ "$script_name" == pfw-* ]] && continue
        if ! head -10 "$script_path" | grep -qE '^#[[:space:]]*portability:[[:space:]]*any'; then
            continue
        fi
        result=$("/opt/homebrew/bin/bash" "$self" "$script_path" 2>/dev/null) || true
        scope=$(printf '%s\n' "$result" | sed -n 's/^SCOPE=//p')
        [[ "$scope" != "portable" ]] && continue
        target="scripts/${script_name}"
        printf '%s\t%s\t%s\n' "shared-script" "$script_path" "$target"
    done < <(find "$scripts_dir" -maxdepth 1 -name "*.sh" -print0 2>/dev/null | sort -z)
}

list_portable_workflows() {
    local workflows_dir="$1" self="$2" wf_path wf_name result scope target
    [[ -d "$workflows_dir" ]] || return 0
    while IFS= read -r -d '' wf_path; do
        wf_name="$(basename "$wf_path")"
        [[ "$wf_name" == pfw-* ]] && continue
        result=$("/opt/homebrew/bin/bash" "$self" "$wf_path" 2>/dev/null) || true
        scope=$(printf '%s\n' "$result" | sed -n 's/^SCOPE=//p')
        [[ "$scope" != "portable" ]] && continue
        target="workflows/${wf_name}"
        printf '%s\t%s\t%s\n' "workflow" "$wf_path" "$target"
    done < <(find "$workflows_dir" -maxdepth 1 -name "*.js" -print0 2>/dev/null | sort -z)
}

cmd_list_portable() {
    local claude_dir="${1:?Usage: check-portability.sh --list-portable <claude-dir>}"
    claude_dir="$(cd "$claude_dir" && pwd)"
    local self="$2"
    list_portable_skills "$claude_dir/skills" "$self"
    list_portable_scripts "$claude_dir/scripts" "$self"
    list_portable_workflows "$claude_dir/workflows" "$self"
}

# ---------------------------------------------------------------------------
# CROSS_PACK_REF (F3, B6)
#
# The classifier's second defect: OWN_RESOURCE_TOPLEVEL_REF detects own-resource refs
# only, and is blind to the cross-skill and cross-pack refs that are the actual
# extraction blocker. This adds the missing finding.
#
# It is REPORTED, NOT FATAL, and it deliberately does not flip the derived scope.
# Relocatability answers "does this resolve outside the repo?"; a cross-pack ref answers
# "does this still resolve once the packs are separate repos?" — two different questions
# on two different axes (F3's whole point). Making it flip the scope would also turn 8
# artifacts red today, weeks before B7–B10 are due to fix them, and a gate that is red
# for weeks is a gate that gets disabled.
# ---------------------------------------------------------------------------

# _pack_of <repo> <skill-name> — the `metadata.pack` axis B3 put on all 71 skills.
_pack_of() {
    local md="$1/.claude/skills/$2/SKILL.md"
    [[ -f "$md" ]] || return 1
    sed -n 's/^  pack:[[:space:]]*//p' "$md" | head -1
}

# cross_pack_refs <artifact-path> <kind> — print each cross-pack target skill name.
# Empty output means none. A skill with no declared pack (or a target with none) is
# skipped: an undeclared pack is B3's problem, and `harness doctor --invocation`
# already reports it.
cross_pack_refs() {
    local artifact="$1" kind="$2" dir repo self selfpack target targetpack
    [[ "$kind" == "skill" ]] || return 0
    dir="$artifact"
    self="$(basename "$dir")"
    repo="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null)" || return 0
    selfpack="$(_pack_of "$repo" "$self")" || return 0
    [[ -n "$selfpack" ]] || return 0
    while IFS= read -r target; do
        [[ "$target" == "$self" ]] && continue
        targetpack="$(_pack_of "$repo" "$target")" || continue
        [[ -n "$targetpack" && "$targetpack" != "$selfpack" ]] && printf '%s\n' "$target"
    done < <(grep -rhoE '\.claude/skills/[a-z0-9-]+' "$dir" 2>/dev/null |
        sed 's|.*/||' | sort -u)
    return 0
}
