#!/opt/homebrew/bin/bash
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
REPO=$(git rev-parse --show-toplevel)

# Derive the skill directory from a name or a path.
arg=${arg%/}                          # drop any trailing slash
[[ "$arg" == *.md ]] && arg=${arg%/*} # drop a trailing /SKILL.md filename
SKILL=${arg##*/}                      # remaining basename is the skill name
SKILL_DIR="$REPO/.claude/skills/$SKILL"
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

# --- Workflow shape (graphy-ness) ------------------------------------------
agent_hits=$(printf '%s\n' "$body" | grep -ciE 'agent tool|dispatch|sub-?agent|fresh-context agent' || true)
echo "AGENT_DISPATCH_HITS=$agent_hits"
loop_hits=$(printf '%s\n' "$body" | grep -ciE 'for each|for every|loop over|repeat until|until nothing|until no new' || true)
echo "LOOP_LANGUAGE_HITS=$loop_hits"
fanout_refs=$(printf '%s\n' "$body" | grep -oE 'parallel-agents|for-each' | sort -u | paste -sd, - || true)
echo "FANOUT_HELPER_REFS=${fanout_refs:-}"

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
edges=$(/opt/homebrew/bin/bash "$REPO/.claude/skills/skill-graph/scripts/find-edges.sh" 2>/dev/null) || edges=""
fanout=$(printf '%s\n' "$edges" | grep "^${SKILL} --> " | sort -u | wc -l | tr -d ' ' || true)
echo "INVOCATION_FANOUT=$fanout"

# --- Prose (vale) ----------------------------------------------------------
# Run the project's vale style over the skill's SKILL.md and references. Vale's
# InductiveKeyPath.Imperative rule is the authoritative body-style check; the rest
# feed body content and prose correctness. Degrades to VALE_AVAILABLE=no when the
# tools are absent, mirroring how git-commit treats vale as optional.
if command -v vale >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    # vale resolves its config and styles relative to cwd, so pass repo-relative
    # paths and run it from the repo root (absolute paths make vale skip the files).
    md_files=("${SKILL_MD#"$REPO"/}")
    if [[ -d "$SKILL_DIR/references" ]]; then
        while IFS= read -r f; do md_files+=("${f#"$REPO"/}"); done < <(find "$SKILL_DIR/references" -name '*.md' -type f)
    fi
    vjson=$(cd "$REPO" && vale --output=JSON "${md_files[@]}" 2>/dev/null || true)
    [[ -n "$vjson" ]] || vjson='[]' # empty stdin makes jq emit nothing, not 0
    vale_sev() { printf '%s' "$vjson" | jq --arg s "$1" '[.[][] | select(.Severity==$s)] | length' 2>/dev/null || echo 0; }
    vale_chk() { printf '%s' "$vjson" | jq --arg c "$1" '[.[][] | select(.Check==$c)] | length' 2>/dev/null || echo 0; }
    echo "VALE_AVAILABLE=yes"
    ve=$(vale_sev error)
    vw=$(vale_sev warning)
    echo "VALE_ERRORS=$ve"
    echo "VALE_WARNINGS=$vw"
    echo "VALE_SUGGESTIONS=$(vale_sev suggestion)"
    echo "VALE_IMPERATIVE=$(vale_chk InductiveKeyPath.Imperative)"
    echo "VALE_FILLER=$(vale_chk InductiveKeyPath.Filler)"
    echo "VALE_LEADINS=$(vale_chk InductiveKeyPath.LeadIns)"
    echo "VALE_AMBIGUOUSREFS=$(vale_chk InductiveKeyPath.AmbiguousRefs)"
    echo "VALE_TERMINOLOGY=$(vale_chk InductiveKeyPath.Terminology)"
    # When errors or warnings are non-zero, emit path:line:check:message detail lines
    # so agents need not re-run vale (P1). Cap at 20 lines.
    if [[ "${ve:-0}" -gt 0 || "${vw:-0}" -gt 0 ]]; then
        printf '%s' "$vjson" | jq -r '
            to_entries[]
            | .key as $path
            | .value[]
            | select(.Severity=="error" or .Severity=="warning")
            | "\($path):\(.Line):\(.Check):\(.Message)"
        ' 2>/dev/null | head -20 | while IFS= read -r detail; do
            echo "VALE_DETAIL=$detail"
        done
    fi
else
    echo "VALE_AVAILABLE=no"
fi
