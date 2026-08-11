#!/opt/homebrew/bin/bash
# when: you need to derive and report the portability scope of a skill directory, workflow .js,
#   or shared script .sh; or when you need to enforce that a portable-declared artifact does not
#   depend on project-bound resources (transitive closure check).
# usage: check-portability.sh <skill-dir | workflow.js | shared-script.sh>
#        check-portability.sh --list-portable <claude-dir>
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
set -euo pipefail

# ---------------------------------------------------------------------------
# --list-portable batch mode
# Usage: check-portability.sh --list-portable <claude-dir>
#
# Enumerates all portable-declared, closure-green artifacts under <claude-dir>
# (a directory containing skills/, scripts/, and workflows/ subdirectories).
# Emits one tab-separated row per artifact:
#   kind<TAB>source-path<TAB>target-path
# where target-path is the relative path within the user-scope ~/.claude root
# (e.g. skills/skill-name, scripts/foo.sh, workflows/bar.js).
#
# Exclusions:
#   - Any artifact whose name starts with pfw- (write-scope fence for vendor symlinks).
#   - Any artifact where the derived SCOPE is "project" (fails classifier).
#   - Any artifact that does not declare portable intent (no portable: true / portability: any).
# ---------------------------------------------------------------------------
if [[ "${1:-}" == "--list-portable" ]]; then
    CLAUDE_DIR="${2:?Usage: check-portability.sh --list-portable <claude-dir>}"
    CLAUDE_DIR="$(cd "$CLAUDE_DIR" && pwd)"
    SELF="$0"
    SKILLS_DIR="$CLAUDE_DIR/skills"
    SCRIPTS_DIR="$CLAUDE_DIR/scripts"
    WORKFLOWS_DIR="$CLAUDE_DIR/workflows"

    # --- Enumerate portable skills ---
    if [[ -d "$SKILLS_DIR" ]]; then
        while IFS= read -r -d '' skill_md; do
            skill_dir="$(dirname "$skill_md")"
            skill_name="$(basename "$skill_dir")"
            # Exclude pfw-* entries
            [[ "$skill_name" == pfw-* ]] && continue
            # Only skills with portable: true in frontmatter
            fm_end=$(awk 'NR>1 && /^---[[:space:]]*$/ {print NR; exit}' "$skill_md")
            [[ -z "${fm_end:-}" ]] && continue
            if ! sed -n "1,${fm_end}p" "$skill_md" | grep -qE '^portable:[[:space:]]*true'; then
                continue
            fi
            # Run the classifier on this skill; skip if project-bound
            result=$("/opt/homebrew/bin/bash" "$SELF" "$skill_dir" 2>/dev/null) || true
            scope=$(printf '%s\n' "$result" | sed -n 's/^SCOPE=//p')
            [[ "$scope" != "portable" ]] && continue
            target="skills/${skill_name}"
            printf '%s\t%s\t%s\n' "skill" "$skill_dir" "$target"
        done < <(find "$SKILLS_DIR" -mindepth 2 -maxdepth 2 -name "SKILL.md" -print0 2>/dev/null | sort -z)
    fi

    # --- Enumerate portable shared scripts ---
    if [[ -d "$SCRIPTS_DIR" ]]; then
        while IFS= read -r -d '' script_path; do
            script_name="$(basename "$script_path")"
            # Exclude pfw-* entries
            [[ "$script_name" == pfw-* ]] && continue
            # Only scripts declaring portability: any in the first 10 lines
            if ! head -10 "$script_path" | grep -qE '^#[[:space:]]*portability:[[:space:]]*any'; then
                continue
            fi
            # Run the classifier; skip if project-bound
            result=$("/opt/homebrew/bin/bash" "$SELF" "$script_path" 2>/dev/null) || true
            scope=$(printf '%s\n' "$result" | sed -n 's/^SCOPE=//p')
            [[ "$scope" != "portable" ]] && continue
            target="scripts/${script_name}"
            printf '%s\t%s\t%s\n' "shared-script" "$script_path" "$target"
        done < <(find "$SCRIPTS_DIR" -maxdepth 1 -name "*.sh" -print0 2>/dev/null | sort -z)
    fi

    # --- Enumerate portable workflows ---
    if [[ -d "$WORKFLOWS_DIR" ]]; then
        while IFS= read -r -d '' wf_path; do
            wf_name="$(basename "$wf_path")"
            # Exclude pfw-* entries
            [[ "$wf_name" == pfw-* ]] && continue
            # Run the classifier; skip if project-bound
            result=$("/opt/homebrew/bin/bash" "$SELF" "$wf_path" 2>/dev/null) || true
            scope=$(printf '%s\n' "$result" | sed -n 's/^SCOPE=//p')
            [[ "$scope" != "portable" ]] && continue
            target="workflows/${wf_name}"
            printf '%s\t%s\t%s\n' "workflow" "$wf_path" "$target"
        done < <(find "$WORKFLOWS_DIR" -maxdepth 1 -name "*.js" -print0 2>/dev/null | sort -z)
    fi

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
# Step 6 — Output
# ---------------------------------------------------------------------------
echo "SCOPE=$SCOPE"
echo "ARTIFACT=$ARTIFACT_PATH"
echo "KIND=$KIND"
echo "FINDINGS=${FINDINGS:-none}"

exit "$EXIT_CODE"
