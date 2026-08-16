#!/usr/bin/env bash
# plan-index-lib.sh — sourceable helpers for plan-index.sh.
# Not an executable. Sourced by the driver; no set -e. Do not clobber SCRIPT_DIR.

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
[[ -n "${_PLAN_INDEX_LIB_SOURCED:-}" ]] && return 0
_PLAN_INDEX_LIB_SOURCED=1
source "${HARNESS_LIB_TEST_ISOLATION:=$(harness exec --path lib/test-isolation.sh)}"
export HARNESS_LIB_TEST_ISOLATION
require_test_isolation "plan-index-lib.sh" || {
    unset _PLAN_INDEX_LIB_SOURCED
    return 1
}

# _read_kind_plan_count — the raw git-bug read, factored out so it runs under
# with_store_lock. Never called except through gitbug_is_source's lock wrapper.
_read_kind_plan_count() {
    git bug bug --format json 2>/dev/null |
        jq -r 'map(select(any(.labels[]?; . == "kind:plan"))) | length' 2>/dev/null || echo 0
}

# _count_plan_files — on-disk completeness denominator: only *schedulable*
# plans/*.md basenames matching DATE_SLUG_RE (Plan 3.8 date-slug). Excludes
# INDEX.md and any design/draft non-slug files so they cannot block whole-store
# ignition (bug 081caaf; same filter as plan-migrate/plan-cutover).
_count_plan_files() {
    local n=0 f base stem
    for f in "$PLANS_DIR"/*.md; do
        [[ -e "$f" ]] || continue # no matches → the literal glob; skip it
        base="$(basename "$f")"
        [[ "$base" == "INDEX.md" ]] && continue
        stem="${base%.md}"
        [[ "$stem" =~ $DATE_SLUG_RE ]] || continue
        n=$((n + 1))
    done
    printf '%s\n' "$n"
}

gitbug_is_source() {
    command -v git-bug >/dev/null 2>&1 ||
        { command -v git >/dev/null 2>&1 && git bug version >/dev/null 2>&1; } ||
        return 1
    local store_n file_n
    store_n="$(with_store_lock _read_kind_plan_count)"
    file_n="$(_count_plan_files)"
    # Fail-safe: a non-numeric count (unreadable store / jq failure) NEVER regens.
    [[ "$store_n" =~ ^[0-9]+$ ]] || return 1
    [[ "$file_n" =~ ^[0-9]+$ ]] || return 1
    # Completeness gate (D1): gitbug is the INDEX source ONLY on a whole store.
    if [[ "$store_n" -gt 0 && "$store_n" -eq "$file_n" ]]; then
        return 0
    fi
    # OQ2 ("no silent caps"): name a partial store's drift when it falls through
    # to file-append, so an incomplete store is visible rather than silent.
    if [[ "$store_n" -gt 0 && "$store_n" -ne "$file_n" ]]; then
        echo "plan-index: partial kind:plan store (${store_n} bug(s) vs ${file_n} schedulable plan file(s)) — using additive file-append; existing INDEX rows preserved" >&2
    fi
    return 1
}

# A date-slug label matches YYYY-MM-DD-<kebab>; anything else is treated as Dewey.
SLUG_RE='^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+$'

# is_slug <id>  → 0 (true) if $id is a date-slug label.
is_slug() { [[ "$1" =~ $SLUG_RE ]]; }

# ---------------------------------------------------------------------------
# entry_lt <a> <b>   (Plan 3.8 mixed-form comparator)
# Returns 0 (true) if plan label $a sorts before $b in INDEX order.
#
# Two date-slugs order chronologically (lexical compare works: the leading
# YYYY-MM-DD makes the string comparison a date comparison, ties broken by the
# rest of the slug). Two Dewey ids order by ordinal via dewey_lt. A Dewey id has
# no derivable date, so it sorts AFTER every dated slug — residual Dewey rows
# (e.g. 3.6/3.7/3.8) group at the end, retrofitted slugs come first (OQ2).
# ---------------------------------------------------------------------------
entry_lt() {
    local a="$1" b="$2"
    if is_slug "$a" && is_slug "$b"; then
        [[ "$a" < "$b" ]] && return 0
        return 1
    fi
    if is_slug "$a" && ! is_slug "$b"; then
        return 0 # slug (dated) before Dewey (undated)
    fi
    if ! is_slug "$a" && is_slug "$b"; then
        return 1 # Dewey after slug
    fi
    dewey_lt "$a" "$b"
}

# ---------------------------------------------------------------------------
# dewey_lt <a> <b>
# Returns 0 (true) if plan ID $a is less than plan ID $b in Dewey order.
# Splits on '.', compares each component as numeric + optional letter suffix.
# ---------------------------------------------------------------------------
dewey_lt() {
    local a="$1" b="$2"
    local -a pa=() pb=()
    IFS='.' read -ra pa <<<"$a"
    IFS='.' read -ra pb <<<"$b"

    local i max_len na la nb lb ca cb
    max_len=$((${#pa[@]} > ${#pb[@]} ? ${#pa[@]} : ${#pb[@]}))

    for ((i = 0; i < max_len; i++)); do
        ca="${pa[$i]:-0}"
        cb="${pb[$i]:-0}"

        na=0
        la=""
        nb=0
        lb=""
        [[ "$ca" =~ ^([0-9]+)([a-z]*)$ ]] && na="${BASH_REMATCH[1]}" la="${BASH_REMATCH[2]}"
        [[ "$cb" =~ ^([0-9]+)([a-z]*)$ ]] && nb="${BASH_REMATCH[1]}" lb="${BASH_REMATCH[2]}"

        ((na < nb)) && return 0
        ((na > nb)) && return 1
        [[ "$la" < "$lb" ]] && return 0
        [[ "$la" > "$lb" ]] && return 1
    done
    return 1 # equal — not less than
}

# ---------------------------------------------------------------------------
# Mode-aware INDEX banners (Plan 2026-07-30-index-master-only-land-fill Phase 2,
# D4 / bug 3c9625e). Whole-store regenerations write the projection banner via
# plan-project.sh. The file-path (partial/empty store) writes the hybrid banner
# so agents never freeze on a false "do not edit by hand" claim.
# ---------------------------------------------------------------------------

# _read_counts_for_banner — store_n and schedulable file_n for the hybrid banner.
# Fail-soft: unreadable store → store_n=0 (never blocks a file write).
_read_counts_for_banner() {
    local store_n file_n
    store_n="$(with_store_lock _read_kind_plan_count 2>/dev/null || true)"
    [[ "$store_n" =~ ^[0-9]+$ ]] || store_n=0
    file_n="$(_count_plan_files)"
    [[ "$file_n" =~ ^[0-9]+$ ]] || file_n=0
    printf '%s %s\n' "$store_n" "$file_n"
}

# _stamp_hybrid_banner — rewrite the INDEX preamble to the hybrid mode banner,
# preserving the table from the `| Plan | Title |` header row onward. No-op if
# INDEX is missing. Used only on the file-path (caller checks gitbug_is_source).
_stamp_hybrid_banner() {
    [[ -f "$INDEX" ]] || return 0
    local store_n file_n tmp
    read -r store_n file_n < <(_read_counts_for_banner)
    tmp=$(mktemp)
    {
        printf '# InductiveKeyPath — Plans Index\n\n'
        # shellcheck disable=SC2016  # intentional markdown backticks, not shell expansion
        printf '> Hybrid INDEX ledger (partial or empty `kind:plan` store: %s bug(s) vs %s schedulable plan file(s)).\n' \
            "$store_n" "$file_n"
        # shellcheck disable=SC2016
        printf '> Edit rows only via `plan-index.sh` (`add` / `set-row` / `complete`); resolve conflicts with merge-resolve / row union.\n'
        printf '> Do not whole-file-regenerate from an incomplete store.\n\n'
        awk '/^\| Plan \| Title \|/{found=1} found' "$INDEX"
    } >"$tmp"
    mv "$tmp" "$INDEX"
}

# _maybe_stamp_hybrid_banner — stamp hybrid only when the store is NOT whole
# (file-path). Whole-store set-row must leave a projection banner intact.
_maybe_stamp_hybrid_banner() {
    if gitbug_is_source 2>/dev/null; then
        return 0
    fi
    _stamp_hybrid_banner
}

# ---------------------------------------------------------------------------
# init
# ---------------------------------------------------------------------------
