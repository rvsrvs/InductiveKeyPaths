#!/usr/bin/env bash
# when: you are implementing or debugging `harness exec` itself; every other caller reaches this
#   file through `harness exec <script>` on PATH, never by path.
# usage: harness-exec.sh [--which] <script> [args…]   (invoked by ../bin/harness)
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
# harness-exec.sh — resolve a script to the pack that owns it, and run it (Rec E, F10).
#
# Four arms, tried in order. The first two are working-tree mode and are not optional:
# B2 rewrites every cross-pack call site to `harness exec`, and the packs those calls
# name do not exist until B7. Without arms 1–2 the tree is unusable for the weeks in
# between — and they stay the way a pack is developed after extraction.
#
#   1. $HARNESS_DEV_ROOT     → <root>/.claude/scripts/, <root>/.claude/skills/*/scripts/
#   2. the enclosing git worktree → the same two directories
#   3. the installed pack set → each installPath in installed_plugins.json, plus every
#      ~/.claude/skills/*/ `@skills-dir` pack, /scripts/
#   4. fail, naming the pack that would have owned it
#
# Arm 3 reads ~/.claude/plugins/installed_plugins.json, which is Claude Code's own
# internal state file — a layout, not a contract (§8). It is read with mikefarah `yq`,
# which parses JSON natively, so no `jq` dependency is added (§10.1). B6's
# `harness doctor` asserts the layout so a Claude Code upgrade fails loudly instead of
# silently resolving nothing. `@skills-dir` packs are absent from that file (B5), so
# arm 3 scans the skills directory as a second source — see search_installed.
#
# Ownership for arm 4's message comes from ../harness/script-owners.yaml. That map is
# provisional until B7/B10 assign every script to a pack; a script it does not list
# fails with "no pack declares ownership", which is the honest answer.

SELF_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly SELF_DIR
readonly OWNERS_FILE="${SELF_DIR}/../harness/script-owners.yaml"
readonly MARKETPLACE="${HARNESS_MARKETPLACE:-harness}"

RESOLVED=""
RESOLVED_ARM=""

usage() {
    cat <<'USAGE'
usage: harness exec [--which|--path] <script> [args…]

  <script>    a script name, with or without the .sh suffix; may carry a
              subdirectory (e.g. lib/wiki-root.sh) for a library that is
              sourced rather than run
  --which     print the resolved path and the arm that produced it, and do not run it
  --path      print the resolved path alone, and do not run it — the form a
              caller substitutes into `source "$(harness exec --path lib/x.sh)"`
USAGE
}

# Candidate file names for a requested script: as given, and with .sh appended.
candidate_names() {
    local name="$1"
    printf '%s\n' "$name"
    [ "${name%.sh}" = "$name" ] && printf '%s.sh\n' "$name"
    return 0
}

# Search one repository-shaped root: .claude/scripts/, then .claude/skills/*/scripts/.
# Prints the path and returns 0 on the first hit.
search_root() {
    local root="$1" name="$2" n p
    while IFS= read -r n; do
        p="$root/.claude/scripts/$n"
        [ -f "$p" ] && {
            printf '%s\n' "$p"
            return 0
        }
        for p in "$root"/.claude/skills/*/scripts/"$n"; do
            [ -f "$p" ] && {
                printf '%s\n' "$p"
                return 0
            }
        done
    done < <(candidate_names "$name")
    return 1
}

# Search the installed pack set. Two sources, because Claude Code has two:
#
#   a. ~/.claude/plugins/installed_plugins.json — packs installed from a marketplace.
#   b. ~/.claude/skills/<name>/ — `@skills-dir` packs, scaffolded by `claude plugin
#      init` and auto-loaded with no marketplace at all. B5 established (2026-08-16)
#      that these do NOT appear in installed_plugins.json: `claude plugin list` prints
#      them in a separate "Skills-directory plugins" section, discovered by scanning
#      the directory for `.claude-plugin/plugin.json`. They are the pack dev loop, so
#      arm 3 must see them or a pack under development is invisible to every call site
#      that was rewritten to `harness exec`.
#
# Marketplace installs are searched first: once a pack is really installed, that copy
# is the one the rest of the session is running.
search_installed() {
    local name="$1" install_path n p manifest
    local config="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
    local state="$config/plugins/installed_plugins.json"

    if [ -f "$state" ] && command -v yq >/dev/null 2>&1; then
        while IFS= read -r install_path; do
            [ -n "$install_path" ] || continue
            while IFS= read -r n; do
                p="$install_path/scripts/$n"
                [ -f "$p" ] && {
                    printf '%s\n' "$p"
                    return 0
                }
            done < <(candidate_names "$name")
        done < <(yq -r '.plugins[][].installPath // ""' "$state" 2>/dev/null)
    fi

    for manifest in "$config"/skills/*/.claude-plugin/plugin.json; do
        [ -f "$manifest" ] || continue
        install_path="${manifest%/.claude-plugin/plugin.json}"
        while IFS= read -r n; do
            p="$install_path/scripts/$n"
            [ -f "$p" ] && {
                printf '%s\n' "$p"
                return 0
            }
        done < <(candidate_names "$name")
    done
    return 1
}

# The pack that would have owned a script, per the provisional ownership map.
owning_pack() {
    local name="$1" key
    [ -f "$OWNERS_FILE" ] || return 1
    command -v yq >/dev/null 2>&1 || return 1
    key="${name%.sh}.sh"
    yq -r ".owners.\"${key}\" // \"\"" "$OWNERS_FILE" 2>/dev/null | grep -v '^$'
}

resolve() {
    local name="$1" hit

    if [ -n "${HARNESS_DEV_ROOT:-}" ] && hit="$(search_root "$HARNESS_DEV_ROOT" "$name")"; then
        RESOLVED="$hit"
        RESOLVED_ARM="1 (\$HARNESS_DEV_ROOT)"
        return 0
    fi

    local top
    if top="$(git rev-parse --show-toplevel 2>/dev/null)" && [ -n "$top" ] &&
        hit="$(search_root "$top" "$name")"; then
        RESOLVED="$hit"
        RESOLVED_ARM="2 (enclosing worktree $top)"
        return 0
    fi

    if hit="$(search_installed "$name")"; then
        RESOLVED="$hit"
        RESOLVED_ARM="3 (installed pack set)"
        return 0
    fi

    return 1
}

fail_unresolved() {
    local name="$1" pack
    {
        echo "harness exec: cannot resolve '$name'."
        if pack="$(owning_pack "$name")" && [ -n "$pack" ]; then
            echo "  It is owned by the '$pack' pack, which is not installed here."
            echo "  Install it:  claude plugin install ${pack}@${MARKETPLACE}"
        else
            echo "  No pack declares ownership of it (${OWNERS_FILE##*/})."
        fi
        echo "  Searched:"
        echo "    arm 1  \$HARNESS_DEV_ROOT=${HARNESS_DEV_ROOT:-<unset>}"
        echo "    arm 2  enclosing worktree: $(git rev-parse --show-toplevel 2>/dev/null || echo '<not in a git worktree>')"
        echo "    arm 3  installed pack set: ${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/installed_plugins.json"
    } >&2
    return 1
}

# Hand off to the resolved script. Not every checked-in script carries the execute bit
# (a pack ships files, not modes), so fall back to the bash 5 this process is already
# running under rather than failing with "Permission denied" on a runnable script.
run_resolved() {
    if [ -x "$RESOLVED" ]; then
        exec "$RESOLVED" "$@"
    fi
    exec "${BASH:-/usr/bin/env bash}" "$RESOLVED" "$@"
}

main() {
    local which=0 path_only=0 name

    while [ $# -gt 0 ]; do
        case "$1" in
            --which)
                which=1
                shift
                ;;
            --path)
                path_only=1
                shift
                ;;
            --help | -h)
                usage
                return 0
                ;;
            --)
                shift
                break
                ;;
            *) break ;;
        esac
    done

    if [ $# -eq 0 ]; then
        usage >&2
        return 2
    fi
    name="$1"
    shift

    resolve "$name" || fail_unresolved "$name" || return 1

    [ "$which" -eq 1 ] && {
        echo "$RESOLVED  (arm $RESOLVED_ARM)"
        return 0
    }
    [ "$path_only" -eq 1 ] && {
        echo "$RESOLVED"
        return 0
    }

    run_resolved "$@"
}

main "$@"
