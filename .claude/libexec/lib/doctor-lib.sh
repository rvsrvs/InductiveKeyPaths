# shellcheck shell=bash
# doctor-lib.sh — shared state for `harness doctor` (Rec E, B6). Sourced, never run.
#
# Every check is a shell function named `check_<id>` that calls `finding` for each
# thing it does not like and returns 0 regardless; the driver decides the exit code
# from the accumulated findings. A check that cannot run (a tool is absent, a file
# the check reads does not exist) calls `skip` and is reported as `n/a`, never as a
# pass — "the check did not run" and "the check passed" must not look alike.
#
# Severity: `finding` is fatal, `warn` is not. The split exists because two of B6's
# checks describe work that later steps do (CROSS_PACK_REF is driven to zero by
# B7–B10) and a doctor that is red for six weeks is a doctor nobody runs. `--strict`
# promotes every warning to a finding.

DOCTOR_FINDINGS=0
DOCTOR_WARNINGS=0
DOCTOR_STRICT=0
DOCTOR_CHECK_FINDINGS=0
DOCTOR_STATUS=""

# The tree the checks read. Arm 2 of `harness exec`'s resolution, and the same
# exemption applies: `doctor` is `harness`'s own code, so it may name the worktree.
doctor_root() {
    if [ -n "${HARNESS_DEV_ROOT:-}" ]; then
        printf '%s\n' "$HARNESS_DEV_ROOT"
        return 0
    fi
    git rev-parse --show-toplevel 2>/dev/null
}

# begin_check <id> <headline> — open a check's section.
begin_check() {
    DOCTOR_CHECK_FINDINGS=0
    printf '%s\n' "── $1: $2"
}

# finding <message> — a fatal defect in the tree under test.
finding() {
    DOCTOR_FINDINGS=$((DOCTOR_FINDINGS + 1))
    DOCTOR_CHECK_FINDINGS=$((DOCTOR_CHECK_FINDINGS + 1))
    printf '   FAIL  %s\n' "$1"
}

# warn <message> — a defect that a later step owns; fatal only under --strict.
warn() {
    if [ "$DOCTOR_STRICT" -eq 1 ]; then
        finding "$1"
        return 0
    fi
    DOCTOR_WARNINGS=$((DOCTOR_WARNINGS + 1))
    printf '   WARN  %s\n' "$1"
}

# note <message> — evidence, never a verdict.
note() { printf '         %s\n' "$1"; }

# skip <why> — the check could not run. Distinct from passing.
skip() {
    DOCTOR_STATUS="n/a"
    printf '   n/a   %s\n' "$1"
}

# end_check — print the section verdict.
end_check() {
    if [ "$DOCTOR_STATUS" = "n/a" ]; then
        DOCTOR_STATUS=""
        printf '\n'
        return 0
    fi
    if [ "$DOCTOR_CHECK_FINDINGS" -eq 0 ]; then
        printf '   ok\n'
    fi
    printf '\n'
}

# doctor_skill_pack <root> <skill-name> — the pack a skill declares (B3's axis).
doctor_skill_pack() {
    local md="$1/.claude/skills/$2/SKILL.md"
    [ -f "$md" ] || return 1
    sed -n 's/^  pack:[[:space:]]*//p' "$md" | head -1
}

# doctor_skill_names <root> — every skill directory name, one per line.
doctor_skill_names() {
    local d
    for d in "$1"/.claude/skills/*/; do
        [ -f "$d/SKILL.md" ] || continue
        d="${d%/}"
        printf '%s\n' "${d##*/}"
    done
}

# doctor_pack_deps <root> <pack> — the packs <pack> declares a direct dependency on.
doctor_pack_deps() {
    local graph="$1/.claude/harness/pack-graph.yaml"
    [ -f "$graph" ] || return 1
    command -v yq >/dev/null 2>&1 || return 1
    yq -r ".packs.\"$2\"[]" "$graph" 2>/dev/null
}

# doctor_pack_depends_on <root> <pack> <candidate> — 0 when <pack> depends on
# <candidate> transitively. Breadth-first over the declared graph; the graph is
# small and shallow, so the cost of re-walking it per edge does not matter.
doctor_pack_depends_on() {
    local root="$1" pack="$2" want="$3" frontier next seen=" " p d
    frontier="$pack"
    while [ -n "$frontier" ]; do
        next=""
        for p in $frontier; do
            case "$seen" in *" $p "*) continue ;; esac
            seen="$seen$p "
            for d in $(doctor_pack_deps "$root" "$p"); do
                [ "$d" = "$want" ] && return 0
                next="$next $d"
            done
        done
        frontier="$next"
    done
    return 1
}
