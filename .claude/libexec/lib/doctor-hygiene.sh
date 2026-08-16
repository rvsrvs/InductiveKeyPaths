# shellcheck shell=bash
# doctor-hygiene.sh — the tree-hygiene half of `harness doctor` (Rec E, B6). Sourced.
#
# Five checks, four of them delegating to a script that already exists. `doctor` is an
# aggregate, not new logic (B6): where a gate script owns a rule, doctor runs it and
# reports its verdict rather than re-implementing it, so the two can never disagree.

# No tracked shell file may carry a hardcoded interpreter in its shebang (F6). The
# rule is about line 1 only: the bash-5 guard preamble that B0 put in all 265 files
# *does* name both Homebrew prefixes, deliberately, as a fallback probe after
# `command -v -a bash` — that is the fix, not the defect.
check_interpreter() {
    local root="$1" f first n=0
    begin_check interpreter "no tracked shell file hardcodes its interpreter (F6)"
    while IFS= read -r f; do
        [ -f "$root/$f" ] || continue
        first="$(head -1 "$root/$f")"
        case "$first" in
            '#!'*) ;;
            *) continue ;;
        esac
        n=$((n + 1))
        [ "$first" = '#!/usr/bin/env bash' ] ||
            finding "$f: shebang is '$first', not '#!/usr/bin/env bash'"
    done < <(git -C "$root" ls-files -- '*.sh' '.claude/hooks/*' '.claude/bin/*' 2>/dev/null)
    note "$n shebangs inspected"
    end_check
}

# No artifact that leaves the repo may resolve resources through the worktree (F10).
# `bin/harness` and `libexec/harness-exec.sh` are exempt by name: that call *is*
# resolution arm 2, and the exemption is written down in both files.
check_toplevel() {
    local root="$1" f
    begin_check toplevel "no pack artifact resolves through rev-parse --show-toplevel (F10)"
    while IFS= read -r f; do
        case "$f" in
            .claude/bin/harness | .claude/libexec/* | .claude/skills/*/tests/*) continue ;;
        esac
        finding "$f still resolves through the enclosing worktree"
    done < <(git -C "$root" grep -l 'rev-parse --show-toplevel' -- \
        '.claude/skills/*/SKILL.md' '.claude/skills/*/scripts' '.claude/skills/*/references' 2>/dev/null)
    end_check
}

# check-portability.sh is the classifier; doctor consumes it rather than repeating it.
# Only a *declared* portable artifact can fail: an undeclared one that derives
# RELOCATABLE=no is a fact about the tree, not a defect (F3 — relocatability is
# derived, scope is declared).
check_relocatable() {
    local root="$1" cp="$1/.claude/scripts/check-portability.sh" md dir n=0 bad=0
    begin_check relocatable "portable-declared artifacts really are relocatable (F3)"
    if [ ! -f "$cp" ]; then
        skip "check-portability.sh not found at .claude/scripts/"
        end_check
        return 0
    fi
    for md in "$root"/.claude/skills/*/SKILL.md; do
        grep -qE '^portable:[[:space:]]*true' "$md" || continue
        dir="${md%/SKILL.md}"
        n=$((n + 1))
        "${BASH:-bash}" "$cp" "$dir" >/dev/null 2>&1 || {
            bad=$((bad + 1))
            finding "${dir##*/} declares portable: true but derives RELOCATABLE=no"
        }
    done
    note "$n portable-declared skills, $bad contradicted"
    end_check
}

# The JS/Rhai parity gate, run as-is.
check_parity() {
    local root="$1" gate="$1/.claude/scripts/check-workflow-parity.sh" out
    begin_check parity "JS and Rhai workflow metadata agree"
    if [ ! -f "$gate" ]; then
        skip "check-workflow-parity.sh not found"
        end_check
        return 0
    fi
    # Run under this bash rather than exec'ing: a checked-in script need not carry
    # the execute bit (a pack ships files, not modes) — the same reason
    # `harness exec` falls back to $BASH.
    if ! out="$(cd "$root" && "${BASH:-bash}" "$gate" 2>&1)"; then
        finding "check-workflow-parity.sh failed:"
        printf '%s\n' "$out" | sed 's/^/         /'
    fi
    end_check
}

# B3 put three axes on all 71 skills; without an enforcer the 72nd arrives without them.
check_invocation() {
    local root="$1" skill md axis n=0
    begin_check invocation "every skill declares tier, pack and invocation (Rec C)"
    while IFS= read -r skill; do
        md="$root/.claude/skills/$skill/SKILL.md"
        n=$((n + 1))
        for axis in tier pack invocation; do
            grep -qE "^  $axis:[[:space:]]*[a-z]" "$md" ||
                finding "$skill/SKILL.md has no metadata.$axis"
        done
    done < <(doctor_skill_names "$root")
    note "$n skills inspected"
    end_check
}
