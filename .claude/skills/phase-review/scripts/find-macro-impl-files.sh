#!/opt/homebrew/bin/bash
# Prints the list of macro implementation source files touched by HEAD~1..HEAD.
# Exits with no output (and status 0) when the check should be skipped.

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
