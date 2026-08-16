#!/usr/bin/env bash
# when: a workflow (or a person) must decide whether one git-bug entry meets the actionability
#   contract — an `Owner:` body line, a `Resolution:` body line and a non-empty `horizon:*`
#   label — and needs that verdict as data rather than as a model's reading of prose; the
#   deterministic half of the `issue-compliance-check` workflow in both dialects.
# usage: issue-compliance-eval.sh <bugId>
# portability: any
# approved: yes
#
# Emits ONE JSON object on stdout (HarnessRefactoring §7.5 contract):
#
#   { "bugId": …, "state": …, "hasOwner": …, "hasResolution": …, "hasHorizon": …,
#     "missing": …, "reason": … }
#
#   state ∈ already-flagged | already-ok | compliant | non-compliant | error
#
# `already-flagged` / `already-ok` are the idempotency guards: a bug a previous sweep has
# already labelled is reported, never re-evaluated into a second label write. `error` means the
# bug could not be read at all — the caller must not write a label on it.
#
# Exit status: 0 whenever a JSON object was emitted, including state=error (the caller branches
# on `state`, not on `$?`). 2 only for a usage error, where no JSON is produced.
#
# Why this is a script and not workflow logic (HarnessRefactoring Rec A): the JS port evaluated
# these three rules with regex, the Rhai port could not (Rhai has no regex) and handed the whole
# rule to the model as English prose, so the two dialects decided compliance differently while the
# parity gate reported them green. One bash decision site, two thin orchestrators.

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

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Every git-bug access in this repo goes through the one shared store lock.
# shellcheck disable=SC1091
source "${HARNESS_LIB_GITBUG_STORE_LOCK:=$(harness exec --path lib/gitbug-store-lock.sh)}"
export HARNESS_LIB_GITBUG_STORE_LOCK

usage() {
    echo "Usage: issue-compliance-eval.sh <bugId>" >&2
    echo "  <bugId> — a git-bug id, full or 7-char prefix" >&2
    exit 2
}

# json_escape <string> — escape for a JSON string body.
json_escape() {
    local s="$1"
    s="${s//\\/\\\\}"
    s="${s//\"/\\\"}"
    s="${s//$'\n'/\\n}"
    s="${s//$'\r'/\\r}"
    s="${s//$'\t'/\\t}"
    printf '%s' "$s"
}

# emit <state> <reason> — the single output point; every exit path goes through it.
emit() {
    printf '{"bugId":"%s","state":"%s","hasOwner":%s,"hasResolution":%s,"hasHorizon":%s,"missing":"%s","reason":"%s"}\n' \
        "$(json_escape "$BUG_ID")" "$1" \
        "$HAS_OWNER" "$HAS_RESOLUTION" "$HAS_HORIZON" \
        "$(json_escape "$MISSING")" "$(json_escape "$2")"
}

# read_field <field> — one short git-bug read inside the critical section.
read_field() {
    with_store_lock git bug bug show --field "$1" "$BUG_ID" 2>/dev/null
}

# has_line <body> <prefix> — true iff some line of <body> starts with <prefix>.
has_line() {
    printf '%s\n' "$1" | grep -q "^$2"
}

# has_horizon <labels> — true iff some whitespace/comma-separated token is `horizon:<value>`
# with a non-empty value. A bare `horizon:` does not count.
has_horizon() {
    local tok
    for tok in $(printf '%s' "${1//,/ }"); do
        case "$tok" in
            horizon:?*) return 0 ;;
        esac
    done
    return 1
}

# has_label <labels> <name> — true iff <name> is one of the tokens exactly.
has_label() {
    local tok
    for tok in $(printf '%s' "${1//,/ }"); do
        [[ "$tok" == "$2" ]] && return 0
    done
    return 1
}

[[ $# -eq 1 ]] || usage
BUG_ID="$1"
[[ -n "$BUG_ID" ]] || usage

# Defaults so `emit` is total: an unread bug reports every field false.
HAS_OWNER=false
HAS_RESOLUTION=false
HAS_HORIZON=false
MISSING=""

BODY=""
LABELS=""
if ! BODY="$(read_field body)"; then
    MISSING="Owner, Resolution, horizon"
    emit error "could not read bug data"
    exit 0
fi
if ! LABELS="$(read_field labels)"; then
    MISSING="Owner, Resolution, horizon"
    emit error "could not read bug data"
    exit 0
fi

has_line "$BODY" "Owner:" && HAS_OWNER=true
has_line "$BODY" "Resolution:" && HAS_RESOLUTION=true
has_horizon "$LABELS" && HAS_HORIZON=true

# `missing` names the failing rules in the order the contract states them.
missing_list=()
[[ "$HAS_OWNER" == true ]] || missing_list+=("Owner")
[[ "$HAS_RESOLUTION" == true ]] || missing_list+=("Resolution")
[[ "$HAS_HORIZON" == true ]] || missing_list+=("horizon")
MISSING="$(
    IFS=,
    printf '%s' "${missing_list[*]}"
)"
MISSING="${MISSING//,/, }"

# Idempotency guards run before the verdict: a bug a previous sweep labelled is reported as-is.
if has_label "$LABELS" needs-actionability; then
    emit already-flagged "already carries needs-actionability"
    exit 0
fi
if has_label "$LABELS" compliance-ok; then
    emit already-ok "already carries compliance-ok"
    exit 0
fi

if [[ ${#missing_list[@]} -eq 0 ]]; then
    emit compliant "Owner:true Resolution:true horizon:true"
    exit 0
fi

emit non-compliant "missing: $MISSING"
exit 0
