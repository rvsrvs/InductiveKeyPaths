#!/opt/homebrew/bin/bash
# when: you are reviewing markdown and must fail ##/### sections over 200 lines or files over 800
# usage: check-md-structure.sh [file.md ...]   (no args → git-tracked *.md)
# approved: yes
set -euo pipefail

MAX_MD_SECTION_LINES="${MAX_MD_SECTION_LINES:-200}"
MAX_MD_FILE_LINES="${MAX_MD_FILE_LINES:-800}"

REPO="$(git rev-parse --show-toplevel)"
cd "$REPO"

files=()
if [[ $# -gt 0 ]]; then
    files=("$@")
else
    while IFS= read -r f; do
        files+=("$f")
    done < <(git ls-files '*.md')
fi
[[ ${#files[@]} -gt 0 ]] || exit 0

rc=0

heading_rank() {
    local line="$1"
    if [[ "$line" =~ ^###[[:space:]] ]]; then
        printf '3'
    elif [[ "$line" =~ ^##[[:space:]] ]]; then
        printf '2'
    elif [[ "$line" =~ ^#[[:space:]] ]]; then
        printf '1'
    else
        printf '0'
    fi
}

check_file() {
    local file="$1"
    local total rank next_rank body=0 in_rank=0 start_line=0 lineno=0
    local line heading=""
    total="$(wc -l <"$file" | tr -d ' ')"
    if [[ "$total" -gt "$MAX_MD_FILE_LINES" ]]; then
        echo "FILE: $file has $total lines (max $MAX_MD_FILE_LINES)" >&2
        rc=1
    fi
    while IFS= read -r line || [[ -n "$line" ]]; do
        lineno=$((lineno + 1))
        rank="$(heading_rank "$line")"
        if [[ "$rank" -eq 2 || "$rank" -eq 3 ]]; then
            if [[ "$in_rank" -gt 0 && "$body" -gt "$MAX_MD_SECTION_LINES" ]]; then
                echo "SECTION: $file:$start_line '$heading' body $body lines (max $MAX_MD_SECTION_LINES)" >&2
                rc=1
            fi
            in_rank="$rank"
            heading="$line"
            start_line="$lineno"
            body=0
            continue
        fi
        if [[ "$rank" -eq 1 && "$in_rank" -gt 0 ]]; then
            if [[ "$body" -gt "$MAX_MD_SECTION_LINES" ]]; then
                echo "SECTION: $file:$start_line '$heading' body $body lines (max $MAX_MD_SECTION_LINES)" >&2
                rc=1
            fi
            in_rank=0
            body=0
            continue
        fi
        if [[ "$in_rank" -gt 0 ]]; then
            if [[ "$rank" -gt 0 && "$rank" -le "$in_rank" ]]; then
                :
            else
                body=$((body + 1))
            fi
        fi
    done <"$file"
    if [[ "$in_rank" -gt 0 && "$body" -gt "$MAX_MD_SECTION_LINES" ]]; then
        echo "SECTION: $file:$start_line '$heading' body $body lines (max $MAX_MD_SECTION_LINES)" >&2
        rc=1
    fi
}

# Split flush to keep check_file under 50 lines.
_unused() { :; }

for f in "${files[@]}"; do
    [[ -f "$f" ]] || continue
    check_file "$f"
done
exit "$rc"
