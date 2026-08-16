#!/usr/bin/env bash
# when: you are about to author a shared .claude/scripts/*.sh or a workflow and want to see which
#   approved executables already exist (prefer one over re-authoring); or you added/edited a shared
#   script or workflow and must regenerate .claude/scripts/INDEX.md so the discovery surface stays current.
# usage: build-executable-index.sh [--check]
# approved: yes
#
# Discovery-Optimization index generator (plan
# 2026-07-30-executable-discovery-optimization-index-and-surfacing, Phase 1). Harvests the
# three-field header (.claude/scripts/lib/executable-header.md) from every shared
# .claude/scripts/*.sh and the `export const meta` block from every .claude/workflows/*.js into a
# unified, approved-first .claude/scripts/INDEX.md.
#
# Modes:
#   (default)  regenerate .claude/scripts/INDEX.md in place.
#   --check    regenerate to a temp file and diff against the committed INDEX.md; exit non-zero on
#              drift (for a land gate / bats case to assert the index is up to date).
#
# Fails (non-zero) — listing EVERY offender in one run (not fail-fast) — if a shared
# .claude/scripts/*.sh has no `# when:` header (D4). Skill-local scripts are NOT indexed (D2).
#
# The decision functions header_is_present / approval_status / sort_key are pure (state in, label
# out) so route-verify can assert their contracts; the file guards `main` behind the sourced-vs-run
# check so sourcing it for route-verify has no side effects.
#
# This script EMITS MARKDOWN: several single-quoted strings/printf formats below contain literal
# backticks (Markdown code spans like `.claude/scripts/*.sh`), never a shell command substitution.
# SC2016 (unexpanded expression in single quotes) is therefore a file-wide false positive; this
# script never uses `…` for command substitution.
# shellcheck disable=SC2016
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

# ---------------------------------------------------------------------------
# Decision functions (pure — route-verify contracts). State in, label out.
# ---------------------------------------------------------------------------

# header_is_present <when-field-value>
#   Emits "present" when the parsed `# when:` value is non-empty, "missing" otherwise.
#   This is the generator's headerless-script gate expressed as a per-input decision.
header_is_present() {
    local when_value="${1:-}"
    if [[ -n "$when_value" ]]; then
        echo "present"
    else
        echo "missing"
    fi
}

# approval_status <approved-field-value>
#   Normalises the `# approved:` field (or a workflow's resolved status) to "approved" / "not".
#   Anything other than a case-insensitive "yes" is "not" (fail-safe: unknown ≠ approved).
approval_status() {
    local raw="${1:-}"
    local lower
    lower="$(printf '%s' "$raw" | tr '[:upper:]' '[:lower:]')"
    if [[ "$lower" == "yes" ]]; then
        echo "approved"
    else
        echo "not"
    fi
}

# sort_key <approved-status> <path>
#   Emits a per-entry lexical key "<rank>:<path>" whose ascending order yields approved-first,
#   then path. Approved rank is 0 (sorts before 1). The separator is a colon (not a tab/space) so
#   the key round-trips through the route-verify fixture format, whose parser collapses whitespace.
#   This replaces a whole-corpus sort with a per-input pure function so its contract is
#   route-verify-testable.
sort_key() {
    local approved="${1:-}" path="${2:-}"
    local rank
    if [[ "$approved" == "approved" ]]; then
        rank=0
    else
        rank=1
    fi
    printf '%s:%s\n' "$rank" "$path"
}

# ---------------------------------------------------------------------------
# Header / meta parsing helpers.
# ---------------------------------------------------------------------------

# parse_header_field <file> <field>
#   Prints the value of a `# <field>: <value>` header line (first match), trimmed. Empty if absent.
#   Only `when:` may wrap across indented continuation comment lines (any `#` line that is not
#   itself one of the known header fields `when:`/`usage:`/`approved:`); each continuation line is
#   appended on its own output line (collapse_ws joins them for the table cell). `usage:` and
#   `approved:` are single-line by contract — they capture exactly the matched line and stop, so a
#   free-text purpose comment following `# approved:` (with no intervening blank line) is NOT
#   swallowed into the terminal field's value. Only scans the top-of-file comment block (stops at
#   the first non-comment, non-blank line).
parse_header_field() {
    local file="$1" field="$2"
    awk -v f="$field" '
        function is_field_line(s) {
            return (s ~ /^when:/ || s ~ /^usage:/ || s ~ /^approved:/)
        }
        NR == 1 && $0 ~ /^#!/ { next }              # skip shebang
        /^[[:space:]]*#/ {
            line = $0
            sub(/^[[:space:]]*#[[:space:]]*/, "", line)
            if (capturing) {
                if (is_field_line(line)) { exit }   # next header field ends this value
                print line                          # continuation line (when: only)
                next
            }
            if (line ~ "^" f ":") {
                sub("^" f ":[[:space:]]*", "", line)
                print line
                if (f != "when") { exit }           # usage:/approved: are single-line — stop here
                capturing = 1                       # only when: captures continuations
            }
            next
        }
        /^[[:space:]]*$/ { if (capturing) exit; next } # blank line ends a captured value / block
        { exit }                                    # first real line ends the header block
    ' "$file"
}

# parse_meta_field <file> <field>
#   Extracts a single-line string value for `<field>: '...'` or `<field>: "..."` from a workflow's
#   `export const meta = { ... }` object. Empty if absent. Intentionally simple: the current
#   workflows declare each field on its own line.
parse_meta_field() {
    local file="$1" field="$2"
    awk -v f="$field" '
        $0 ~ ("^[[:space:]]*" f "[[:space:]]*:") {
            line = $0
            sub("^[[:space:]]*" f "[[:space:]]*:[[:space:]]*", "", line)
            # strip a trailing comma
            sub(/,[[:space:]]*$/, "", line)
            # strip surrounding single or double quotes
            if (line ~ /^".*"$/)      { sub(/^"/, "", line); sub(/"$/, "", line) }
            else if (line ~ /^'\''.*'\''$/) { sub(/^'\''/, "", line); sub(/'\''$/, "", line) }
            print line
            exit
        }
    ' "$file"
}

# collapse_ws <text>
#   Collapse internal runs of whitespace (incl. newlines from a wrapped `# when:`) to single spaces
#   and trim, so a multi-line header field renders as one table cell.
collapse_ws() {
    printf '%s' "$1" | tr '\n' ' ' | sed -E 's/[[:space:]]+/ /g; s/^ //; s/ $//'
}

# md_escape <text>
#   Escape the pipe so a WHEN summary containing `|` does not break the Markdown table.
md_escape() {
    printf '%s' "$1" | sed 's/|/\\|/g'
}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source-path=SCRIPTDIR source=lib/build-executable-index-lib.sh
# shellcheck disable=SC1091
source "$SCRIPT_DIR/lib/build-executable-index-lib.sh"

# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------
main() {
    local repo mode="generate"
    repo="$(git rev-parse --show-toplevel)"
    local index="$repo/.claude/scripts/INDEX.md"

    if [[ "${1:-}" == "--check" ]]; then
        mode="check"
    elif [[ -n "${1:-}" ]]; then
        echo "ERROR: unknown argument '$1' (usage: build-executable-index.sh [--check])" >&2
        return 2
    fi

    local generated
    generated="$(generate_index "$repo")" # propagates non-zero on a headerless offender

    if [[ "$mode" == "check" ]]; then
        if [[ ! -f "$index" ]]; then
            echo "ERROR: INDEX.md does not exist; run build-executable-index.sh to create it." >&2
            return 1
        fi
        if ! diff -u "$index" <(printf '%s\n' "$generated") >/dev/null; then
            echo "ERROR: .claude/scripts/INDEX.md is out of date — regenerate with build-executable-index.sh:" >&2
            diff -u "$index" <(printf '%s\n' "$generated") >&2 || true
            return 1
        fi
        echo "INDEX.md is up to date."
        return 0
    fi

    printf '%s\n' "$generated" >"$index"
    echo "Wrote $index"
}

# CLI entry point — only when executed directly, not when sourced (route-verify sources this file
# to call the decision functions; sourcing must have no side effects).
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
