#!/opt/homebrew/bin/bash
# when: before running /skill-review to supply objective, deterministic signals to the
#   review workflow; also run directly to inspect a skill's signal values.
# usage: skill-signals.sh <skill-name-or-path>
#   skill-name-or-path — bare skill name (e.g. plan-review), a path to the skill dir,
#                        or a path to the SKILL.md file
# approved: yes
# Emit deterministic skill-review signals for one skill as KEY=VALUE lines.
# The enforceable rule families in references/criteria.md consume these objective facts;
# an agent applies the thresholds and judges only the ambiguous residue. This is the
# script-review pattern (objective gate, then LLM pass) applied to skill review itself.
# Not the four quality dimensions (discoverability / usability / token efficiency /
# improvability) — those are authoring trade-offs in skill-creator, not signal keys.
#
# Argument: a bare skill name or a path to the skill directory or its SKILL.md.
set -euo pipefail

arg=${1:?Usage: skill-signals.sh SKILL_NAME|PATH}
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS_DIR="${SCRIPT_DIR}/../.."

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

# --- Scriptability run (dual of graphy-ness) -------------------------------
# The un-extracted-mechanism signal: the length of the longest maximal
# contiguous run of numbered step-sections that are RAW pure mechanism — a
# `step1→step2→step3` flow of deterministic CLI/git the agent re-executes one
# command at a time — with the three disqualifiers subtracted (extract-recipe.md).
#
# Distinct from the raw counts above: a step already collapsed to a lone
# `bash .../scripts/*.sh` invocation is NOT raw mechanism — it breaks the run,
# so an already-extracted skill (git-commit, gh-pr-merge) reports 0. A section
# that references an MCP tool, weighs a judgment, or gates on user consent is
# subtracted, splitting the run at its boundary.
scriptability_run=$(printf '%s\n' "$body" | awk '
    function flush() {
        if (raw_cmds >= 2 && !disq) run++; else { if (run > best) best = run; run = 0 }
    }
    # A numbered step heading (### 1. / ## Step 1 / #### 3.5) starts a section.
    /^#{2,6} +([0-9]|Step [0-9])/ { flush(); insec = 1; raw_cmds = 0; disq = 0; incode = 0; next }
    /^#{1,6} /                    { flush(); insec = 0; next }   # any other heading ends the run
    insec != 1 { next }
    # Disqualifiers: MCP tool, interleaved judgment, or user-consent gate.
    /BuildProject|RunAllTests|XcodeRefresh|RunSomeTests|RunProject/ { disq = 1 }
    /[Ww]eigh|[Jj]udg|[Ii]nterpret|[Dd]ecide whether|[Aa]ssess|consent|[Pp]ause (for|before)|[Cc]onfirm(ation)? (with|before)|[Aa]sk the user/ { disq = 1 }
    /^```/ { incode = !incode; next }
    incode != 1 { next }
    # A state-mutating VCS/remote action (commit, push, tag, merge, create) is
    # the action/consent layer extract-recipe.md keeps in the skill, never a
    # derivation to extract — its presence disqualifies the section.
    /^[[:space:]]*git[[:space:]]+(add|commit|push|tag|merge|checkout|reset|rebase|fetch|pull|cherry-pick)([[:space:]]|$)/ { disq = 1; next }
    /^[[:space:]]*gh[[:space:]]+(pr|release|repo)[[:space:]]+(merge|create|edit|close|delete)([[:space:]]|$)/ { disq = 1; next }
    # A raw mechanism command line is a deterministic QUERY/derivation (parse,
    # filter, transform, read-only lookup) that is NOT merely a script call.
    /\.claude\/scripts\/|scripts\/[A-Za-z0-9_-]+\.sh|run-tests\.sh/ { next }   # script call, not raw
    /^[[:space:]]*(grep|find|jq|yq|sed|awk|rg|fd|markdownlint-cli2|vale|shellcheck|shfmt|mkdir|xargs)([[:space:]]|$)/ { raw_cmds++ }
    /^[[:space:]]*git[[:space:]]+(rev-parse|log|ls-remote|show|diff|status|describe|branch|tag[[:space:]]+--list)([[:space:]]|$)/ { raw_cmds++ }
    /^[[:space:]]*gh[[:space:]]+(pr|api|release)[[:space:]]+(view|list)([[:space:]]|$)/ { raw_cmds++ }
    /\|[[:space:]]*(jq|grep|sed|awk|yq)([[:space:]]|$)/ { raw_cmds++ }
    END { flush(); if (run > best) best = run; print best + 0 }')
echo "SCRIPTABILITY_RUN=$scriptability_run"

# --- Numbered-list run -------------------------------------------------------
# Counts the maximum number of ordered-list items (lines starting ^[0-9]+\. )
# in any single section between headings, outside code fences.
# Scans both the SKILL.md body and top-level references/ files so that moving
# an execution protocol into references/ does not evade the signal.
# Three or more items in one section is the first-class complexity smell:
# inspect for workflow-promote (agent steps) or script-extract (CLI steps).
_nlist_awk='
    /^#{1,6} / { if (count > best) best = count; count = 0; incode = 0; next }
    /^```/     { incode = !incode; next }
    incode     { next }
    /^[0-9]+\. / { count++ }
    END        { if (count > best) best = count; print best + 0 }'
_nlist_body=$(printf '%s\n' "$body" | awk "$_nlist_awk")
_nlist_refs=0
if [[ -d "$SKILL_DIR/references" ]]; then
    while IFS= read -r ref_file; do
        n=$(awk "$_nlist_awk" "$ref_file")
        [[ "$n" -gt "$_nlist_refs" ]] && _nlist_refs=$n
    done < <(find "$SKILL_DIR/references" -maxdepth 1 -type f -name '*.md')
fi
numbered_list_maxrun=$((_nlist_body > _nlist_refs ? _nlist_body : _nlist_refs))
echo "NUMBERED_LIST_MAXRUN=$numbered_list_maxrun"

# --- Workflow shape (graphy-ness) ------------------------------------------
agent_hits=$(printf '%s\n' "$body" | grep -ciE 'agent tool|dispatch|sub-?agent|fresh-context agent' || true)
echo "AGENT_DISPATCH_HITS=$agent_hits"
loop_hits=$(printf '%s\n' "$body" | grep -ciE 'for each|for every|loop over|repeat until|until nothing|until no new' || true)
echo "LOOP_LANGUAGE_HITS=$loop_hits"
fanout_refs=$(printf '%s\n' "$body" | grep -oE 'parallel-agents|for-each' | sort -u | paste -sd, - || true)
echo "FANOUT_HELPER_REFS=${fanout_refs:-}"
# Deterministic-task hints in agent/workflow dispatch context (LLM-as-script signal).
# Count body lines with deterministic patterns and no offsetting judgment language.
_det_pat='check if|count the|count how|list all|list the|verify that|verify whether|output the|find all|compare .* to|report if|return yes.no|return true.false|\bmatches\b|\bdoes not match\b|\bequals\b|is empty|is non-empty'
_judge_pat='weigh|assess|decide whether|interpret|evaluate|review for quality|determine which|choose between'
_n_det=$(printf '%s\n' "$body_nocode" | grep -ciE "$_det_pat" || true)
_n_both=$(printf '%s\n' "$body_nocode" | grep -iE "$_det_pat" | grep -ciE "$_judge_pat" || true)
echo "AGENT_DETERMINISM_HINTS=$((_n_det - _n_both))"

# --- Complexity (decomposition and promotion cues) -------------------------
# High section/branch/resource counts flag a skill doing too much (a decomposition
# candidate); invocation fan-out with the graphy-ness signals above flags promotion.
section_count=$(printf '%s\n' "$body" | grep -cE '^## ' || true)
echo "SECTION_COUNT=$section_count"
max_depth=$(printf '%s\n' "$body" | awk '/^#{1,6} /{ n=index($0," ")-1; if(n>m)m=n } END{ print m+0 }')
echo "MAX_HEADING_DEPTH=$max_depth"
branch_count=$(printf '%s\n' "$body_nocode" | grep -ciE '\b(if|when|unless|otherwise|depending on|either|whether)\b' || true)
echo "PROSE_BRANCH_COUNT=$branch_count"
resource_count=0
for d in references scripts assets; do
    [[ -d "$SKILL_DIR/$d" ]] || continue
    n=$(find "$SKILL_DIR/$d" -type f | wc -l | tr -d ' ')
    resource_count=$((resource_count + n))
done
echo "RESOURCE_COUNT=$resource_count"
# Capture edges first so the trailing `|| true` guards only the grep-no-match,
# not a find-edges.sh failure.
edges=$(/opt/homebrew/bin/bash "${SCRIPT_DIR}/../../skill-graph/scripts/find-edges.sh" 2>/dev/null) || edges=""
fanout=$(printf '%s\n' "$edges" | grep "^${SKILL} --> " | sort -u | wc -l | tr -d ' ' || true)
echo "INVOCATION_FANOUT=$fanout"

# --- Portability signals ---------------------------------------------------
# PORTABILITY_SELF_TOPLEVEL_REFS: count of lines in skill sources that use
# $(git rev-parse --show-toplevel)/.claude/skills or /.claude/scripts
# (own-resource anti-pattern — Bucket 1/2 violation).
# Counts both direct-substitution and variable-indirected forms.
portability_toplevel=0
_scan_sources=("$SKILL_MD")
if [[ -d "$SKILL_DIR/scripts" ]]; then
    while IFS= read -r -d '' _f; do
        _scan_sources+=("$_f")
    done < <(find "$SKILL_DIR/scripts" -type f -name '*.sh' -print0 2>/dev/null || true)
fi
for _src in "${_scan_sources[@]}"; do
    [[ -f "$_src" ]] || continue
    # Direct substitution form — exclude comment lines (# prefix).
    _n=$(grep -E '\$\(git rev-parse --show-toplevel\)/\.claude/(skills|scripts)' "$_src" 2>/dev/null |
        grep -vcE '^[[:space:]]*#' || true)
    portability_toplevel=$((portability_toplevel + _n))
    # Variable-indirected form: detect var=git rev-parse on non-comment lines, then
    # $VAR/.claude/(skills|scripts) on non-comment lines.
    while IFS= read -r _vn; do
        [[ -z "$_vn" ]] && continue
        _n=$(grep -E '(\$\{'"$_vn"'\}|\$'"$_vn"')/\.claude/(skills|scripts)' "$_src" 2>/dev/null |
            grep -vcE '^[[:space:]]*#' || true)
        portability_toplevel=$((portability_toplevel + _n))
    done < <(grep -vE '^[[:space:]]*#' "$_src" 2>/dev/null |
        sed -n 's/^[[:space:]]*\([A-Za-z_][A-Za-z0-9_]*\)=.*(git rev-parse --show-toplevel).*/\1/p' || true)
done
echo "PORTABILITY_SELF_TOPLEVEL_REFS=$portability_toplevel"

# PORTABILITY_SKILLDIR_IN_SCRIPT: count of non-comment lines in bundled .sh files that
# reference ${CLAUDE_SKILL_DIR} (a harness-side substitution not in the script env).
# Comment lines (starting with #) are excluded: they may document the anti-pattern
# without using it as an actual variable expansion.
portability_skilldir=0
if [[ -d "$SKILL_DIR/scripts" ]]; then
    while IFS= read -r -d '' _f; do
        [[ -f "$_f" ]] || continue
        _n=$(grep -E '\$\{CLAUDE_SKILL_DIR\}' "$_f" 2>/dev/null |
            grep -vcE '^[[:space:]]*#' || true)
        portability_skilldir=$((portability_skilldir + _n))
    done < <(find "$SKILL_DIR/scripts" -type f -name '*.sh' -print0 2>/dev/null || true)
fi
echo "PORTABILITY_SKILLDIR_IN_SCRIPT=$portability_skilldir"

# --- Plan-projection sync signals -------------------------------------------
# A skill whose body both directs a DIRECT write to plans/*.md / plans/INDEX.md
# (Edit/Write/MultiEdit tool language, "hand-edit", or a raw shell redirect
# into the path) and calls the projection regenerator (plan-project.sh /
# plan-index.sh index mode) without an interposed git-bug sync call
# (plan-reimport.sh / plan-import.sh) reproduces the plan-projection race
# (bug 0e2d247 fix #5): the regenerator overwrites whatever the direct write
# just staged, or vice versa, because nothing pushed the edit into git-bug
# first. These three raw counts are combined by the rule
# (references/rules/plan-projection-sync.md); a direct-write line negated by
# "do not" / "never" / "must not" (a skill correctly forbidding the
# anti-pattern) is excluded so it isn't flagged for describing it.
plan_direct_write=$(printf '%s\n' "$body" |
    grep -viE '^[[:space:]]*#' |
    grep -iE 'plans/(INDEX\.md|[A-Za-z0-9_-]+\.md)' |
    grep -iE '\bEdit\b|\bWrite\b|\bMultiEdit\b|hand-edit|hand-edited|>[[:space:]]*"?\$?\{?[A-Za-z_]*\}?/?"?plans/' |
    grep -vciE 'do not|never|must not|refus|forbid' || true)
echo "PLAN_PROJECTION_DIRECT_WRITE_HITS=${plan_direct_write:-0}"

plan_regen=$(printf '%s\n' "$body" |
    grep -viE '^[[:space:]]*#' |
    grep -ciE 'plan-project\.sh|plan-index\.sh[[:space:]]+index\b' || true)
echo "PLAN_PROJECTION_REGEN_HITS=${plan_regen:-0}"

plan_sync=$(printf '%s\n' "$body" |
    grep -viE '^[[:space:]]*#' |
    grep -ciE 'plan-reimport\.sh|plan-import\.sh' || true)
echo "PLAN_PROJECTION_SYNC_HITS=${plan_sync:-0}"

# --- Test coverage ---------------------------------------------------------
# SCRIPTS_WITHOUT_TESTS: count scripts/*.sh with no matching .bats under tests/.
# A script is considered covered when its basename (minus .sh) appears in at
# least one .bats filename under tests/ (direct filename substring match).
scripts_without_tests=0
if [[ -d "$SKILL_DIR/scripts" ]]; then
    while IFS= read -r sh_file; do
        base=$(basename "$sh_file" .sh)
        # Check if any .bats file under tests/ contains the base name.
        covered=0
        if [[ -d "$SKILL_DIR/tests" ]]; then
            while IFS= read -r bats_file; do
                bats_base=$(basename "$bats_file")
                if [[ "$bats_base" == *"$base"* ]]; then
                    covered=1
                    break
                fi
            done < <(find "$SKILL_DIR/tests" -name '*.bats' 2>/dev/null || true)
        fi
        if [[ $covered -eq 0 ]]; then
            scripts_without_tests=$((scripts_without_tests + 1))
        fi
    done < <(find "$SKILL_DIR/scripts" -maxdepth 1 -name '*.sh' 2>/dev/null || true)
fi
echo "SCRIPTS_WITHOUT_TESTS=$scripts_without_tests"

# TESTS_RUNNER_EXISTS: 1 if tests/run-tests.sh exists, 0 otherwise.
if [[ -f "$SKILL_DIR/tests/run-tests.sh" ]]; then
    echo "TESTS_RUNNER_EXISTS=1"
else
    echo "TESTS_RUNNER_EXISTS=0"
fi

# TESTS_PASS: run the suite (timeout 180s) and emit 1 on exit 0, 0 on failure.
# Emit — (dash) when no runner exists.
# 180s budget: skill-signals.bats runs Vale + real skills that each take 20-50s.
if [[ -f "$SKILL_DIR/tests/run-tests.sh" ]]; then
    if timeout 180 /opt/homebrew/bin/bash "$SKILL_DIR/tests/run-tests.sh" >/dev/null 2>&1; then
        echo "TESTS_PASS=1"
    else
        echo "TESTS_PASS=0"
    fi
else
    echo "TESTS_PASS=—"
fi

# --- Prose (vale) ----------------------------------------------------------
/opt/homebrew/bin/bash "${SCRIPT_DIR}/vale-signals.sh" "$1"
