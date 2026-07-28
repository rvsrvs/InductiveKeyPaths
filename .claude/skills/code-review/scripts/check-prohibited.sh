#!/opt/homebrew/bin/bash
# Top-level script: grep Swift sources for prohibited patterns not enforced by swiftlint.
# Usage: ./check-prohibited.sh [path]   (default: Sources/)
# Run from the project root.

TARGET=${1:-Sources}
MACRO_TARGET="InductiveKeyPathMacros"

fail=0

grep_check() {
    local label=$1
    local pattern=$2
    # Exclude macro implementation target — it is exempt from Embedded Swift rules.
    results=$(grep -rn --include="*.swift" -E "$pattern" "$TARGET" | grep -v "$MACRO_TARGET")
    if [ -n "$results" ]; then
        echo "FAIL [$label]:"
        echo "$results"
        echo ""
        fail=1
    fi
}

echo "=== Checking for prohibited constructs in $TARGET (excluding $MACRO_TARGET) ==="
echo ""

grep_check "@escaping"            '@escaping'
grep_check "AnyObject"            '\bAnyObject\b'
grep_check "DispatchQueue"        '\bDispatchQueue\b'
grep_check "Mirror"               '\bMirror\('
grep_check "@objc"                '@objc\b'
grep_check "NSObject"             '\bNSObject\b'
grep_check "@dynamicMemberLookup" '@dynamicMemberLookup'
grep_check "@dynamicCallable"     '@dynamicCallable'
grep_check "AnyPublisher"         '\bAnyPublisher\b'
grep_check "import Combine"       '^import Combine'

# Untyped throws: 'throws {' or 'throws ->' but NOT 'throws('
grep_check "untyped throws (body)"  '\) throws \{'
grep_check "untyped throws (arrow)" '\) throws ->'

# Top-level free functions (public/internal/private func not inside a type)
# Heuristic: 'public func' or '^func' at column 0
grep_check "top-level free func (public)"   '^public func '
grep_check "top-level free func (internal)" '^func '

echo ""
if [ $fail -eq 0 ]; then
    echo "All checks passed."
else
    echo "Fix the violations above before marking the phase complete."
fi

exit $fail
