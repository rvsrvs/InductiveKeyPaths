# shellcheck shell=bash
# sync-lib.sh — pack discovery, the write-scope fence and the plan buffer for
# `harness sync` (Rec B, Rec E, B6). Sourced, never run.
#
# `sync` is `portable-pack`'s deploy machinery retargeted, and these are the three parts
# of it that carry over unchanged in shape: a manifest walk (here: the pack set), a
# write-scope fence (a target outside the sanctioned roots aborts the whole run rather
# than being skipped), and a provenance stamp.
#
# THE PLAN BUFFER. Every job appends `action<TAB>target<TAB>note` to SYNC_PLAN instead of
# writing. `--dry-run` prints the buffer; a real run replays it. One code path decides
# what happens, so the dry run cannot drift from the thing it predicts — which is the
# only property that makes a dry run worth having.

SYNC_PLAN=""
# shellcheck disable=SC2034  # read and set by harness-sync.sh, which sources this file.
SYNC_DRY=1
SYNC_ERRORS=0

# sync_plan <action> <target> <note> — record one intended write.
sync_plan() {
    SYNC_PLAN="${SYNC_PLAN}$1	$2	$3
"
}

sync_error() {
    SYNC_ERRORS=$((SYNC_ERRORS + 1))
    printf 'harness sync: %s\n' "$1" >&2
}

# sync_fence <repo> <target> — 0 when <target> is somewhere sync is allowed to write.
#
# Four roots, and no others: the repo's .grok/ tree, the repo's generated executable
# index, the repo's .githooks/, and ~/.grok/workflows/ for user-scope packs. A pack that
# tries to write anywhere else is not a pack this tool will install.
sync_fence() {
    local repo="$1" t="$2"
    case "$t" in
        "$repo/.grok/"* | "$repo/.githooks/"* | "$repo/.claude/scripts/INDEX.md") return 0 ;;
        "${HOME}/.grok/workflows/"*) return 0 ;;
    esac
    return 1
}

# sync_packs <repo> — emit `name<TAB>scope<TAB>root` for every pack in play.
#
# Three sources, in `harness exec` arm order, so `sync` and `exec` can never disagree
# about what is installed:
#   a. marketplace installs, from installed_plugins.json
#   b. ~/.claude/skills/<name>/ `@skills-dir` packs (the pack dev loop)
#   c. the working tree itself, which IS the pack set before B7 extracts it — without
#      this, `sync` does nothing at all until the first extraction lands.
sync_packs() {
    local repo="$1" config="${CLAUDE_CONFIG_DIR:-$HOME/.claude}" state manifest name root scope
    state="$config/plugins/installed_plugins.json"
    # The key is `<pack>@<marketplace>` and the value is an ARRAY of install records,
    # each carrying its own `scope` — so scope is read from Claude Code's own state
    # rather than inferred, and "Grok follows Claude" is literal.
    if [ -f "$state" ] && command -v yq >/dev/null 2>&1; then
        while IFS=$'\t' read -r name scope root; do
            [ -n "$name" ] && [ -d "$root" ] &&
                printf '%s\t%s\t%s\n' "${name%%@*}" "${scope:-user}" "$root"
        done < <(yq -r '.plugins | to_entries[] | [.key, .value[0].scope, .value[0].installPath] | @tsv' \
            "$state" 2>/dev/null)
    fi
    for manifest in "$config"/skills/*/.claude-plugin/plugin.json; do
        [ -f "$manifest" ] || continue
        root="${manifest%/.claude-plugin/plugin.json}"
        name="${root##*/}"
        printf '%s\t%s\t%s\n' "$name" "$(sync_scope "$repo" "$name")" "$root"
    done
    [ -d "$repo/.claude" ] && printf '%s\t%s\t%s\n' "working-tree" "project" "$repo/.claude"
    return 0
}

# sync_scope <repo> <pack> — `project` when the repo's settings enable it by name,
# else `user`. "Grok follows Claude" (§5.1): the scope a pack syncs at is the scope
# Claude installed it at, and enabledPlugins is where a project says so.
sync_scope() {
    local settings="$1/.claude/settings.json"
    [ -f "$settings" ] || {
        printf 'user\n'
        return 0
    }
    if grep -qE "\"$2(@[a-z0-9-]+)?\"[[:space:]]*:[[:space:]]*true" "$settings" 2>/dev/null; then
        printf 'project\n'
    else
        printf 'user\n'
    fi
}

# sync_pack_version <root> — the pack's declared version, or "0.0.0" for the tree.
sync_pack_version() {
    local manifest="$1/.claude-plugin/plugin.json"
    if [ -f "$manifest" ] && command -v yq >/dev/null 2>&1; then
        yq -r '.version // "0.0.0"' "$manifest" 2>/dev/null
        return 0
    fi
    printf '0.0.0\n'
}

# sync_grok_dir <repo> <scope> — where a pack of that scope's Grok workflows land.
sync_grok_dir() {
    case "$2" in
        project) printf '%s/.grok/workflows\n' "$1" ;;
        *) printf '%s/.grok/workflows\n' "$HOME" ;;
    esac
}

# sync_apply <repo> — replay the plan. Every target is fenced again here, not only when
# it was planned: the fence is a safety property, so it is checked at the write.
sync_apply() {
    local repo="$1" action target note
    while IFS=$'\t' read -r action target note; do
        [ -n "$action" ] || continue
        if ! sync_fence "$repo" "$target"; then
            sync_error "write-scope fence: refusing to write '$target'"
            return 1
        fi
        mkdir -p "$(dirname "$target")"
        case "$action" in
            mkdir) mkdir -p "$target" ;;
            emit) sync_emit_file "$target" "$note" || return 1 ;;
            copy) cp "$note" "$target" ;;
            concat) sync_concat_file "$target" "$note" ;;
            stamp) printf '%s\n' "${note//:/$'\n'}" >"$target" ;;
            config) git -C "$repo" config core.hooksPath "$note" ;;
            *) sync_error "unknown plan action '$action'" ;;
        esac
    done <<<"$SYNC_PLAN"
    return 0
}
