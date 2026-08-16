# shellcheck shell=bash
# doctor-graph.sh — the pack-graph half of `harness doctor` (Rec E, B6). Sourced.
#
# Three checks over the cross-pack edge set: `cycles`, `dangling` and `qualified`.
#
# WHAT COUNTS AS AN EDGE, and why the two surfaces differ. F9 defines the edge set as
# "every `.claude/skills/<name>` reference across all 71 SKILL.md files", plus the
# executable calls B1 rewrote to `harness exec`. That is the *invocation* surface — a
# skill naming another skill's script or its SKILL.md — and it is what `--cycles`
# treats as fatal. References buried in a skill's `references/` and `tests/` subtrees
# are the same coupling but are not the same contract: B1 did not touch them and
# B7–B10 resolve them pack by pack as each extraction rewrites its own tree. They are
# enumerated as CROSS_PACK_REF warnings so the count is visible and shrinking, and
# `--strict` makes them fatal for whoever wants that gate today.

# doctor_edges <root> <deep> — emit `srcpack<TAB>dstpack<TAB>kind<TAB>detail` lines.
# <deep> = 0 for the SKILL.md + `harness exec` surface, 1 for the whole skill tree.
doctor_edges() {
    local root="$1" deep="$2" skill dir sp
    while IFS= read -r skill; do
        dir="$root/.claude/skills/$skill"
        sp="$(doctor_skill_pack "$root" "$skill")" || continue
        [ -n "$sp" ] || continue
        _edges_by_path "$root" "$dir" "$skill" "$sp" "$deep"
        [ "$deep" -eq 0 ] && _edges_by_exec "$root" "$dir" "$skill" "$sp"
    done < <(doctor_skill_names "$root")
}

# Path references: `.claude/skills/<name>` naming a skill in another pack.
_edges_by_path() {
    local root="$1" dir="$2" skill="$3" sp="$4" deep="$5" target tp scope
    scope="$dir/SKILL.md"
    [ "$deep" -eq 1 ] && scope="$dir"
    while IFS= read -r target; do
        [ "$target" = "$skill" ] && continue
        tp="$(doctor_skill_pack "$root" "$target")" || continue
        [ -n "$tp" ] && [ "$tp" != "$sp" ] &&
            printf '%s\t%s\tpath\t%s -> %s\n' "$sp" "$tp" "$skill" "$target"
    done < <(grep -rhoE '\.claude/skills/[a-z0-9-]+' "$scope" 2>/dev/null |
        sed 's|.*/||' | sort -u)
    return 0
}

# Executable references: `harness exec <script>` whose owner pack differs. The owner
# map is script-owners.yaml, the same file arm 4 of `harness exec` reads.
_edges_by_exec() {
    local root="$1" dir="$2" skill="$3" sp="$4" script tp
    local owners="$root/.claude/harness/script-owners.yaml"
    [ -f "$owners" ] && command -v yq >/dev/null 2>&1 || return 0
    while IFS= read -r script; do
        tp="$(yq -r ".owners.\"$script\" // \"\"" "$owners" 2>/dev/null)"
        [ -n "$tp" ] && [ "$tp" != "$sp" ] &&
            printf '%s\t%s\texec\t%s -> %s\n' "$sp" "$tp" "$skill" "$script"
    done < <(grep -rhoE 'harness exec (--which |--path )?[a-z0-9/._-]+\.sh' "$dir" 2>/dev/null |
        awk '{print $NF}' | sort -u)
    return 0
}

# --cycles: no observed edge may point into a pack the source sits above.
check_cycles() {
    local root="$1" sp tp kind detail seen=" "
    begin_check cycles "the cross-pack edge set is consistent with pack-graph.yaml"
    if ! doctor_pack_deps "$root" core >/dev/null 2>&1; then
        skip "pack-graph.yaml unreadable (is yq installed?)"
        end_check
        return 0
    fi
    _check_declared_graph_acyclic "$root"
    while IFS=$'\t' read -r sp tp kind detail; do
        if doctor_pack_depends_on "$root" "$tp" "$sp"; then
            finding "inversion: $sp -> $tp ($kind: $detail) — $tp depends on $sp"
        fi
        case "$seen" in *" $sp>$tp "*) continue ;; esac
        seen="$seen$sp>$tp "
    done < <(doctor_edges "$root" 0)
    [ "$DOCTOR_CHECK_FINDINGS" -eq 0 ] &&
        note "$(($(printf '%s' "$seen" | wc -w))) distinct cross-pack edges, none inverted"
    end_check
}

# The declared graph is data; a typo in it could make it cyclic on its own.
_check_declared_graph_acyclic() {
    local root="$1" pack
    for pack in $(yq -r '.packs | keys | .[]' "$root/.claude/harness/pack-graph.yaml" 2>/dev/null); do
        doctor_pack_depends_on "$root" "$pack" "$pack" &&
            finding "pack-graph.yaml is cyclic: '$pack' transitively depends on itself"
    done
    return 0
}

# The deep surface, reported so the extraction steps can watch it shrink.
check_cross_pack_ref() {
    local root="$1" sp tp kind detail n=0
    begin_check cross-pack-ref "resource references that cross a pack boundary (F3)"
    while IFS=$'\t' read -r sp tp kind detail; do
        warn "CROSS_PACK_REF $sp -> $tp ($kind: $detail)"
        n=$((n + 1))
    done < <(comm -13 <(doctor_edges "$root" 0 | sort -u) <(doctor_edges "$root" 1 | sort -u))
    [ "$n" -eq 0 ] && note "no reference outside the invocation surface"
    note "B7–B10 drive this to zero, one pack at a time; --strict makes it fatal"
    end_check
}

# Every `.claude/…` path a skill names must exist. The sweep B1 step 5/6 pre-cleared.
check_dangling() {
    local root="$1" skill ref
    begin_check dangling "every .claude/… path a skill names exists"
    while IFS= read -r skill; do
        while IFS= read -r ref; do
            [ -e "$root/$ref" ] && continue
            # `.claude/skills/<pack>:<name>` never exists on disk — that is an
            # address, not a path, and check_qualified owns it. An ALL-CAPS or
            # angle-bracketed segment is a template slot (`.claude/skills/SKILL/…`),
            # not a claim that a file is there.
            case "$ref" in
                *:* | *'<'* | *'*'* | *'{'*) continue ;;
                */[A-Z][A-Z0-9_]*/*) continue ;;
            esac
            finding "$skill/SKILL.md names $ref, which does not exist"
        done < <(grep -rhoE '\.claude/(skills|scripts|workflows|emitters|schemas)/[A-Za-z0-9/._-]+' \
            "$root/.claude/skills/$skill/SKILL.md" 2>/dev/null | sed 's/[.,:;)]*$//' | sort -u)
    done < <(doctor_skill_names "$root")
    end_check
}

# B3 qualified every cross-pack skill *name*; this is the enforcer (SR-B7).
# A bare backticked name that belongs to another pack is unqualified — after
# extraction it addresses nothing.
check_qualified() {
    local root="$1" skill sp name tp
    begin_check qualified "cross-pack skill names carry their <pack>: prefix"
    while IFS= read -r skill; do
        sp="$(doctor_skill_pack "$root" "$skill")" || continue
        while IFS= read -r name; do
            [ "$name" = "$skill" ] && continue
            tp="$(doctor_skill_pack "$root" "$name")" || continue
            [ -z "$tp" ] || [ "$tp" = "$sp" ] || [ "$tp" = project ] && continue
            warn "$skill/SKILL.md says \`$name\`; after extraction that is \`$tp:$name\`"
        done < <(_bare_skill_names "$root/.claude/skills/$skill/SKILL.md")
    done < <(doctor_skill_names "$root")
    end_check
}

# Backticked bare tokens only — the same surface B3's sweep rewrote. A name inside a
# path (`.claude/skills/x`) or already qualified (`meta:x`) is not a bare name.
_bare_skill_names() {
    # shellcheck disable=SC2016  # the backticks are literal markdown, not a subshell.
    grep -ohE '`[a-z][a-z0-9-]+`' "$1" 2>/dev/null | tr -d '`' | sort -u
}
