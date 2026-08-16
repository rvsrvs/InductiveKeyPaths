#!/usr/bin/env bash
# Prints the list of macro implementation source files touched by HEAD~1..HEAD.
# Exits with no output (and status 0) when the check should be skipped.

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

REPO=$(git rev-parse --show-toplevel)

# Gate 1: project must have macro targets.
grep -qE '\.macro\(' "$REPO/Package.swift" || exit 0

# Gate 2: identify macro implementation targets — executableTargets that declare
# SwiftCompilerPlugin as a dependency (these run at compile time, not call sites).
IMPL_TARGETS=$(grep -B10 'SwiftCompilerPlugin\|CompilerPlugin' "$REPO/Package.swift" \
  | grep -oE 'name: "[A-Za-z0-9_-]+"' \
  | grep -oE '"[A-Za-z0-9_-]+"' \
  | tr -d '"' \
  | sort -u)

[ -z "$IMPL_TARGETS" ] && exit 0

DIFF_FILES=$(git diff HEAD~1 HEAD --name-only | grep '\.swift$' || true)
[ -z "$DIFF_FILES" ] && exit 0

for target in $IMPL_TARGETS; do
  echo "$DIFF_FILES" | grep "Sources/$target/" || true
done
