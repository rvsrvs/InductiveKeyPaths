#!/usr/bin/env bash
# when: you are implementing or debugging `harness pack` itself; every other caller reaches
#   this file as `harness pack split …` on PATH, never by path.
# usage: harness-pack.sh split [--dry-run] <path-glob>… <newrepo>   (invoked by ../bin/harness)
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
# harness-pack.sh — `harness pack split`, the extraction primitive (Rec E, Rec F, B6).
#
# WHY filter-repo AND NOT subtree. A pack spans multiple NON-ADJACENT directories:
# `knowledge` is `skills/wiki-*`, `skills/obsidian-*`, `scripts/wiki-*.sh` and
# `workflows/wiki-audit.js`. `git subtree split -P <prefix>` takes exactly one prefix and
# is therefore the wrong tool (Rec F). `git filter-repo` takes repeated `--path-glob`
# args, so `split` shells out to it — this file is a wrapper, not a reimplementation.
#
# WHY A CLONE. Rec F: "work on a clone per pack, never the live repo". `filter-repo`
# rewrites history in place and refuses to run on a repo with a remote unless forced;
# doing that to the live worktree would destroy it. So `split` clones first, always,
# and every rewrite happens inside <newrepo>.
#
# THE `.claude/` STRIP. In the working tree a pack lives under `.claude/`; in its own
# repo the pack IS the root (`skills/`, `scripts/`, `workflows/`, `.claude-plugin/`).
# A glob is therefore written pack-relative — `skills/wiki-*` — and this script prefixes
# `.claude/` for the match and renames it away in the same pass.
#
# Only `split` is implemented. `add`, `rm` and `list` are on Rec E's surface and are not
# in B6's scope; they fail loudly rather than silently doing nothing.

readonly CLAUDE_PREFIX=".claude/"

usage() {
    cat <<'USAGE'
usage: harness pack split [--dry-run] <path-glob>… <newrepo>

  <path-glob>   a pack-relative glob, e.g. 'skills/wiki-*' or 'scripts/wiki-*.sh'.
                Repeat it as many times as the pack has directories; the LAST
                argument is always the destination. A glob already starting with
                '.claude/' is used as given.
  <newrepo>     the directory to create the extracted repo in. Must not exist.
  --dry-run     print the matched paths and the git-filter-repo command; write
                nothing, clone nothing.

Extracts the matching paths, with their history, into a fresh repo whose root is
the pack root (the '.claude/' prefix is renamed away).

exit: 0 ok · 1 failure · 2 usage
USAGE
}

# split_matches <root> <glob>… — every tracked path matching any glob, one per line.
split_matches() {
    local root="$1" g
    shift
    for g in "$@"; do
        git -C "$root" ls-files -- "$g"
    done | sort -u
}

# split_globs <glob>… — echo each glob in its repo-relative form.
split_globs() {
    local g
    for g in "$@"; do
        case "$g" in
            "$CLAUDE_PREFIX"*) printf '%s\n' "$g" ;;
            *) printf '%s%s\n' "$CLAUDE_PREFIX" "$g" ;;
        esac
    done
}

# split_filter_args <glob>… — the git-filter-repo argument vector, one word per line.
split_filter_args() {
    local g
    while IFS= read -r g; do
        printf -- '--path-glob\n%s\n' "$g"
    done < <(split_globs "$@")
    printf -- '--path-rename\n%s:\n' "$CLAUDE_PREFIX"
}

cmd_split() {
    local dry=0 root dest
    local -a globs=() args=()

    while [ $# -gt 0 ] && [ "${1:-}" = "--dry-run" ]; do
        dry=1
        shift
    done
    if [ $# -lt 2 ]; then
        usage >&2
        return 2
    fi
    dest="${*: -1}"
    globs=("${@:1:$#-1}")

    root="$(git rev-parse --show-toplevel 2>/dev/null)" || {
        echo "harness pack split: not inside a git worktree" >&2
        return 1
    }
    command -v git-filter-repo >/dev/null 2>&1 || {
        echo "harness pack split: git-filter-repo is not installed (brew install git-filter-repo)" >&2
        return 1
    }

    local arg
    while IFS= read -r arg; do args+=("$arg"); done < <(split_filter_args "${globs[@]}")

    if [ "$dry" -eq 1 ]; then
        split_report "$root" "$dest" "${args[*]}" "${globs[@]}"
        return 0
    fi
    split_run "$root" "$dest" "${args[@]}"
}

# What a dry run prints: the resolved globs, every path they match, and the exact
# command a real run would issue. Nothing is written and no clone is made.
split_report() {
    local root="$1" dest="$2" cmd="$3" n=0 line
    shift 3
    local -a resolved=()
    while IFS= read -r line; do resolved+=("$line"); done < <(split_globs "$@")
    printf 'harness pack split --dry-run\n'
    printf '  source repo : %s\n' "$root"
    printf '  destination : %s (would be created)\n' "$dest"
    printf '  globs       :\n'
    printf '    %s\n' "${resolved[@]}"
    printf '  matched paths:\n'
    while IFS= read -r line; do
        printf '    %s\n' "$line"
        n=$((n + 1))
    done < <(split_matches "$root" "${resolved[@]}")
    printf '  %d tracked path(s) matched\n' "$n"
    [ "$n" -eq 0 ] && printf '  WARNING: no path matched — filter-repo would produce an empty repo\n'
    printf '  would run   : git clone --no-local %s %s\n' "$root" "$dest"
    printf '                git -C %s filter-repo %s\n' "$dest" "$cmd"
    return 0
}

split_run() {
    local root="$1" dest="$2"
    shift 2
    [ -e "$dest" ] && {
        echo "harness pack split: '$dest' already exists" >&2
        return 1
    }
    git clone --no-local "$root" "$dest"
    # Do NOT drop `origin` first: filter-repo's freshness check is "exactly one remote,
    # named origin", so removing it makes filter-repo refuse ("does not look like a
    # fresh clone"). filter-repo drops the remote itself once the rewrite lands, which
    # is what stops a later push from overwriting the source's history.
    git -C "$dest" filter-repo "$@"
    printf 'harness pack split: %s written\n' "$dest"
}

main() {
    local verb="${1:-}"
    [ $# -gt 0 ] && shift
    case "$verb" in
        split) cmd_split "$@" ;;
        --help | -h | '')
            usage
            [ -z "$verb" ] && return 2
            return 0
            ;;
        add | rm | list)
            echo "harness pack $verb: not implemented — B6 ships 'split' only (Rec E)" >&2
            return 2
            ;;
        *)
            echo "harness pack: unknown subcommand '$verb'" >&2
            usage >&2
            return 2
            ;;
    esac
}

main "$@"
