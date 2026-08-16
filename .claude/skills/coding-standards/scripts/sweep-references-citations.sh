#!/usr/bin/env bash
# Plan 2026-07-30-coding-standards-split · Phase 12 — repo-wide citation sweep.
#
# Rewrites every citation of an old flat `references/NN-*.md` coding-standards path
# to its new per-format subtree path (D6). Only the path token is rewritten;
# surrounding wording (and internal §NN.x section anchors, which the moved files
# kept verbatim) is preserved. No redirect stubs.
#
# Scope: every tracked *.md, *.sh, *.bats, and *.js file (criterion 6 is a repo-wide
# grep, so comment citations in scripts/tests/workflows are swept too) EXCEPT the files
# that legitimately name the old paths as the specification of the sweep itself, not as
# live pointers a reader would follow:
#   - plans/2026-07-30-coding-standards-split.md  (this plan's own Consumes/Produces
#     spec + the map-building step)
#   - docs/specs/2026-07-29-coding-standards-split-design.md  (uses only the generic
#     `references/NN-*.md` placeholder, no concrete path)
# and this script itself (its old→new table names old paths by design).
#
# The old→new map is ordered most-specific-first so a longer path (e.g. a nested
# macro file) is matched before its shorter prefix. Every rule is anchored to the
# literal `references/` prefix, which is exactly what design-doc criterion 6 polices.
#
# Usage:  sweep-references-citations.sh [--dry-run]
# Exit status: 0 on success; non-zero on a usage error.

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
# shellcheck source-path=SCRIPTDIR source=lib/sweep-references-citations-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/sweep-references-citations-lib.sh"

repo_root() {
    git rev-parse --show-toplevel
}

# Old→new path-token pairs, TAB-separated, most-specific first. Each token is the
# text that follows the literal `references/` prefix.
map_pairs() {
    cat <<'PAIRS'
09-Testing/02-MacroTesting/10-Recording.md	swift/testing/02-MacroTesting/10-Recording.md
09-Testing/02-MacroTesting.md	swift/testing/02-MacroTesting.md
09-Testing/01-General.md	swift/testing/01-General.md
04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/	swift/macros/03-SwiftSyntaxCodeGeneration/
04-MacroDevelopment/02-SwiftSyntaxCodeGeneration.md	swift/macros/03-SwiftSyntaxCodeGeneration.md
04-MacroDevelopment/02b-SwiftSyntaxBestPractices.md	swift/macros/04-SwiftSyntaxBestPractices.md
04-MacroDevelopment/01-MacroBasics.md	swift/macros/02-MacroBasics.md
04-MacroDevelopment/03-FormattingStandards.md	swift/macros/05-FormattingStandards.md
04-MacroDevelopment/04-InliningStandards.md	swift/macros/06-InliningStandards.md
04-MacroDevelopment/05-MacroLimitations.md	swift/macros/07-MacroLimitations.md
04-MacroDevelopment/06-FunctionParameterFormatting.md	swift/macros/08-FunctionParameterFormatting.md
04-MacroDevelopment/	swift/macros/
04-MacroDevelopment.md	swift/macros/01-Overview.md
03-EmbeddedSwift/01-TypeRestrictions.md	swift/embedded/02-TypeRestrictions.md
03-EmbeddedSwift/02-RuntimeRestrictions.md	swift/embedded/03-RuntimeRestrictions.md
03-EmbeddedSwift/03-TypeSystemRestrictions.md	swift/embedded/04-TypeSystemRestrictions.md
03-EmbeddedSwift/04-AdvancedRestrictions.md	swift/embedded/05-AdvancedRestrictions.md
03-EmbeddedSwift.md	swift/embedded/01-Overview.md
01-QuickReference.md	swift/core/01-QuickReference.md
02-CodeOrganization.md	swift/core/02-CodeOrganization.md
06-TypeSafety.md	swift/core/03-TypeSafety.md
07-MemoryManagement.md	swift/core/04-MemoryManagement.md
08-ErrorHandling.md	swift/core/05-ErrorHandling.md
13-SyntaxTargetOrganization.md	swift/core/06-SyntaxTargetOrganization.md
05-ScriptDevelopment.md	bash/01-ScriptDevelopment.md
12-ExceptionProcess.md	governance/01-ExceptionProcess.md
17-WorkflowRouteDiscipline.md	workflow/01-WorkflowRouteDiscipline.md
18-ContextEngineering.md	context/01-ContextEngineering.md
19-VerificationLoops.md	context/02-VerificationLoops.md
97-References.md	governance/02-References.md
98-Appendices.md	governance/03-Appendices.md
99-RevisionHistory.md	governance/04-RevisionHistory.md
PAIRS
}

# Files that name old paths by design and must NOT be swept (relative to repo root).
is_excluded() {
    case "$1" in
        plans/2026-07-30-coding-standards-split.md) return 0 ;;
        docs/specs/2026-07-29-coding-standards-split-design.md) return 0 ;;
        .claude/skills/coding-standards/scripts/sweep-references-citations.sh) return 0 ;;
        *) return 1 ;;
    esac
}

# Build a single sed program from the map (anchored to the `references/` prefix).
build_sed_program() {
    local old new
    while IFS=$'\t' read -r old new; do
        [ -n "$old" ] || continue
        # Escape sed metacharacters in the path tokens (dots, slashes).
        local old_esc new_esc
        old_esc=$(printf '%s' "references/$old" | sed 's/[.[\*^$/]/\\&/g')
        new_esc=$(printf '%s' "references/$new" | sed 's/[&/]/\\&/g')
        printf 's/%s/%s/g\n' "$old_esc" "$new_esc"
    done < <(map_pairs)
}

main() {
    local dry_run=0
    if [ "${1:-}" = "--dry-run" ]; then
        dry_run=1
    elif [ "$#" -ne 0 ]; then
        echo "usage: sweep-references-citations.sh [--dry-run]" >&2
        return 2
    fi

    local root
    root="$(repo_root)"
    cd "$root"

    local sed_prog
    sed_prog="$(build_sed_program)"

    local -a files=()
    local f
    while IFS= read -r f; do
        is_excluded "$f" && continue
        # The moved reference tree is swept too: its files carry intra-hub
        # "Related Documents" cross-links that still name old flat paths. The
        # old→new map is anchored to the literal old `references/NN-*` token, so
        # a moved file naming its own new subtree path is never matched.
        files+=("$f")
    done < <(git ls-files '*.md' '*.sh' '*.bats' '*.js')

    if [ "${#files[@]}" -eq 0 ]; then
        echo "sweep: no markdown files to scan" >&2
        return 0
    fi

    sweep_rewrite_files "$dry_run" "$sed_prog" "${files[@]}"
}

main "$@"
