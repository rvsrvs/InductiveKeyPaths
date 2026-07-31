#!/opt/homebrew/bin/bash
# run-tests.sh — smoke tests for consistency-greps.sh.
#
# Verifies the prohibition gate: passes on the live tree, fails on a planted
# prohibited construct (via the VCR_ROOT override), and passes on a clean fixture.

set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/../scripts/consistency-greps.sh"

pass=0
failc=0
ok() {
    printf 'ok    %s\n' "$1"
    pass=$((pass + 1))
}
no() {
    printf 'FAIL  %s\n' "$1"
    failc=$((failc + 1))
}

# 1. Runs clean against the real repo (prohibitions hold on the current tree).
if /opt/homebrew/bin/bash "$script" >/dev/null 2>&1; then
    ok "clean repo → exit 0"
else
    no "clean repo should exit 0"
fi

# Fixture tree for the override cases.
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/Sources"

# 2. Detects a planted prohibited construct.
printf 'public struct AnyInductiveKeyPath<Root, Value> {}\n' >"$tmp/Sources/Bad.swift"
if VCR_ROOT="$tmp" /opt/homebrew/bin/bash "$script" >/dev/null 2>&1; then
    no "planted AnyInductiveKeyPath should exit non-zero"
else
    ok "planted prohibition → exit non-zero"
fi

# 3. A clean fixture tree passes.
rm -f "$tmp/Sources/Bad.swift"
printf 'public struct Fine {}\n' >"$tmp/Sources/Fine.swift"
if VCR_ROOT="$tmp" /opt/homebrew/bin/bash "$script" >/dev/null 2>&1; then
    ok "clean fixture → exit 0"
else
    no "clean fixture should exit 0"
fi

printf '\n%d passed, %d failed\n' "$pass" "$failc"
[[ "$failc" -eq 0 ]]
