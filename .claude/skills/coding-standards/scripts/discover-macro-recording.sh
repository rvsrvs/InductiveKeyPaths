#!/opt/homebrew/bin/bash
# when: you need MacroTesting §10.5 env + target printed and must not mutate snapshots
# usage: discover-macro-recording.sh [--file PATH] [--suite NAME] [--test NAME] [--target NAME]
# approved: yes
set -euo pipefail

# coding-standards MacroTesting §10.5: MACRO_TESTING_RECORD is suite-managed.
# This script only prints discovery; it never edits .swift files.

file="" suite="" test="" target=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --file)
            file="${2:-}"
            shift 2
            ;;
        --suite)
            suite="${2:-}"
            shift 2
            ;;
        --test)
            test="${2:-}"
            shift 2
            ;;
        --target)
            target="${2:-}"
            shift 2
            ;;
        *)
            echo "ERROR: unknown argument: $1" >&2
            exit 1
            ;;
    esac
done

record="${suite:-all}"
if [[ -n "$test" ]]; then
    record="${suite:+${suite}.}${test}"
fi

printf 'MACRO_TESTING_RECORD=%s\n' "$record"
if [[ -n "$target" ]]; then
    printf 'TARGET=%s\n' "$target"
    printf 'SUGGESTED=swift test --filter %s\n' "${suite:-$target}"
else
    printf 'SUGGESTED=swift test\n'
fi
if [[ -n "$file" ]]; then
    printf 'FILE=%s\n' "$file"
    if [[ "$file" == *.swift ]]; then
        printf 'NOTE=refusing to edit %s (MacroTesting §10.5)\n' "$file"
    fi
fi
exit 0
