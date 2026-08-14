#!/opt/homebrew/bin/bash
# when: sourced by check-portability.sh for --list-portable helpers
# usage: source check-portability-lib.sh
# approved: no
# Sourceable helpers for check-portability.sh. Not an executable.
# Sourced by the driver; no set -e (caller owns errexit).
# Do not clobber SCRIPT_DIR.

[[ -n "${_CHECK_PORTABILITY_LIB_SOURCED:-}" ]] && return 0
_CHECK_PORTABILITY_LIB_SOURCED=1

# Inlined from the bats isolation helper so this portable skill does not
# source project-bound .claude/scripts/lib/test-isolation.sh.
require_test_isolation() {
    local lib_name="${1:-unknown library}"
    if [[ -n "${BATS_TEST_FILENAME:-}" && -z "${PROJECT_ROOT:-}" ]]; then
        echo "ERROR: PROJECT_ROOT must be set before sourcing ${lib_name} in tests" >&2
        return 1
    fi
    return 0
}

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
