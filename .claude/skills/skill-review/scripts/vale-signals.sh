#!/opt/homebrew/bin/bash
# Emit VALE_* signals for one skill as KEY=VALUE lines.
# Accepts a bare skill name or a path to the skill directory or its SKILL.md.
# Degrades gracefully to VALE_AVAILABLE=no when vale or jq is absent.
# Called by skill-signals.sh; can also be invoked independently.
set -euo pipefail

arg=${1:?Usage: vale-signals.sh SKILL_NAME|PATH}
REPO=$(git rev-parse --show-toplevel)

# Derive the skill directory from a name or a path.
arg=${arg%/}
[[ "$arg" == *.md ]] && arg=${arg%/*}
SKILL=${arg##*/}
SKILL_DIR="$REPO/.claude/skills/$SKILL"
SKILL_MD="$SKILL_DIR/SKILL.md"

if [[ ! -f "$SKILL_MD" ]]; then
    echo "ERROR=SKILL.md not found for '$SKILL' at $SKILL_MD" >&2
    exit 1
fi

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
