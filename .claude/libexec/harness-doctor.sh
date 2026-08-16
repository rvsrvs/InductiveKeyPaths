#!/usr/bin/env bash
# when: you are implementing or debugging `harness doctor` itself; every other caller reaches
#   this file as `harness doctor [--cycles|--sync-drift|…]` on PATH, never by path.
# usage: harness-doctor.sh [--cycles|--sync-drift|--cross-pack-ref|…] [--strict] [--list] [root]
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
# harness-doctor.sh — the aggregate health check for the pack set (Rec E, B6).
#
# `doctor` is an aggregate, not new logic: `check-portability.sh`, `check-workflow-parity.sh`,
# a dangling-reference sweep, an invocation check and the cycle check, plus the five
# assertions §8 asks for on mechanisms it records as empirical or internal. Where a gate
# script owns a rule, doctor runs that script.
#
# Modes. With no check flag it runs every check and exits non-zero if any produced a fatal
# finding. With one or more check flags it runs exactly those — `harness doctor --cycles` is
# the form B1's work is defended by, and the form a gate wires in.
#
# EXEMPTION, same one bin/harness carries: this file's `doctor_root` uses `git rev-parse
# --show-toplevel`, because that call *is* `harness exec` resolution arm 2. `check_toplevel`
# exempts `.claude/bin/harness` and `.claude/libexec/` by name, and nothing else.

SELF_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SELF_DIR

# shellcheck source-path=SCRIPTDIR source=lib/doctor-lib.sh
source "$SELF_DIR/lib/doctor-lib.sh"
# shellcheck source-path=SCRIPTDIR source=lib/doctor-graph.sh
source "$SELF_DIR/lib/doctor-graph.sh"
# shellcheck source-path=SCRIPTDIR source=lib/doctor-hygiene.sh
source "$SELF_DIR/lib/doctor-hygiene.sh"
# shellcheck source-path=SCRIPTDIR source=lib/doctor-host.sh
source "$SELF_DIR/lib/doctor-host.sh"

# The registry. One row per check: <flag> <function> <one-line what>.
CHECKS=(
    "cycles|check_cycles|cross-pack edges vs the declared pack DAG"
    "cross-pack-ref|check_cross_pack_ref|resource refs crossing a pack boundary (F3)"
    "dangling|check_dangling|every .claude/… path a skill names exists"
    "qualified|check_qualified|cross-pack skill names carry their <pack>: prefix"
    "interpreter|check_interpreter|no shell file hardcodes its interpreter (F6)"
    "toplevel|check_toplevel|no pack artifact uses rev-parse --show-toplevel (F10)"
    "relocatable|check_relocatable|portable-declared artifacts are relocatable (F3)"
    "parity|check_parity|JS and Rhai workflow metadata agree"
    "invocation|check_invocation|every skill declares tier, pack and invocation"
    "path|check_path|the first harness on PATH is the installed core's (§8)"
    "cache-layout|check_cache_layout|the plugin cache still matches arm 3 (§8)"
    "grok-deps|check_grok_deps|Grok-enabled packs have their dependencies enabled"
    "emitter|check_emitter|workflow-emit builds and reports its version"
    "sync-drift|check_sync_drift|.grok/ provenance stamp vs the installed pack"
)

usage() {
    local row
    cat <<'USAGE'
usage: harness doctor [<check-flag>…] [--strict] [<root>]

With no check flag, every check runs. With one or more, only those run.

checks:
USAGE
    for row in "${CHECKS[@]}"; do
        printf '  --%-16s %s\n' "${row%%|*}" "${row##*|}"
    done
    cat <<'USAGE'

  --strict           promote every WARN to a fatal finding
  --list             print the check ids, one per line, and exit
  <root>             the tree to inspect; defaults to $HARNESS_DEV_ROOT, else the
                     enclosing git worktree

exit: 0 clean · 1 findings · 2 usage
USAGE
}

# check_flag <name> — the function for a check id, or "" if unknown.
check_fn() {
    local row
    for row in "${CHECKS[@]}"; do
        [ "${row%%|*}" = "$1" ] && {
            row="${row#*|}"
            printf '%s\n' "${row%%|*}"
            return 0
        }
    done
    return 1
}

main() {
    local -a selected=()
    local root="" fn arg

    for arg in "$@"; do
        case "$arg" in
            --help | -h)
                usage
                return 0
                ;;
            --list)
                printf '%s\n' "${CHECKS[@]}" | cut -d'|' -f1
                return 0
                ;;
            --strict) DOCTOR_STRICT=1 ;;
            --*)
                if fn="$(check_fn "${arg#--}")"; then
                    selected+=("$fn")
                else
                    echo "harness doctor: unknown flag '$arg'" >&2
                    usage >&2
                    return 2
                fi
                ;;
            *) root="$arg" ;;
        esac
    done

    [ -n "$root" ] || root="$(doctor_root)"
    if [ -z "$root" ] || [ ! -d "$root/.claude" ]; then
        echo "harness doctor: no .claude tree at '${root:-<unresolved>}'" >&2
        return 2
    fi
    root="$(cd "$root" && pwd)"

    if [ "${#selected[@]}" -eq 0 ]; then
        while IFS= read -r fn; do selected+=("$fn"); done < <(printf '%s\n' "${CHECKS[@]}" | cut -d'|' -f2)
    fi

    printf 'harness doctor — %s\n\n' "$root"
    for fn in "${selected[@]}"; do "$fn" "$root"; done

    printf '%d finding(s), %d warning(s)\n' "$DOCTOR_FINDINGS" "$DOCTOR_WARNINGS"
    [ "$DOCTOR_FINDINGS" -eq 0 ] || return 1
    return 0
}

main "$@"
