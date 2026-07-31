#!/opt/homebrew/bin/bash
# when: wiki-ingest (or a fixture) needs a pure forest destination for a new source
# usage: wiki-forest-classify.sh [--text TEXT] [--namespace NS] [--tags TAGS]
#        wiki-forest-classify.sh --help
# approved: yes
#
# Pure decision function (no network, no wiki I/O). Prints one of:
#   TypeTheory | Tooling | Brain | IKP | REVIEW
# on stdout and exits 0. Exit 2 on usage error.
#
# Classification matrix source: docs/specs/wiki-federation-page-map.md
# section "Routing rules applied" + keyword extras in
# docs/specs/2026-07-31-forest-ingest-contracts.md.
set -euo pipefail

usage() {
    cat <<'EOF'
usage: wiki-forest-classify.sh [--text TEXT] [--namespace NS] [--tags TAGS]

Pure forest destination classifier for new sources.
Prints TypeTheory|Tooling|Brain|IKP|REVIEW and exits 0.
EOF
}

TEXT=""
NAMESPACE=""
TAGS=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --text)
            TEXT="${2:-}"
            shift 2
            ;;
        --namespace)
            NAMESPACE="${2:-}"
            shift 2
            ;;
        --tags)
            TAGS="${2:-}"
            shift 2
            ;;
        -h | --help)
            usage
            exit 0
            ;;
        *)
            echo "Error: unknown argument '$1'" >&2
            usage >&2
            exit 2
            ;;
    esac
done

# Normalize: lowercase combined haystack for keyword match.
# Namespace keeps a separate path-style form for prefix rules.
ns_raw="${NAMESPACE// /}"
ns_raw="${ns_raw#/}"
ns_lower="$(printf '%s' "$ns_raw" | tr '[:upper:]' '[:lower:]')"
# Strip trailing slash for comparisons
ns_lower="${ns_lower%/}"

haystack="$(printf '%s\n%s\n%s' "$TEXT" "$TAGS" "$NAMESPACE" | tr '[:upper:]' '[:lower:]')"

# Empty input → REVIEW (human must supply concern).
if [[ -z "${TEXT//[[:space:]]/}" && -z "${TAGS//[[:space:]]/}" && -z "${ns_lower}" ]]; then
    echo "REVIEW"
    exit 0
fi

# --- Keyword tables (substring match on haystack) ---
# Order of evaluation after namespace hard rules: conflict → REVIEW; else score.

has_ikp=0
has_tooling=0
has_brain=0
has_theory=0

# IKP / project-specific design-impl
ikp_patterns=(
    'inductivekeypath'
    'inductive-keypath'
    'inductive keypath'
    'inductivecasepath'
    'inductive case path'
    '#inductive'
    '@gadt'
    '@prism'
    '@lens'
    '@traversal'
    'gadt implementation'
    'ikp design'
    'ikp impl'
    'package.swift'
    'sources/inductive'
)

# Tooling / agent harness / skills
tooling_patterns=(
    'claude code'
    'claude-code'
    'dspy'
    'langgraph'
    'skill-self-play'
    'skill self play'
    'verification loop'
    'context engineering'
    'agent harness'
    'agent loop'
    'workflow route'
    'tool call'
    'harness file'
    '.claude/skills'
    'skill set'
    'skill-review'
    'plan-implement'
)

# Brain / hub / people
brain_patterns=(
    'people/'
    'biography'
    'cross-cutting people'
    'forest hub'
    'wiki-forest registry'
    'forest index'
)

# Type theory / optics theory (broad subject)
theory_patterns=(
    'type theory'
    'homotopy'
    'hott'
    'yoneda'
    'profunctor optic'
    'profunctor optics'
    'linear type'
    'linear types'
    'ownership manifesto'
    'existential type'
    'parameter pack'
    'finally tagless'
    'category theory'
    'gadt reformulation'
)

match_patterns() {
    # $@ = pattern list; uses outer $haystack
    local p
    for p in "$@"; do
        if [[ "$haystack" == *"$p"* ]]; then
            return 0
        fi
    done
    return 1
}

if match_patterns "${ikp_patterns[@]}"; then has_ikp=1; fi
if match_patterns "${tooling_patterns[@]}"; then has_tooling=1; fi
if match_patterns "${brain_patterns[@]}"; then has_brain=1; fi
if match_patterns "${theory_patterns[@]}"; then has_theory=1; fi

# Explicit review markers in tags/text
if [[ "$haystack" == *'⚠ review'* || "$haystack" == *'needs review'* || "$haystack" == *'#review'* ]]; then
    echo "REVIEW"
    exit 0
fi

# --- Namespace hard rules (page-map "Routing rules applied") ---
# Take first path segment when NS looks like TypeTheory/Foo
ns_top="${ns_lower%%/*}"

case "$ns_top" in
    typetheory)
        echo "TypeTheory"
        exit 0
        ;;
    tooling)
        echo "Tooling"
        exit 0
        ;;
    people)
        echo "Brain"
        exit 0
        ;;
    optics)
        # Optics → TypeTheory unless IKP design/impl signals
        if [[ "$has_ikp" -eq 1 ]]; then
            if [[ "$has_tooling" -eq 1 || "$has_theory" -eq 1 ]]; then
                echo "REVIEW"
                exit 0
            fi
            echo "IKP"
            exit 0
        fi
        echo "TypeTheory"
        exit 0
        ;;
    content | reference | learning)
        # split by concern — fall through to keyword scoring
        ;;
    brain)
        echo "Brain"
        exit 0
        ;;
    ikp)
        echo "IKP"
        exit 0
        ;;
    "")
        ;;
    *)
        # Unknown namespace: keyword scoring only
        ;;
esac

# --- Keyword scoring / conflicts ---
# Strong multi-destination → REVIEW
score=$((has_ikp + has_tooling + has_brain))
if [[ "$score" -ge 2 ]]; then
    echo "REVIEW"
    exit 0
fi

if [[ "$has_ikp" -eq 1 ]]; then
    echo "IKP"
    exit 0
fi
if [[ "$has_tooling" -eq 1 ]]; then
    echo "Tooling"
    exit 0
fi
if [[ "$has_brain" -eq 1 ]]; then
    echo "Brain"
    exit 0
fi
if [[ "$has_theory" -eq 1 ]]; then
    echo "TypeTheory"
    exit 0
fi

# Content/Reference/Learning with no keyword hit → TypeTheory (page-map default)
case "$ns_top" in
    content | reference | learning)
        echo "TypeTheory"
        exit 0
        ;;
esac

# Free text with no signals → REVIEW (do not guess)
echo "REVIEW"
exit 0
