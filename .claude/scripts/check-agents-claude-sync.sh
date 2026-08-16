#!/usr/bin/env bash
# when: you edited CLAUDE.md or AGENTS.md and must confirm the two files still agree on the two
#   blocks that MUST match (the worktree→branch table and the hard-constraint markers) before
#   committing.
# usage: check-agents-claude-sync.sh [CLAUDE.md AGENTS.md]   (defaults to the repo-root pair)
# portability: any
# approved: yes
# AGENTS.md ↔ CLAUDE.md drift guard (Plan 3.6, Phase 3 / D2).
#
# CLAUDE.md is the canonical source for the project law that AGENTS.md reproduces
# for non-Claude tools. AGENTS.md intentionally keeps the full text (offline readers
# need it), so this guard does not compare the two files verbatim — their prose
# differs by design. Instead it checks the two blocks that MUST agree:
#
#   1. The worktree -> branch table. Both files carry the same five
#      `| .worktrees/<dir> | wt/<branch> |` rows. The guard extracts those rows from
#      each file, normalizes whitespace, sorts them, and fails if the two sets differ
#      (a row added, removed, or renamed in one file but not the other).
#
#   2. The hard-constraint markers. Each canonical constraint below must be present in
#      BOTH files. The guard fails if a marker appears in one file but not the other —
#      i.e. a constraint was added to or dropped from CLAUDE.md without the matching
#      change in AGENTS.md. Wording is deliberately NOT compared (the two files phrase
#      the same constraint differently); only presence/absence per file is.
#
# Usage:  check-agents-claude-sync.sh [CLAUDE.md] [AGENTS.md]
#   With no arguments, resolves both files at the repo (worktree) root.
#   With arguments, the first is the canonical file, the second the reproduction.
#
# Exit status: 0 if the table rows match and every marker agrees across both files;
# 1 on any divergence or a usage/lookup error.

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
# shellcheck source-path=SCRIPTDIR source=lib/check-agents-claude-sync-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/check-agents-claude-sync-lib.sh"

repo_root() {
    git rev-parse --show-toplevel
}

# Extract the worktree -> branch table rows from a file, normalized: keep only
# `| .worktrees/... | wt/... |` rows, collapse inner whitespace, then sort. The
# trailing '|| true' keeps a no-match grep from aborting under `set -o pipefail`.
extract_worktree_rows() {
    local file="$1"
    # SC2016: the backticks in the grep/sed patterns are literal Markdown code-span
    # delimiters, not a command substitution — single quotes are intentional.
    # shellcheck disable=SC2016
    {
        grep -E '^\|[[:space:]]*`?\.worktrees/[^|]+\|[[:space:]]*`?wt/[^|]+\|' "$file" |
            sed -E 's/`//g; s/[[:space:]]+/ /g; s/^ //; s/ $//'
    } | sort || true
}

# SELF-CHECK: when a new HARD-rule is added to CLAUDE.md, add a corresponding marker
# string below — the bats test in tests/check-agents-claude-sync.bats will fail at
# commit time if any marker here is absent from the real CLAUDE.md.
# The canonical hard-constraint markers. Each is an extended-regex fragment that must
# match somewhere in BOTH files. Keep these anchored to stable, verbatim phrasing that
# both files already share, decoration-free — do NOT anchor to text either file wraps
# in backticks or paraphrases differently (e.g. the Package.swift-approval constraint
# is keyed on "require explicit user approval", since AGENTS.md decorates the leading
# `Package.swift` in backticks and CLAUDE.md does not).
constraint_markers() {
    cat <<'MARKERS'
ZERO WARNINGS IS MANDATORY
require explicit user approval
git rev-parse --show-toplevel
wt/vision
Scripting-language policy
MARKERS
}

main() {
    local claude agents root
    if [ $# -ge 2 ]; then
        claude="$1"
        agents="$2"
    elif [ $# -eq 0 ]; then
        root="$(repo_root)"
        claude="$root/CLAUDE.md"
        agents="$root/AGENTS.md"
    else
        echo "usage: check-agents-claude-sync.sh [CLAUDE.md AGENTS.md]" >&2
        return 1
    fi

    local f
    for f in "$claude" "$agents"; do
        if [ ! -f "$f" ]; then
            echo "check-agents-claude-sync: not a file: $f" >&2
            return 1
        fi
    done

    local diverged=0
    check_worktree_table "$claude" "$agents" || diverged=1
    check_constraint_markers "$claude" "$agents" || diverged=1

    if [ "$diverged" -ne 0 ]; then
        echo "check-agents-claude-sync: AGENTS.md and CLAUDE.md have drifted" >&2
        return 1
    fi
    echo "check-agents-claude-sync: AGENTS.md and CLAUDE.md are in sync"
    return 0
}

main "$@"
