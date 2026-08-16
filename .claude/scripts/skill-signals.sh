#!/usr/bin/env bash
# when: before running /skill-review to supply objective, deterministic signals to the
#   review workflow; also run directly to inspect a skill's signal values.
# usage: skill-signals.sh <skill-name-or-path>
#   skill-name-or-path — bare skill name (e.g. plan-review), a path to the skill dir,
#                        or a path to the SKILL.md file
# portability: any
# approved: yes
# Emit deterministic skill-review signals for one skill as KEY=VALUE lines.
# The enforceable rule families in references/criteria.md consume these objective facts;
# an agent applies the thresholds and judges only the ambiguous residue. This is the
# script-review pattern (objective gate, then LLM pass) applied to skill review itself.
# Not the four quality dimensions (discoverability / usability / token efficiency /
# improvability) — those are authoring trade-offs in skill-creator, not signal keys.
#
# Argument: a bare skill name or a path to the skill directory or its SKILL.md.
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

arg=${1:?Usage: skill-signals.sh SKILL_NAME|PATH}
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source-path=SCRIPTDIR source=lib/skill-signals-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/skill-signals-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/skill-signals-more-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/skill-signals-more-lib.sh"
SKILLS_DIR="${SCRIPT_DIR}/../skills"

# Derive the skill directory from a name or a path.
arg=${arg%/}                          # drop any trailing slash
[[ "$arg" == *.md ]] && arg=${arg%/*} # drop a trailing /SKILL.md filename
SKILL=${arg##*/}                      # remaining basename is the skill name
SKILL_DIR="${SKILLS_DIR}/$SKILL"
SKILL_MD="$SKILL_DIR/SKILL.md"

if [[ ! -f "$SKILL_MD" ]]; then
    echo "ERROR=SKILL.md not found for '$SKILL' at $SKILL_MD" >&2
    exit 1
fi

echo "SKILL=$SKILL"

# --- Split frontmatter from body -------------------------------------------
# Frontmatter is the block between the first two lines that are exactly '---'.
fm_end=$(awk 'NR>1 && /^---[[:space:]]*$/ {print NR; exit}' "$SKILL_MD")
if [[ -n "${fm_end:-}" ]]; then
    frontmatter=$(sed -n "1,${fm_end}p" "$SKILL_MD")
    body=$(sed -n "$((fm_end + 1)),\$p" "$SKILL_MD")
    echo "FRONTMATTER_PRESENT=yes"
else
    frontmatter=""
    body=$(cat "$SKILL_MD")
    echo "FRONTMATTER_PRESENT=no"
fi

# Body with fenced code blocks removed, to cut false positives in prose checks.
body_nocode=$(printf '%s\n' "$body" | awk '/^```/{f=!f; next} !f')

# --- Structure -------------------------------------------------------------
name_field=$(printf '%s\n' "$frontmatter" | sed -n 's/^name:[[:space:]]*//p' | head -1)
echo "NAME_FIELD=${name_field:-}"
if [[ "$name_field" == "$SKILL" ]]; then
    echo "NAME_MATCHES_DIR=yes"
else
    echo "NAME_MATCHES_DIR=no"
fi

# Capture the full description value, joining folded (indented) continuation lines.
desc=$(printf '%s\n' "$frontmatter" | awk '
    /^description:/ { line=$0; sub(/^description:[[:space:]]*/, "", line); val=line; grab=1; next }
    grab==1 && /^[[:space:]]/ { t=$0; sub(/^[[:space:]]+/, "", t); val=val " " t; next }
    grab==1 { grab=2 }
    END { print val }')
if [[ -n "$desc" ]]; then
    echo "DESCRIPTION_PRESENT=yes"
else
    echo "DESCRIPTION_PRESENT=no"
fi

# Bundled resources present but not mentioned by basename anywhere in SKILL.md.
unref=""
for d in references scripts assets; do
    [[ -d "$SKILL_DIR/$d" ]] || continue
    while IFS= read -r f; do
        base=$(basename "$f")
        base_re=${base//./\\.} # dots are literal, not any-char
        if ! grep -qE "(^|[^[:alnum:]_-])$base_re" "$SKILL_MD"; then
            unref="$unref $d/$base"
        fi
    done < <(find "$SKILL_DIR/$d" -type f)
done
echo "UNREFERENCED_RESOURCES=${unref# }"

# --- Description (SDO) -----------------------------------------------------
echo "DESC_CHARS=${#desc}"
if [[ "$desc" == "This skill should be used when"* ]]; then
    echo "DESC_THIRD_PERSON=yes"
else
    echo "DESC_THIRD_PERSON=no"
fi
nuance=$(printf '%s' "$desc" | grep -ciE "do not|don't|unless|except when" || true)
echo "DESC_NUANCE_HITS=$nuance"
trigger_density=$(printf '%s' "$desc" | grep -ciE "This skill should be used when|when the user |when asked to" || true)
echo "DESCRIPTION_TRIGGER_DENSITY=$trigger_density"

# --- Body style ------------------------------------------------------------
second_person=$(printf '%s\n' "$body_nocode" | grep -ciE '\byou (should|must|can|will|need|have to)\b' || true)
echo "SECOND_PERSON_HITS=$second_person"

# --- Body content ----------------------------------------------------------
body_words=$(printf '%s' "$body_nocode" | wc -w | tr -d ' ')
echo "BODY_WORDS=$body_words"

step_labels=$(printf '%s\n' "$body" | grep -oiE 'step [0-9]+[a-z.]*' | grep -oiE '[0-9]+[a-z.]*' | paste -sd, - || true)
echo "STEP_LABELS=${step_labels:-}"
if printf '%s\n' "$body" | grep -qiE 'step [0-9]+([a-z]|\.[0-9])'; then
    echo "STEP_SEQUENCE_OK=no"
else
    echo "STEP_SEQUENCE_OK=yes"
fi

max_table=$(printf '%s\n' "$body" | awk '
    /^[[:space:]]*\|/ {run++; if(run>max)max=run; next}
    {run=0}
    END{ if(max>2) print max-2; else print 0 }') # data rows, minus header + separator
echo "MAX_TABLE_ROWS=$max_table"

# Count and name sections over 300 words (heading text, comma-separated).
sections_over_data=$(printf '%s\n' "$body_nocode" | awk '
    function flush() {
        if (title != "" && w > 300) {
            c++
            # strip leading hashes and spaces from title for the name list
            t = title
            sub(/^#+[[:space:]]*/, "", t)
            gsub(/,/, ";", t) # keep names list comma-safe
            if (names != "") names = names ","
            names = names t
        }
    }
    /^#{1,6} /{ flush(); title=$0; w=0; next }
    { n=split($0,a," "); w+=n }
    END{ flush(); print c+0 "\t" names }')
sections_over=${sections_over_data%%$'\t'*}
sections_over_names=${sections_over_data#*$'\t'}
echo "SECTIONS_OVER_300_WORDS=$sections_over"
echo "SECTIONS_OVER_300_NAMES=${sections_over_names:-}"

# --- Body content: repeatable-process (scriptability) ----------------------
# Shell fenced blocks and the command lines inside them: prose that reruns
# identically each invocation is a candidate for scripts/ or a CLI call.
shell_stats=$(printf '%s\n' "$body" | awk '
    /^```/ {
        if(!f){ lang=tolower(substr($0,4)); f=1; if(lang ~ /^(bash|sh|shell|console|zsh)/){inblk=1; blocks++} }
        else { f=0; inblk=0 }
        next
    }
    { if(inblk && $0 ~ /[^[:space:]]/) lines++ }
    END{ print blocks+0, lines+0 }')
echo "SHELL_FENCE_BLOCKS=${shell_stats%% *}"
echo "SHELL_COMMAND_LINES=${shell_stats##* }"
tool_hits=$(printf '%s\n' "$body" | grep -oiwE 'git|grep|find|jq|yq|sed|awk|rg|fd|gh|curl|mkdir|xargs' | wc -l | tr -d ' ' || true)
echo "REPEATABLE_TOOL_HITS=$tool_hits"

emit_scriptability_run
emit_numbered_list_maxrun
emit_workflow_signals
emit_portability_signals
emit_plan_projection_signals
emit_scripts_without_tests
emit_tests_runner_signals

# --- Prose (vale) ----------------------------------------------------------
# vale-signals.sh belongs to the skill-review skill (the `meta` pack); this script is shared
# substrate (`core`). Reaching it by sibling path would reinstate the core -> meta edge B1
# removed, so it is resolved through `harness exec` and degrades when meta is not installed.
if command -v harness >/dev/null 2>&1 && harness exec --which vale-signals.sh >/dev/null 2>&1; then
    harness exec vale-signals.sh "$1"
else
    echo "VALE_AVAILABLE=no"
fi
