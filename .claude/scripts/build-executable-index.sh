#!/opt/homebrew/bin/bash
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

# ---------------------------------------------------------------------------
# Index generation.
# ---------------------------------------------------------------------------

# generate_index → prints the full INDEX.md to stdout. Exits non-zero (after printing nothing to
# stdout) if any shared script is headerless — every offender is listed on stderr.
generate_index() {
    local repo="$1"
    local scripts_dir="$repo/.claude/scripts"
    local workflows_dir="$repo/.claude/workflows"

    local -a offenders=()
    local -a rows=() # each element: "<sort_key>\x1f<kind>\x1f<when>\x1f<path>\x1f<approved-label>"
    local US=$'\x1f'

    # Shared scripts.
    local f base when approved present astatus path
    while IFS= read -r f; do
        base="$(basename "$f")"
        path=".claude/scripts/$base"
        when="$(parse_header_field "$f" "when")"
        approved="$(parse_header_field "$f" "approved")"
        present="$(header_is_present "$when")"
        if [[ "$present" == "missing" ]]; then
            offenders+=("$path")
            continue
        fi
        astatus="$(approval_status "$approved")"
        rows+=("$(sort_key "$astatus" "$path")${US}script${US}$(collapse_ws "$when")${US}${path}${US}${astatus}")
    done < <(find "$scripts_dir" -maxdepth 1 -type f -name '*.sh' | sort)

    if ((${#offenders[@]} > 0)); then
        {
            echo "ERROR: headerless shared script(s) — every shared .claude/scripts/*.sh must carry a"
            echo "       '# when:' header (see .claude/scripts/lib/executable-header.md):"
            local o
            for o in "${offenders[@]}"; do
                echo "  - $o"
            done
        } >&2
        return 1
    fi

    # Workflows. A workflow's WHEN summary is meta.whenToUse when set, else meta.description.
    # Workflows are not push-gated executables; approval is "not" (they are invoked as
    # Workflow(name), tracked separately). We mark approved only if a Workflow(<name>) allow entry
    # exists.
    local name desc whento summary wf_approved
    while IFS= read -r f; do
        base="$(basename "$f")"
        path=".claude/workflows/$base"
        name="$(parse_meta_field "$f" "name")"
        desc="$(parse_meta_field "$f" "description")"
        whento="$(parse_meta_field "$f" "whenToUse")"
        if [[ -n "$whento" ]]; then
            summary="$whento"
        else
            summary="$desc"
        fi
        [[ -z "$name" ]] && name="$base"
        wf_approved="$(workflow_approval "$repo" "$name")"
        rows+=("$(sort_key "$wf_approved" "$path")${US}workflow${US}$(collapse_ws "$summary")${US}${path}${US}${wf_approved}")
    done < <(find "$workflows_dir" -maxdepth 1 -type f -name '*.js' | sort)

    # Header. The intro text is passed as a %s argument (literal Markdown, incl. backticks —
    # no shell expansion intended).
    local intro
    intro='Approved-first catalog of shared executables — `.claude/scripts/*.sh` and '
    intro+='`.claude/workflows/*.js` — for Skill Discovery Optimization. Consult before authoring '
    intro+='a new script or one-liner; prefer an approved match. Regenerate with '
    intro+='`build-executable-index.sh`. Header convention: `.claude/scripts/lib/executable-header.md`.'
    printf '<!-- Generated by .claude/scripts/build-executable-index.sh — do not edit by hand. -->\n'
    printf '# Executable index\n\n'
    printf '%s\n\n' "$intro"
    printf '| kind | when | path | approved |\n'
    printf '|---|---|---|---|\n'

    # Sort rows by their leading sort_key (approved-rank then path), then render.
    local line kind rwhen rpath ra approved_cell
    while IFS= read -r line; do
        # line = "<sort_key>\x1f<kind>\x1f<when>\x1f<path>\x1f<astatus>"  (sort_key = <rank>:<path>)
        kind="$(printf '%s' "$line" | cut -d"$US" -f2)"
        rwhen="$(printf '%s' "$line" | cut -d"$US" -f3)"
        rpath="$(printf '%s' "$line" | cut -d"$US" -f4)"
        ra="$(printf '%s' "$line" | cut -d"$US" -f5)"
        if [[ "$ra" == "approved" ]]; then approved_cell="yes"; else approved_cell="no"; fi
        printf '| %s | %s | `%s` | %s |\n' \
            "$kind" "$(md_escape "$rwhen")" "$rpath" "$approved_cell"
    done < <(printf '%s\n' "${rows[@]}" | LC_ALL=C sort)
}

# workflow_approval <repo> <name>
#   "approved" if .claude/settings.json permissions.allow[] contains Workflow(<name>), else "not".
workflow_approval() {
    local repo="$1" name="$2"
    local settings="$repo/.claude/settings.json"
    [[ -f "$settings" ]] || {
        echo "not"
        return
    }
    if grep -qF "Workflow($name)" "$settings"; then
        echo "approved"
    else
        echo "not"
    fi
}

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
