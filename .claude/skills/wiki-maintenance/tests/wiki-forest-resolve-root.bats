#!/usr/bin/env bats
# Write-root resolution fixtures for wiki-forest-resolve-root.sh
# (docs/specs/2026-07-31-forest-ingest-contracts.md §4).
BREW_BASH="${BREW_BASH:-/opt/homebrew/bin/bash}"

setup() {
    PKG="$(git rev-parse --show-toplevel)"
    SCRIPT="${PKG}/.claude/skills/wiki-maintenance/scripts/wiki-forest-resolve-root.sh"
    TMPDIR_TEST="$(mktemp -d "${TMPDIR:-/tmp}/wiki-resolve-XXXXXX")"
    # Isolate env keys so host exports do not leak into fixtures.
    unset WIKI_ROOT_IKP WIKI_ROOT_TypeTheory WIKI_ROOT_Tooling WIKI_ROOT_Brain
}

teardown() {
    # Restore package wiki BEFORE deleting TMPDIR_TEST (aside lives under it).
    if [[ -n "${WIKI_ASIDE:-}" && -e "${WIKI_ASIDE}" ]]; then
        rm -rf "${PKG}/wiki"
        mv "${WIKI_ASIDE}" "${PKG}/wiki"
        unset WIKI_ASIDE
    fi
    if [[ -n "${TMPDIR_TEST:-}" && -d "${TMPDIR_TEST}" ]]; then
        rm -rf "${TMPDIR_TEST}"
    fi
}

# Move $PKG/wiki aside for tests that require it absent. Restored in teardown.
hide_pkg_wiki() {
    if [[ -e "${PKG}/wiki" ]]; then
        WIKI_ASIDE="${TMPDIR_TEST}/wiki-aside"
        mv "${PKG}/wiki" "${WIKI_ASIDE}"
    fi
}

parse_kv() {
    # Sets STATUS MODE ROOT from $output KEY=value lines.
    STATUS=""
    MODE=""
    ROOT=""
    while IFS= read -r line; do
        case "$line" in
            STATUS=*) STATUS="${line#STATUS=}" ;;
            MODE=*) MODE="${line#MODE=}" ;;
            ROOT=*) ROOT="${line#ROOT=}" ;;
        esac
    done <<<"$output"
}

@test "env wins over \$PKG/wiki for IKP when both exist" {
    env_live="${TMPDIR_TEST}/foreign-ikp"
    mkdir -p "$env_live"
    # Ensure package wiki exists (create temp marker dir if missing).
    created_wiki=0
    if [[ ! -d "${PKG}/wiki" ]]; then
        mkdir -p "${PKG}/wiki"
        created_wiki=1
    fi
    run env WIKI_ROOT_IKP="$env_live" "$BREW_BASH" "$SCRIPT" --dest IKP
    status_rc=$status
    if [[ "$created_wiki" -eq 1 ]]; then
        rmdir "${PKG}/wiki" 2>/dev/null || rm -rf "${PKG}/wiki"
    fi
    [ "$status_rc" -eq 0 ]
    parse_kv
    [ "$STATUS" = "resolved" ]
    [ "$MODE" = "live" ]
    expected="$(cd "$env_live" && pwd -P)"
    [ "$ROOT" = "$expected" ]
}

@test "missing env + missing \$PKG/wiki → IKP unresolved staging" {
    hide_pkg_wiki
    run "$BREW_BASH" "$SCRIPT" --dest IKP
    [ "$status" -eq 0 ]
    parse_kv
    [ "$STATUS" = "unresolved" ]
    [ "$MODE" = "staging" ]
    [ "$ROOT" = "${PKG}/.claude/wiki-forest/staging/IKP" ]
    # Default: no mkdir
    [ ! -d "${PKG}/.claude/wiki-forest/staging/IKP" ]
}

@test "non-IKP missing env → unresolved staging" {
    run "$BREW_BASH" "$SCRIPT" --dest TypeTheory
    [ "$status" -eq 0 ]
    parse_kv
    [ "$STATUS" = "unresolved" ]
    [ "$MODE" = "staging" ]
    [ "$ROOT" = "${PKG}/.claude/wiki-forest/staging/TypeTheory" ]
}

@test "existing \$PKG/wiki without env → IKP resolved live" {
    # Require or create a real directory at \$PKG/wiki for this assertion.
    created_wiki=0
    if [[ ! -d "${PKG}/wiki" ]]; then
        mkdir -p "${PKG}/wiki"
        created_wiki=1
    fi
    run "$BREW_BASH" "$SCRIPT" --dest IKP
    status_rc=$status
    parse_kv
    expected="$(cd "${PKG}/wiki" && pwd -P)"
    if [[ "$created_wiki" -eq 1 ]]; then
        rmdir "${PKG}/wiki" 2>/dev/null || rm -rf "${PKG}/wiki"
    fi
    [ "$status_rc" -eq 0 ]
    [ "$STATUS" = "resolved" ]
    [ "$MODE" = "live" ]
    [ "$ROOT" = "$expected" ]
}

@test "REVIEW → STATUS=review empty MODE/ROOT" {
    run "$BREW_BASH" "$SCRIPT" --dest REVIEW
    [ "$status" -eq 0 ]
    parse_kv
    [ "$STATUS" = "review" ]
    [ "$MODE" = "" ]
    [ "$ROOT" = "" ]
}

@test "bad dest → exit 2" {
    run "$BREW_BASH" "$SCRIPT" --dest NotADest
    [ "$status" -eq 2 ]
}

@test "missing --dest → exit 2" {
    run "$BREW_BASH" "$SCRIPT"
    [ "$status" -eq 2 ]
}

@test "WIKI_ROOT_TypeTheory existing dir → resolved live" {
    live="${TMPDIR_TEST}/tt.wiki"
    mkdir -p "$live"
    run env WIKI_ROOT_TypeTheory="$live" "$BREW_BASH" "$SCRIPT" --dest TypeTheory
    [ "$status" -eq 0 ]
    parse_kv
    expected="$(cd "$live" && pwd -P)"
    [ "$STATUS" = "resolved" ]
    [ "$MODE" = "live" ]
    [ "$ROOT" = "$expected" ]
}

@test "no clone / no wiki invent side effects under package root" {
    hide_pkg_wiki
    before_wiki=0
    [[ -e "${PKG}/wiki" ]] && before_wiki=1
    run "$BREW_BASH" "$SCRIPT" --dest IKP
    [ "$status" -eq 0 ]
    parse_kv
    [ "$STATUS" = "unresolved" ]
    [ "$MODE" = "staging" ]
    # Must not create \$PKG/wiki or a git repo there.
    [ ! -e "${PKG}/wiki" ]
    [ "$before_wiki" -eq 0 ]
    # Staging not created by default.
    [ ! -d "${PKG}/.claude/wiki-forest/staging/IKP" ]
}

@test "--mkdir-staging creates staging ROOT" {
    hide_pkg_wiki
    staging="${PKG}/.claude/wiki-forest/staging/Tooling"
    rm -rf "$staging"
    run "$BREW_BASH" "$SCRIPT" --dest Tooling --mkdir-staging
    [ "$status" -eq 0 ]
    parse_kv
    [ "$STATUS" = "unresolved" ]
    [ "$MODE" = "staging" ]
    [ -d "$staging" ]
    # Clean fixture residue (staging is gitignored under wiki-forest).
    rm -rf "$staging"
}
