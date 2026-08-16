#!/usr/bin/env bash
# when: verifying that every NN-*.md leaf under coding-standards/references/ hierarchy roots
#   is linked from its parent README.md — typically during a commit gate or CI check.
# usage: check-coding-standards-index.sh [--root DIR]  (default = coding-standards/references/)
# portability: any
# approved: yes
# check-coding-standards-index.sh — hierarchy README completeness for coding-standards.
#
# For every directory under .claude/skills/coding-standards/references/ that contains a
# README.md (a "hierarchy root"), every immediate child leaf matching NN-*.md
# (leading decimal digits + hyphen) must appear as a link or path entry in that
# README. README.md itself need not list itself. Nested subdirectories are not
# required as leaves (a directory link is enough; child dirs with their own README
# are separate roots). Non-NN-*.md names are out of scope.
#
# Usage:
#   check-coding-standards-index.sh              # check live tree; exit 1 on drift
#   check-coding-standards-index.sh --root DIR  # check DIR as references/ root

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

ROOT="$(git rev-parse --show-toplevel 2>/dev/null || true)"
if [[ -z "${ROOT}" ]]; then
    echo "Error: not inside a git work tree" >&2
    exit 2
fi

REFS="${ROOT}/.claude/skills/coding-standards/references"
while [[ $# -gt 0 ]]; do
    case "$1" in
        --root)
            REFS="${2:?--root requires a path}"
            shift 2
            ;;
        -h | --help)
            sed -n '2,20p' "$0"
            exit 0
            ;;
        *)
            echo "Error: unknown argument: $1" >&2
            exit 2
            ;;
    esac
done

if [[ ! -d "${REFS}" ]]; then
    echo "Error: references directory not found: ${REFS}" >&2
    exit 2
fi

# Collect hierarchy roots: directories under REFS that contain README.md
mapfile -t ROOTS < <(
    find "${REFS}" -type f -name 'README.md' -print | while IFS= read -r readme; do
        dirname "${readme}"
    done | sort -u
)

errors=0
for hier in "${ROOTS[@]}"; do
    readme="${hier}/README.md"
    # Immediate NN-*.md leaves (not recursive)
    mapfile -t leaves < <(
        find "${hier}" -maxdepth 1 -type f -name '[0-9]*.md' ! -name 'README.md' -print |
            while IFS= read -r f; do
                base="$(basename "${f}")"
                # NN-*.md: one or more leading digits, then hyphen
                if [[ "${base}" =~ ^[0-9]+- ]]; then
                    printf '%s\n' "${base}"
                fi
            done | sort
    )
    if [[ ${#leaves[@]} -eq 0 ]]; then
        continue
    fi
    for leaf in "${leaves[@]}"; do
        # Match basename as markdown link target or bare path mention
        if ! grep -Eq "(${leaf}|${leaf%.md})" "${readme}"; then
            echo "MISSING: ${hier#"${REFS}"/}/${leaf} not listed in ${hier#"${REFS}"/}/README.md" >&2
            errors=$((errors + 1))
        fi
    done
done

if ((errors > 0)); then
    echo "check-coding-standards-index: ${errors} missing README entr(y/ies)" >&2
    exit 1
fi
echo "check-coding-standards-index: ok (${#ROOTS[@]} hierarch(y/ies))"
exit 0
