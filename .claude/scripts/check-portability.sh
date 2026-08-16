#!/usr/bin/env bash
# when: you need to derive and report the portability scope of a skill directory, workflow .js,
#   or shared script .sh; or when you need to enforce that a portable-declared artifact does not
#   depend on project-bound resources (transitive closure check).
# usage: check-portability.sh <skill-dir | workflow.js | shared-script.sh>
#        check-portability.sh --list-portable <claude-dir>
# portability: any
# approved: yes
# Classify the portability scope of a skill directory, workflow .js, or shared script .sh.
#
# Usage: check-portability.sh <skill-dir | workflow.js | shared-script.sh>
#
# Output (to stdout):
#   SCOPE=portable|project
#   ARTIFACT=<path>
#   KIND=<skill|workflow|shared-script>
#   FINDINGS=<space-separated finding keys, or "none">
#
# Exit 0  — no declared-contract violation (scope may still be "project" for un-declared artifacts)
# Exit 1  — declared portable but derived project-bound (Must-fix contradiction)
#
# Algorithm: implements the Derived-Scope Algorithm from
#   .claude/skills/skill-creator/references/resource-resolution.md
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

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source-path=SCRIPTDIR source=lib/check-portability-lib.sh
source "$SCRIPT_DIR/lib/check-portability-lib.sh"

# --list-portable batch mode: enumerate portable-declared, closure-green artifacts.
if [[ "${1:-}" == "--list-portable" ]]; then
    cmd_list_portable "${2:-}" "$0"
    exit 0
fi

ARTIFACT_PATH="${1:?Usage: check-portability.sh <skill-dir|workflow.js|shared-script.sh>}"

# Resolve to an absolute path.
ARTIFACT_PATH="$(cd "$(dirname "$ARTIFACT_PATH")" && pwd)/$(basename "$ARTIFACT_PATH")"

# ---------------------------------------------------------------------------
# Step 0 — Detect artifact kind
# ---------------------------------------------------------------------------
KIND=""
if [[ -d "$ARTIFACT_PATH" ]]; then
    # Skill directory: must contain a SKILL.md
    if [[ ! -f "$ARTIFACT_PATH/SKILL.md" ]]; then
        echo "ERROR: directory '$ARTIFACT_PATH' does not contain SKILL.md" >&2
        exit 2
    fi
    KIND="skill"
elif [[ "$ARTIFACT_PATH" == *.js ]]; then
    KIND="workflow"
elif [[ "$ARTIFACT_PATH" == *.sh ]]; then
    KIND="shared-script"
else
    echo "ERROR: cannot determine artifact kind for '$ARTIFACT_PATH'" >&2
    exit 2
fi

# ---------------------------------------------------------------------------
# Collect all source files belonging to this artifact
# ---------------------------------------------------------------------------
SOURCE_FILES=()
if [[ "$KIND" == "skill" ]]; then
    SOURCE_FILES+=("$ARTIFACT_PATH/SKILL.md")
    while IFS= read -r -d '' f; do
        SOURCE_FILES+=("$f")
    done < <(find "$ARTIFACT_PATH/scripts" -type f -name '*.sh' -print0 2>/dev/null || true)
    # references/ is intentionally excluded: documentation files may discuss the anti-pattern
    # as counter-examples (e.g. resource-resolution.md shows both correct and anti patterns).
elif [[ "$KIND" == "workflow" ]]; then
    SOURCE_FILES+=("$ARTIFACT_PATH")
elif [[ "$KIND" == "shared-script" ]]; then
    SOURCE_FILES+=("$ARTIFACT_PATH")
fi

# ---------------------------------------------------------------------------
# Step 1 — Own-Resource Anti-Pattern Scan
# Strictly: pattern must have /.claude/skills or /.claude/scripts suffix
# immediately after the toplevel substitution.
# ---------------------------------------------------------------------------
FINDINGS=""
TOPLEVEL_REF_COUNT=0

# The anti-pattern patterns to detect (applied to all source files).
# We key on the presence of $(git rev-parse --show-toplevel)/.claude/skills
# or $(git rev-parse --show-toplevel)/.claude/scripts
# Using two equivalent forms: $(...) and backtick form.
# We also detect the variable forms: ${REPO}/.claude/skills, ${REPO}/.claude/scripts
# where REPO was assigned from git rev-parse --show-toplevel.
#
# Primary pattern: direct substitution with /.claude/skills or /.claude/scripts suffix.
# Comment lines (starting with #) are excluded: they may describe the anti-pattern
# without containing a functional occurrence of it.
for src in "${SOURCE_FILES[@]}"; do
    [[ -f "$src" ]] || continue
    count=$(grep -E \
        '\$\(git rev-parse --show-toplevel\)/\.claude/(skills|scripts)' \
        "$src" 2>/dev/null |
        grep -vcE '^[[:space:]]*#' || true)
    TOPLEVEL_REF_COUNT=$((TOPLEVEL_REF_COUNT + count))
done

# Secondary pattern: variable-indirected form — REPO=$(git rev-parse --show-toplevel)
# followed (anywhere in the file) by ${REPO}/.claude/skills or ${REPO}/.claude/scripts
# or $REPO/.claude/skills or $REPO/.claude/scripts.
# Detect any variable name that is assigned git rev-parse --show-toplevel and then used
# with /.claude/skills or /.claude/scripts.
# Comment lines are excluded from both the assignment scan and the usage count.
for src in "${SOURCE_FILES[@]}"; do
    [[ -f "$src" ]] || continue
    # Find all variable names assigned from git rev-parse --show-toplevel in this file
    # (non-comment lines only).
    var_names=()
    while IFS= read -r line; do
        # Match: VAR=$(git rev-parse --show-toplevel) or VAR=`git rev-parse --show-toplevel`
        # The pattern omits the literal '(' so it matches both $() and backtick forms.
        # shellcheck disable=SC2001
        varname=$(printf '%s' "$line" | sed -n 's/^[[:space:]]*\([A-Za-z_][A-Za-z0-9_]*\)=.*git rev-parse --show-toplevel.*/\1/p' | head -1)
        [[ -n "$varname" ]] && var_names+=("$varname")
    done < <(grep -vE '^[[:space:]]*#' "$src" 2>/dev/null || true)
    for vn in "${var_names[@]}"; do
        # Count non-comment uses of $VAR/.claude/skills or $VAR/.claude/scripts or ${VAR}/.claude/...
        count=$(grep -E \
            '(\$\{'"$vn"'\}|\$'"$vn"')/\.claude/(skills|scripts)' \
            "$src" 2>/dev/null |
            grep -vcE '^[[:space:]]*#' || true)
        TOPLEVEL_REF_COUNT=$((TOPLEVEL_REF_COUNT + count))
    done
done

if [[ "$TOPLEVEL_REF_COUNT" -gt 0 ]]; then
    FINDINGS="${FINDINGS:+$FINDINGS }OWN_RESOURCE_TOPLEVEL_REF"
fi

# ---------------------------------------------------------------------------
# Step 3 — ${CLAUDE_SKILL_DIR} in Script Check
# If this artifact is a .sh file, scan for ${CLAUDE_SKILL_DIR} (a script-environment non-variable).
# ---------------------------------------------------------------------------
SKILLDIR_IN_SCRIPT_COUNT=0

if [[ "$KIND" == "skill" ]]; then
    # Scan bundled scripts for ${CLAUDE_SKILL_DIR} — exclude comment lines (starting with #)
    # and grep-pattern strings (where the token appears escaped as \$\{CLAUDE_SKILL_DIR\}).
    # Only count actual variable-expansion usage, which is wrong in a script environment.
    for src in "${SOURCE_FILES[@]}"; do
        [[ -f "$src" ]] || continue
        [[ "$src" == *.sh ]] || continue
        count=$(grep -E '\$\{CLAUDE_SKILL_DIR\}' "$src" 2>/dev/null |
            grep -vcE '^[[:space:]]*#' || true)
        SKILLDIR_IN_SCRIPT_COUNT=$((SKILLDIR_IN_SCRIPT_COUNT + count))
    done
elif [[ "$KIND" == "shared-script" ]]; then
    count=$(grep -E '\$\{CLAUDE_SKILL_DIR\}' "$ARTIFACT_PATH" 2>/dev/null |
        grep -vcE '^[[:space:]]*#' || true)
    SKILLDIR_IN_SCRIPT_COUNT=$((SKILLDIR_IN_SCRIPT_COUNT + count))
fi

if [[ "$SKILLDIR_IN_SCRIPT_COUNT" -gt 0 ]]; then
    FINDINGS="${FINDINGS:+$FINDINGS }SKILLDIR_IN_SCRIPT"
fi

# ---------------------------------------------------------------------------
# Step 4 — Derive Scope
# ---------------------------------------------------------------------------
if [[ -z "$FINDINGS" ]]; then
    SCOPE="portable"
else
    SCOPE="project"
fi

# ---------------------------------------------------------------------------
# Step 2 — Dependency Edge Walk (for portable-declared artifacts only)
# This runs after the initial scope derivation but may upgrade SCOPE to project.
# ---------------------------------------------------------------------------

# Determine if the artifact declares portable intent.
DECLARED_PORTABLE="no"
if [[ "$KIND" == "skill" ]]; then
    # Check for portable: true in SKILL.md frontmatter
    fm_end=$(awk 'NR>1 && /^---[[:space:]]*$/ {print NR; exit}' "$ARTIFACT_PATH/SKILL.md")
    if [[ -n "${fm_end:-}" ]]; then
        if sed -n "1,${fm_end}p" "$ARTIFACT_PATH/SKILL.md" | grep -qE '^portable:[[:space:]]*true'; then
            DECLARED_PORTABLE="yes"
        fi
    fi
elif [[ "$KIND" == "shared-script" ]]; then
    # Check for # portability: any in the header (first 10 lines)
    if head -10 "$ARTIFACT_PATH" | grep -qE '^#[[:space:]]*portability:[[:space:]]*any'; then
        DECLARED_PORTABLE="yes"
    fi
fi

# Walk the dependency closure only for portable-declared artifacts.
if [[ "$DECLARED_PORTABLE" == "yes" ]]; then
    # Collect all source files to scan for shared-script dependencies.
    for src in "${SOURCE_FILES[@]}"; do
        [[ -f "$src" ]] || continue
        # Extract shared-script calls via ${CLAUDE_CONFIG_DIR:-$HOME/.claude}/scripts/ pattern
        # or $HOME/.claude/scripts/ pattern.
        # We look for calls like:
        #   "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/scripts/foo.sh"
        #   "${CLAUDE_SCRIPTS}/foo.sh" where CLAUDE_SCRIPTS was derived from CLAUDE_CONFIG_DIR
        #   "$HOME/.claude/scripts/foo.sh"
        # Extract shared-script names referenced via portable patterns.
        # The grep pattern uses single quotes intentionally — these are literal grep ERE patterns.
        # shellcheck disable=SC2016
        _shared_names=$(grep -hEo \
            '\$\{CLAUDE_CONFIG_DIR[^}]*\}/scripts/[A-Za-z0-9_.-]+\.sh|\$HOME/\.claude/scripts/[A-Za-z0-9_.-]+\.sh|\$\{CLAUDE_SCRIPTS\}/[A-Za-z0-9_.-]+\.sh|\$CLAUDE_SCRIPTS/[A-Za-z0-9_.-]+\.sh' \
            "$src" 2>/dev/null |
            grep -oE '[A-Za-z0-9_.-]+\.sh$' || true)
        while IFS= read -r script_name; do
            [[ -z "$script_name" ]] && continue
            # Try to locate the shared script in the repo.
            artifact_dir="$ARTIFACT_PATH"
            [[ -f "$artifact_dir" ]] && artifact_dir="$(dirname "$artifact_dir")"
            REPO=$(git -C "$artifact_dir" rev-parse --show-toplevel 2>/dev/null || true)
            [[ -z "$REPO" ]] && continue
            shared_script="$REPO/.claude/scripts/$script_name"
            if [[ ! -f "$shared_script" ]]; then
                # Script not found locally — cannot verify; skip (conservative: don't flag absent scripts)
                continue
            fi
            # Check if the shared script declares portability: any
            if ! head -10 "$shared_script" | grep -qE '^#[[:space:]]*portability:[[:space:]]*any'; then
                FINDINGS="${FINDINGS:+$FINDINGS }CLOSURE_VIOLATION"
                SCOPE="project"
                break 2
            fi
        done <<<"$_shared_names"
    done
fi

# ---------------------------------------------------------------------------
# Step 5 — Check Declared Contract
# ---------------------------------------------------------------------------
EXIT_CODE=0
if [[ "$DECLARED_PORTABLE" == "yes" ]] && [[ "$SCOPE" == "project" ]]; then
    FINDINGS="${FINDINGS:+$FINDINGS }DECLARED_PORTABLE_BUT_DERIVED_PROJECT"
    EXIT_CODE=1
fi

# ---------------------------------------------------------------------------
# Step 5b — Cross-pack references (F3's second defect)
# Reported, never fatal, and never a reason to change SCOPE — see the rationale in
# lib/check-portability-lib.sh.
# ---------------------------------------------------------------------------
if [[ -n "$(cross_pack_refs "$ARTIFACT_PATH" "$KIND")" ]]; then
    FINDINGS="${FINDINGS:+$FINDINGS }CROSS_PACK_REF"
fi

# ---------------------------------------------------------------------------
# Step 6 — Output
#
# RELOCATABLE is the axis F3 asks for: it is DERIVED (does this artifact resolve its
# resources without the repo?), where domain scope is DECLARED. SCOPE is the old
# spelling of the same verdict, still emitted because `portable-pack`'s deploy
# machinery and 8 bats assertions read it; it goes away when they are repointed.
# ---------------------------------------------------------------------------
echo "SCOPE=$SCOPE"
echo "RELOCATABLE=$([[ "$SCOPE" == "portable" ]] && echo yes || echo no)"
echo "ARTIFACT=$ARTIFACT_PATH"
echo "KIND=$KIND"
echo "FINDINGS=${FINDINGS:-none}"

exit "$EXIT_CODE"
