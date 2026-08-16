# shellcheck shell=bash
# doctor-host.sh — the machine-state half of `harness doctor` (Rec E, B6). Sourced.
#
# These five checks are about the host, not the tree: the `PATH` route to `harness`,
# the plugin cache layout `harness exec` arm 3 reads, Grok's flat enable list, the
# emitter binary `sync` depends on, and the `.grok/` provenance stamp. Four of the
# five assert something §8 records as *empirical* or *internal* — a Claude Code
# upgrade that changes it must fail loudly here rather than silently resolve nothing.

# Rec E: whichever copy of `harness` PATH resolves first must be the installed core's.
# The order is undocumented (§8 caveat 1), so the assertion is on the winner, not on
# which one wins.
check_path() {
    local first ours core_manifest core_version mine
    begin_check path "the first harness on PATH is the installed core's"
    first="$(command -v harness 2>/dev/null)" || true
    if [ -z "$first" ]; then
        finding "no 'harness' on PATH — the ~/.local/bin symlink is the primary route (§8)"
        end_check
        return 0
    fi
    note "PATH resolves: $first"
    ours="$("$first" --version 2>/dev/null)" || ours=""
    mine="${HARNESS_CLI_VERSION:-}"
    [ -n "$mine" ] && [ "$ours" != "harness $mine" ] &&
        finding "PATH's harness reports '$ours'; this one is 'harness $mine'"
    core_manifest="$(_installed_pack_path core)/.claude-plugin/plugin.json"
    if [ ! -f "$core_manifest" ]; then
        note "core is not installed as a pack yet (pre-B7) — nothing to compare against"
        end_check
        return 0
    fi
    core_version="$(yq -r '.version // ""' "$core_manifest" 2>/dev/null)"
    [ -n "$core_version" ] && [ "$ours" != "harness $core_version" ] &&
        finding "PATH's harness is '$ours' but installed core is $core_version"
    end_check
}

# _installed_pack_path <pack> — the install path of a pack, or "" if not installed.
# Both of arm 3's sources, in arm 3's order.
_installed_pack_path() {
    local config="${CLAUDE_CONFIG_DIR:-$HOME/.claude}" state p
    state="$config/plugins/installed_plugins.json"
    if [ -f "$state" ] && command -v yq >/dev/null 2>&1; then
        # Keys are `<pack>@<marketplace>`; values are arrays of install records.
        p="$(yq -r ".plugins | to_entries[] | select(.key | test(\"^$1@\")) | .value[0].installPath" \
            "$state" 2>/dev/null | head -1)"
        [ -n "$p" ] && [ -d "$p" ] && {
            printf '%s\n' "$p"
            return 0
        }
    fi
    [ -d "$config/skills/$1" ] && printf '%s\n' "$config/skills/$1"
    return 0
}

# `harness exec` arm 3 reads two of Claude Code's internal files. §8 marks the layout
# *internal*: it is a layout, not a contract, so it gets an assertion.
check_cache_layout() {
    local config="${CLAUDE_CONFIG_DIR:-$HOME/.claude}" state version
    begin_check cache-layout "the plugin cache still matches harness exec arm 3 (§8)"
    state="$config/plugins/installed_plugins.json"
    if [ ! -f "$state" ]; then
        skip "no $state — nothing installed from a marketplace on this machine"
        end_check
        return 0
    fi
    if ! command -v yq >/dev/null 2>&1; then
        skip "yq absent; arm 3 needs it to read $state"
        end_check
        return 0
    fi
    version="$(yq -r '.version // ""' "$state" 2>/dev/null)"
    [ "$version" = "2" ] || finding "installed_plugins.json version is '$version', not 2"
    # Captured, not piped into `grep -q`: an early-exiting grep SIGPIPEs yq, and
    # `set -o pipefail` then reports the pipeline as failed even though it matched.
    [ -n "$(yq -r '.plugins[][].installPath // ""' "$state" 2>/dev/null)" ] ||
        finding "no .plugins[][].installPath in $state — arm 3's query returns nothing"
    [ -d "$config/plugins/cache" ] ||
        finding "$config/plugins/cache is missing — arm 3 resolves through it"
    end_check
}

# Grok has no `dependencies` field: packs are enabled one at a time in config.toml,
# so a pack whose dependency is not also enabled silently half-works (Rec E).
check_grok_deps() {
    local root="$1" config="${GROK_CONFIG:-$HOME/.grok/config.toml}" enabled pack dep
    begin_check grok-deps "every Grok-enabled pack has its dependencies enabled too"
    if [ ! -f "$config" ]; then
        skip "no $config"
        end_check
        return 0
    fi
    enabled="$(sed -n '/^\[plugins\]/,/^\[/p' "$config" |
        grep -oE '"[a-z0-9-]+"' | tr -d '"' | sort -u || true)"
    if [ -z "$enabled" ]; then
        note "no [plugins] enabled list yet — nothing to check"
        end_check
        return 0
    fi
    for pack in $enabled; do
        for dep in $(doctor_pack_deps "$root" "$pack"); do
            case " $(printf '%s' "$enabled" | tr '\n' ' ') " in
                *" $dep "*) ;;
                *) finding "grok enables '$pack' but not its dependency '$dep'" ;;
            esac
        done
    done
    end_check
}

# `sync` shells out to the emitter; if it does not build, sync cannot run.
check_emitter() {
    local root="$1" pkg="$1/.claude/WorkflowSpec" out
    begin_check emitter "workflow-emit builds and reports its version (Rec J)"
    if [ ! -f "$pkg/Package.swift" ]; then
        skip "no WorkflowSpec package at .claude/WorkflowSpec"
        end_check
        return 0
    fi
    if ! command -v swift >/dev/null 2>&1; then
        skip "swift not on PATH"
        end_check
        return 0
    fi
    if ! out="$(swift run --quiet -c release --package-path "$pkg" workflow-emit --version 2>&1)"; then
        finding "workflow-emit --version failed:"
        printf '%s\n' "$out" | tail -5 | sed 's/^/         /'
        end_check
        return 0
    fi
    note "$out"
    end_check
}

# --sync-drift: the pack version a repo's .grok/ was synced from, vs what is installed.
check_sync_drift() {
    local root="$1" stamp="$1/.grok/.harness-sync" pack want have
    begin_check sync-drift "each .grok/ stamp matches the installed pack (Rec B)"
    if [ ! -f "$stamp" ]; then
        skip "no $stamp — nothing has been synced into this repo yet"
        end_check
        return 0
    fi
    while IFS='=' read -r pack want; do
        case "$pack" in '' | '#'*) continue ;; esac
        have="$(yq -r '.version // ""' \
            "$(_installed_pack_path "$pack")/.claude-plugin/plugin.json" 2>/dev/null)"
        if [ -z "$have" ]; then
            warn "$pack was synced at $want but is not installed here"
        elif [ "$have" != "$want" ]; then
            finding "$pack: .grok/ synced from $want, installed is $have — run harness sync"
        fi
    done <"$stamp"
    end_check
}
