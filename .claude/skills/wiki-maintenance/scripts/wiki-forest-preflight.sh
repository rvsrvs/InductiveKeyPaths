#!/usr/bin/env bash
# when: you are about to migrate wiki pages into the federation and must verify the three
#   non-IKP forest repos (Brain, TypeTheory, Tooling) exist with initialized wikis
# usage: wiki-forest-preflight.sh [--owner OWNER]
# approved: yes
#
# Read-only gate (E1): never creates repos or wikis. On failure prints the maintainer
# runbook path and exits non-zero.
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

REPO=$(git rev-parse --show-toplevel 2>/dev/null || true)
if [[ -z "${REPO}" ]]; then
    echo "Error: not inside a git repository" >&2
    exit 1
fi
# shellcheck source=lib/wiki-root.sh
source "$REPO/.claude/scripts/lib/wiki-root.sh"
# $MAIN_ROOT  — main repo root (correct from any worktree context)

OWNER="${WIKI_FOREST_OWNER:-rvsrvs}"
RUNBOOK="${MAIN_ROOT}/docs/specs/wiki-federation-maintainer-runbook.md"
NAMES=(Brain TypeTheory Tooling)

while [[ $# -gt 0 ]]; do
    case "$1" in
        --owner)
            OWNER="${2:?}"
            shift 2
            ;;
        -h | --help)
            echo "usage: wiki-forest-preflight.sh [--owner OWNER]"
            exit 0
            ;;
        *)
            echo "Error: unknown argument '$1'" >&2
            exit 2
            ;;
    esac
done

if ! command -v gh >/dev/null 2>&1; then
    echo "Error: gh is required for wiki-forest-preflight.sh" >&2
    exit 1
fi

fail() {
    echo "FAIL wiki-forest-preflight: $1" >&2
    echo "   Maintainer runbook: ${RUNBOOK}" >&2
    if [[ -f "$RUNBOOK" ]]; then
        echo "   --- runbook excerpt (provisioning) ---" >&2
        # first 40 lines of the runbook are enough to re-run create steps
        head -n 40 "$RUNBOOK" >&2 || true
    fi
    exit 1
}

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

for name in "${NAMES[@]}"; do
    slug="${OWNER}/${name}"
    if ! gh repo view "$slug" --json nameWithOwner -q .nameWithOwner >/dev/null 2>&1; then
        fail "repo '${slug}' does not exist or is not visible to the active gh identity"
    fi

    # Wiki git remote: clone into tmp (shallow) to prove it is initialized.
    wiki_url="git@github.com:${OWNER}/${name}.wiki.git"
    clone_dir="${TMP}/${name}.wiki"
    if ! git clone --depth 1 "$wiki_url" "$clone_dir" >/dev/null 2>&1; then
        # HTTPS fallback (some environments lack SSH agent for github.com)
        wiki_https="https://github.com/${OWNER}/${name}.wiki.git"
        if ! git clone --depth 1 "$wiki_https" "$clone_dir" >/dev/null 2>&1; then
            fail "wiki remote for '${slug}' is not clonable (${name}.wiki.git missing or empty — enable Wikis and create the first page)"
        fi
    fi
    echo "OK ${slug} + ${name}.wiki.git"
done

echo "OK wiki-forest-preflight: all three forest repos and wikis are present"
exit 0
