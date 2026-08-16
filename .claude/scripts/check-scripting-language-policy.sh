#!/usr/bin/env bash
# when: you are wiring or debugging the scripting-language-policy gate (git-commit non-Swift
#   gate or the block-scripting-language-policy PreToolUse hook), or must verify a set of files
#   obeys the bash-5-shebang / JS-harness-only / no-other-interpreter policy before a commit.
# usage: check-scripting-language-policy.sh [file ...]   (no args → gate the tracked repo file set)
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
# check-scripting-language-policy.sh — the deterministic scripting-language-policy
# guard (Plan 2026-07-30-coding-standards-split, Phase 11 / D5).
#
# One policy, four facets, enforced over a set of files:
#   (a) bash-5 guarantee — every tracked shell script (a *.sh, or an extension-less
#       file whose first line is a shebang naming bash/sh) MUST start with
#       `#!/usr/bin/env bash` AND carry the bash-5 re-exec guard preamble before any
#       other executable line. Stock /bin/bash is 3.2, and a hook or MCP server can
#       carry a stripped PATH with no /opt/homebrew/bin on it, so the version is
#       asserted at runtime rather than inferred from an interpreter path.
#       Three clauses, all checked: (a1) the shebang is exactly `#!/usr/bin/env bash`;
#       (a2) the guard preamble is present verbatim; (a3) it appears before any other
#       executable line (only blanks and comments may precede it).
#   (b) JavaScript is harness-only — a tracked `.js` file is permitted ONLY under
#       `.claude/workflows/`. Any other `.js` fails.
#   (b2) Rhai is Grok-harness-only — a tracked `.rhai` file is permitted ONLY under
#       `.grok/workflows/` (Grok Build workflow tool). Any other `.rhai` fails.
#   (c) no other interpreters — a tracked `.py` or `.pl` fails. The interpreter set
#       is a single array (EXTRA_INTERP) so the guard extends to Ruby etc. later.
#
# It is wired into the git-commit non-Swift gate and a PreToolUse hook (both land in
# this phase). A `governance/` exception is the documented escape hatch.
#
# Usage:
#   check-scripting-language-policy.sh                 # gate the tracked repo file set
#   check-scripting-language-policy.sh <file> [file…]  # gate an explicit file list (tests)
#
# Exit codes:
#   0  — every checked file satisfies the policy (or there is nothing to check)
#   1  — a policy violation (printed to stderr)

REPO="$(git rev-parse --show-toplevel)"
cd "$REPO"

# The shebang every shell script must carry (CLAUDE.md hard rule). Paired with the
# guard preamble below: the shebang alone would let bash 3.2 through.
readonly REQUIRED_SHEBANG='#!/usr/bin/env bash'

# The bash-5 re-exec guard preamble, verbatim. Every tracked shell script carries
# this immediately after the shebang (only blanks/comments may precede it), so that
# every line after it runs under bash 5 or the script does not run at all. It is
# itself bash-3.2-parseable, because it runs under 3.2 for the few milliseconds
# before the `exec`. See coding-standards → bash/01-ScriptDevelopment.md.
guard_preamble() {
    cat <<'GUARD'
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
GUARD
}

# Disallowed scripting-interpreter extensions beyond the bash/JS facets. Extend
# this array (e.g. "rb") to guard another interpreter.
readonly EXTRA_INTERP=(py pl)

# Generated / vendored asset trees to skip in the default whole-repo scan. `docs/`
# is the Swift-DocC static site (DocC-Render vendor `.js` bundles etc.) — generated
# build output, not authored project scripting. The policy governs authored code, so
# the default scan prunes these; an explicit file-list argument (git-commit's staged
# set, the bats suite) is checked literally and is never pruned.
readonly PRUNE_PREFIXES=(docs/)

# Resolve the file set: explicit args (git-commit's staged set, tests), else all
# tracked files in the repo minus the generated/vendored prune prefixes.
files=()
if [[ $# -gt 0 ]]; then
    files=("$@")
else
    while IFS= read -r f; do
        skip=0
        for p in "${PRUNE_PREFIXES[@]}"; do
            [[ "$f" == "$p"* ]] && {
                skip=1
                break
            }
        done
        [[ "$skip" -eq 1 ]] && continue
        files+=("$f")
    done < <(git ls-files)
fi

if [[ ${#files[@]} -eq 0 ]]; then
    exit 0
fi

# Build the extra-interpreter extension alternation once (py|pl).
extra_alt="$(
    IFS='|'
    echo "${EXTRA_INTERP[*]}"
)"

rc=0
fail() {
    echo "POLICY: $1" >&2
    rc=1
}

# Facet (a) clauses (a2)+(a3) for one file: the guard preamble is present verbatim,
# and nothing executable precedes it. Prints a reason on failure; returns non-zero.
check_guard_preamble() {
    local file="$1"
    local -a want=() got=()
    local line="" i start=-1 n

    while IFS= read -r line || [[ -n "$line" ]]; do want+=("$line"); done < <(guard_preamble)
    while IFS= read -r line || [[ -n "$line" ]]; do got+=("$line"); done <"$file"
    n=${#want[@]}

    # (a3): scan from line 2 (index 1); only blanks and comments may precede the guard.
    for ((i = 1; i < ${#got[@]}; i++)); do
        if [[ "${got[i]}" == "${want[0]}" ]]; then
            start=$i
            break
        fi
        if [[ -z "${got[i]//[[:space:]]/}" ]] || [[ "${got[i]}" == \#* ]]; then
            continue
        fi
        echo "guard preamble does not precede the first executable line (line $((i + 1)): '${got[i]}')"
        return 1
    done

    if [[ "$start" -lt 0 ]]; then
        echo "bash-5 guard preamble missing"
        return 1
    fi

    # (a2): the block matches verbatim.
    for ((i = 0; i < n; i++)); do
        if [[ "${got[start + i]-}" != "${want[i]}" ]]; then
            echo "bash-5 guard preamble differs at line $((start + i + 1)): expected '${want[i]}', found '${got[start + i]-<eof>}'"
            return 1
        fi
    done
    return 0
}

# Does the file's first line name a bash/sh interpreter? (For extension-less scripts.)
has_shell_shebang() {
    local file="$1" first
    IFS= read -r first <"$file" 2>/dev/null || return 1
    [[ "$first" =~ ^#!.*(bash|/sh|[[:space:]]sh)([[:space:]]|$) ]]
}

for f in "${files[@]}"; do
    # A path may be listed but not present (e.g. a deletion in a staged set) — skip.
    [[ -f "$f" ]] || continue

    case "$f" in
        *.js)
            # Facet (b): JavaScript is harness-only.
            if [[ "$f" != .claude/workflows/*.js ]]; then
                fail "JavaScript is harness-only — '$f' is outside .claude/workflows/. JS is permitted only for Workflow-tool harness code; request a governance/ exception (see references/workflow/01-WorkflowRouteDiscipline.md § JavaScript Is Harness-Only)."
            fi
            continue
            ;;
        *.rhai)
            # Facet (b2): Rhai is Grok-harness-only.
            if [[ "$f" != .grok/workflows/*.rhai ]]; then
                fail "Rhai is Grok-harness-only — '$f' is outside .grok/workflows/. .rhai is permitted only for Grok Build workflow scripts; request a governance/ exception if genuinely required."
            fi
            continue
            ;;
    esac

    # Facet (c): no other scripting interpreters.
    if [[ "$f" =~ \.(${extra_alt})$ ]]; then
        fail "Interpreter not permitted — '$f'. Mechanism scripting is bash-5 only; Python/Perl (and other interpreters) are prohibited. Request a governance/ exception if genuinely required (see references/bash/01-ScriptDevelopment.md § Bash-Only Mechanism-Scripting Mandate)."
        continue
    fi

    # Facet (a): bash-5 guarantee on every shell script (*.sh, or extension-less shell).
    is_shell=0
    case "$f" in
        *.sh) is_shell=1 ;;
        *.*) is_shell=0 ;; # some other extension — not a shell script
        *) has_shell_shebang "$f" && is_shell=1 ;;
    esac

    if [[ "$is_shell" -eq 1 ]]; then
        first=""
        IFS= read -r first <"$f" 2>/dev/null || true
        if [[ "$first" != "$REQUIRED_SHEBANG" ]]; then
            fail "Wrong shebang — '$f' must start with '$REQUIRED_SHEBANG' (found: '${first:-<empty>}'). An interpreter path pins the script to one Homebrew prefix; the bash-5 guarantee comes from the guard preamble instead. See references/bash/01-ScriptDevelopment.md."
        elif ! reason="$(check_guard_preamble "$f")"; then
            fail "Missing/altered bash-5 guard — '$f': $reason. Stock /bin/bash is 3.2 and hooks can carry a stripped PATH; every shell script asserts bash 5 at runtime. See references/bash/01-ScriptDevelopment.md."
        fi
    fi
done

exit "$rc"
