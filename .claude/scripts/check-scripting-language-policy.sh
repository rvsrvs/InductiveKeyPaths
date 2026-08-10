#!/opt/homebrew/bin/bash
# when: you are wiring or debugging the scripting-language-policy gate (git-commit non-Swift
#   gate or the block-scripting-language-policy PreToolUse hook), or must verify a set of files
#   obeys the bash-5-shebang / JS-harness-only / no-other-interpreter policy before a commit.
# usage: check-scripting-language-policy.sh [file ...]   (no args → gate the tracked repo file set)
# portability: any
# approved: yes
set -euo pipefail
# check-scripting-language-policy.sh — the deterministic scripting-language-policy
# guard (Plan 2026-07-30-coding-standards-split, Phase 11 / D5).
#
# One policy, four facets, enforced over a set of files:
#   (a) bash-5 shebang — every tracked shell script (a *.sh, or an extension-less
#       file whose first line is a shebang naming bash/sh) MUST start with the brew
#       bash-5 shebang `#!/opt/homebrew/bin/bash`. Stock /bin/bash is 3.2.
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

# The brew bash-5 shebang every shell script must carry (CLAUDE.md hard rule).
readonly REQUIRED_SHEBANG='#!/opt/homebrew/bin/bash'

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

    # Facet (a): bash-5 shebang on every shell script (*.sh, or extension-less shell).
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
            fail "Missing bash-5 shebang — '$f' must start with '$REQUIRED_SHEBANG' (found: '${first:-<empty>}'). Stock /bin/bash is 3.2; see references/bash/01-ScriptDevelopment.md."
        fi
    fi
done

exit "$rc"
