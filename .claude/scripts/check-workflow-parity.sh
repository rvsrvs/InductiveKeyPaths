#!/usr/bin/env bash
# when: after editing any .claude/workflows/*.js or .grok/workflows/*.rhai file, as a
#   gate confirming that JS and Rhai workflow metadata (name, description, phase titles)
#   stay in sync between runtimes; also run as a pre-commit check and as the Step 8
#   parity-gate delegate invoked by the workflow-review skill.
# usage: check-workflow-parity.sh  [CHECK_WF_JS_DIR=<path>] [CHECK_WF_RHAI_DIR=<path>]
# portability: any
# approved: yes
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

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || {
    echo "check-workflow-parity: must be run inside a git repository" >&2
    exit 1
}
JS_DIR="${CHECK_WF_JS_DIR:-$ROOT/.claude/workflows}"
RHAI_DIR="${CHECK_WF_RHAI_DIR:-$ROOT/.grok/workflows}"

ERRORS=0

# _js_meta <file> — emit the export const meta = { ... } block (stops at first ^} line)
_js_meta() {
    awk '/^export const meta = \{/{p=1} p{print} p && /^\}$/{exit}' "$1"
}

# _rhai_meta <file> — emit the let meta = #{ ... }; block (stops at first ^}; line)
_rhai_meta() {
    awk '/^let meta = #\{/{p=1} p{print} p && /^\};$/{exit}' "$1"
}

# _field <name> — extract the quoted value of a single-line key from a meta block on stdin
_field() {
    local field="$1"
    grep -E "^ *${field}:" | head -1 |
        sed "s/.*${field}: *[\"']\([^\"']*\)[\"'].*/\1/"
}

# _phase_titles — extract ordered phase title strings from a meta block on stdin
_phase_titles() {
    grep -E '#?\{ title:' |
        sed "s/.*title: *[\"']\([^\"']*\)[\"'].*/\1/"
}

# --- inventory: collect workflow stems from both dirs ----------------------

declare -A js_files rhai_files

for f in "$JS_DIR"/*.js; do
    [[ -f "$f" ]] || continue
    stem="$(basename "$f" .js)"
    js_files["$stem"]="$f"
done

for f in "$RHAI_DIR"/*.rhai; do
    [[ -f "$f" ]] || continue
    stem="$(basename "$f" .rhai)"
    rhai_files["$stem"]="$f"
done

# --- coverage check: every JS must have a Rhai mirror, and vice versa ------

for name in "${!js_files[@]}"; do
    if [[ -z "${rhai_files[$name]+set}" ]]; then
        echo "FAIL  $name: .claude/workflows/${name}.js has no Rhai mirror in .grok/workflows/" >&2
        ERRORS=$((ERRORS + 1))
    fi
done

for name in "${!rhai_files[@]}"; do
    if [[ -z "${js_files[$name]+set}" ]]; then
        echo "FAIL  $name: .grok/workflows/${name}.rhai has no JS source in .claude/workflows/" >&2
        ERRORS=$((ERRORS + 1))
    fi
done

# --- per-workflow field comparison -----------------------------------------

while IFS= read -r name; do
    [[ -z "${rhai_files[$name]+set}" ]] && continue # already reported above

    js="${js_files[$name]}"
    rhai="${rhai_files[$name]}"

    js_meta="$(_js_meta "$js")"
    rhai_meta="$(_rhai_meta "$rhai")"

    # meta.name
    js_name="$(printf '%s\n' "$js_meta" | _field "name")"
    rhai_name="$(printf '%s\n' "$rhai_meta" | _field "name")"
    if [[ "$js_name" != "$rhai_name" ]]; then
        echo "FAIL  $name: meta.name mismatch: JS='$js_name'  Rhai='$rhai_name'" >&2
        ERRORS=$((ERRORS + 1))
    fi

    # meta.description
    js_desc="$(printf '%s\n' "$js_meta" | _field "description")"
    rhai_desc="$(printf '%s\n' "$rhai_meta" | _field "description")"
    if [[ "$js_desc" != "$rhai_desc" ]]; then
        echo "FAIL  $name: meta.description mismatch" >&2
        printf '      JS:   %s\n' "$js_desc" >&2
        printf '      Rhai: %s\n' "$rhai_desc" >&2
        ERRORS=$((ERRORS + 1))
    fi

    # phase titles (ordered)
    js_phases="$(printf '%s\n' "$js_meta" | _phase_titles)"
    rhai_phases="$(printf '%s\n' "$rhai_meta" | _phase_titles)"
    if [[ "$js_phases" != "$rhai_phases" ]]; then
        echo "FAIL  $name: phase titles mismatch" >&2
        printf '      JS:   %s\n' "$(printf '%s\n' "$js_phases" | paste -sd ',' -)" >&2
        printf '      Rhai: %s\n' "$(printf '%s\n' "$rhai_phases" | paste -sd ',' -)" >&2
        ERRORS=$((ERRORS + 1))
    fi

done < <(printf '%s\n' "${!js_files[@]}" | sort)

# --- result ----------------------------------------------------------------

PAIR_COUNT="${#js_files[@]}"

if ((ERRORS == 0)); then
    echo "✓ JS/Rhai workflow parity: all ${PAIR_COUNT} pair(s) agree on name, description, and phase titles."
    exit 0
else
    echo "workflow-parity: ${ERRORS} divergence(s) in ${PAIR_COUNT} pair(s) — see above." >&2
    exit 1
fi
