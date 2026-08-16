#!/usr/bin/env bash
# run-steps.sh — the autonomous-run driver (autonomous-run.md §5, §7).
# One headless Claude Code session per step, in the order of steps.tsv, halting on the first step
# that does not end in DONE. The OUTER interactive session (LAUNCH-PROMPT.md) calls this in a loop
# and turns NEEDS-HUMAN.md into an AskUserQuestion.
#
# Usage:
#   run-steps.sh <env-file> --next            run the next pending step        exit 0 done · 2 needs human · 1 failed · 4 nothing left
#   run-steps.sh <env-file> --step <id>       (re)run one step regardless of order
#   run-steps.sh <env-file> --status          print the step table
#   run-steps.sh <env-file> --skip <id> "why" mark a step SKIPPED and move on
#   run-steps.sh <env-file> --reset <id>      forget a step's state (re-run from scratch)
#   run-steps.sh <env-file> --dry-run <id>    print the prompt a step would get; run nothing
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
set -uo pipefail

# --- re-exec from a copy: B0 rewrites this file's shebang while a run may be in progress (§4 rule 2)
if [ -z "${HR_DRIVER_COPY:-}" ]; then
    _env="${1:-}"; [ -f "$_env" ] || { echo "usage: run-steps.sh <env-file> <command> [args]"; exit 3; }
    _work=$(grep -E '^HR_WORK=' "$_env" | tail -1 | cut -d= -f2- | tr -d '"'); _work="${_work/#\~/$HOME}"
    mkdir -p "$_work/state/driver-copy" && cp "$0" "$_work/state/driver-copy/run-steps.sh" \
        && cp "$(dirname "$0")/step-prompt.md" "$(dirname "$0")/steps.tsv" "$_work/state/driver-copy/" || exit 3
    HR_DRIVER_COPY=1 HR_DRIVER_SRC="$(cd "$(dirname "$0")" && pwd)" exec /opt/homebrew/bin/bash "$_work/state/driver-copy/run-steps.sh" "$@"
fi

ENV_FILE="$1"; CMD="${2:-}"; ARG="${3:-}"; ARG2="${4:-}"
set -a; # shellcheck disable=SC1090
. "$ENV_FILE"; set +a
: "${HR_REPO:?}" "${HR_WORK:?}" "${HR_CLAUDE_FLAGS:=--dangerously-skip-permissions}" "${HR_STEP_TIMEOUT:=0}"
HR_WORK="${HR_WORK/#\~/$HOME}"; HR_REPO="${HR_REPO/#\~/$HOME}"
PLAN="$HR_REPO/.claude/HarnessRefactoring"
STEPS_TSV="$HR_WORK/state/driver-copy/steps.tsv"
TEMPLATE="$HR_WORK/state/driver-copy/step-prompt.md"
STATE="$HR_WORK/state"
export HR_REPO HR_WORK PLAN

step_field() { # step_field <id> <col: 2 page|3 title|4 stops>
    awk -F'\t' -v id="$1" -v c="$2" '!/^#/ && $1==id {print $c}' "$STEPS_TSV"
}
step_ids() { awk -F'\t' '!/^#/ && NF>=3 {print $1}' "$STEPS_TSV"; }
state_of() { # DONE | SKIPPED | NEEDS-HUMAN | FAILED | RUNNING | pending
    local d="$STATE/$1"
    if   [ -f "$d/DONE" ]; then echo DONE
    elif [ -f "$d/SKIPPED" ]; then echo SKIPPED
    elif [ -f "$d/NEEDS-HUMAN.md" ]; then echo NEEDS-HUMAN
    elif [ -f "$d/FAILED" ]; then echo FAILED
    elif [ -f "$d/STARTED" ]; then echo RUNNING
    else echo pending; fi
}
next_step() { local id; for id in $(step_ids); do case "$(state_of "$id")" in DONE|SKIPPED) ;; *) echo "$id"; return;; esac; done; }

print_status() {
    printf '%-9s %-12s %s\n' STEP STATE TITLE
    local id; for id in $(step_ids); do printf '%-9s %-12s %s\n' "$id" "$(state_of "$id")" "$(step_field "$id" 3)"; done
}

build_prompt() { # build_prompt <id> → stdout
    local id="$1" page title stops answer="" decisions=""
    page=$(step_field "$id" 2); title=$(step_field "$id" 3); stops=$(step_field "$id" 4)
    [ -f "$STATE/$id/ANSWER.md" ] && answer=$(cat "$STATE/$id/ANSWER.md")
    [ -f "$STATE/$id/DECISIONS.md" ] && decisions=$(cat "$STATE/$id/DECISIONS.md")
    local t; t=$(cat "$TEMPLATE")
    t="${t//\{\{STEP\}\}/$id}"; t="${t//\{\{TITLE\}\}/$title}"; t="${t//\{\{PAGE\}\}/$PLAN/05-steps/$page}"
    t="${t//\{\{STOPS\}\}/$stops}"; t="${t//\{\{STATE_DIR\}\}/$STATE/$id}"; t="${t//\{\{ENV_FILE\}\}/$ENV_FILE}"
    t="${t//\{\{PLAN\}\}/$PLAN}"; t="${t//\{\{HR_WORK\}\}/$HR_WORK}"; t="${t//\{\{HR_REPO\}\}/$HR_REPO}"
    t="${t//\{\{ANSWER\}\}/${answer:-"(none — this is the first attempt)"}}"
    t="${t//\{\{PRIOR_DECISIONS\}\}/${decisions:-"(none yet)"}}"
    printf '%s\n' "$t"
}

auto_skip() { # steps the defaults say to skip in some environments
    case "$1" in
        b11) [ -d "${HR_PFW_UPSTREAM:-$HOME/.pfw/skills}" ] || { echo "HR_PFW_UPSTREAM absent — vendor tier skipped (autonomous-run.md §2)" > "$STATE/b11/SKIPPED"; return 0; } ;;
    esac
    return 1
}

run_step() { # run_step <id> → exit code per header
    local id="$1" d="$STATE/$1"; mkdir -p "$d"
    if [ -f "$d/NEEDS-HUMAN.md" ] && [ ! "$d/ANSWER.md" -nt "$d/NEEDS-HUMAN.md" ]; then
        echo "NEEDS-HUMAN $id (unanswered — write $d/ANSWER.md first) → $d/NEEDS-HUMAN.md"; return 2
    fi
    auto_skip "$id" && { echo "SKIPPED $id: $(cat "$d/SKIPPED")"; return 0; }
    date -u +%FT%TZ >> "$d/STARTED"
    local attempt; attempt=$(wc -l < "$d/STARTED" | tr -d ' ')
    local f; for f in NEEDS-HUMAN.md FAILED transcript.jsonl result.md; do   # keep history per attempt
        [ -f "$d/$f" ] && mv "$d/$f" "$d/attempt$((attempt - 1)).$f"; done
    rm -f "$d/DONE"
    build_prompt "$id" > "$d/prompt.md"
    echo "== $id · $(step_field "$id" 3) · attempt $attempt · $(date +%T)"
    local -a cmd=(claude -p --output-format stream-json --verbose --add-dir "$HR_WORK" --add-dir "$HOME/.claude" --add-dir "$HOME/.grok" --add-dir "$HOME/.local")
    [ -n "${HR_CLAUDE_MODEL:-}" ] && cmd+=(--model "$HR_CLAUDE_MODEL")
    # shellcheck disable=SC2206
    cmd+=($HR_CLAUDE_FLAGS)
    if [ "$HR_STEP_TIMEOUT" != 0 ] && command -v gtimeout >/dev/null; then cmd=(gtimeout "$HR_STEP_TIMEOUT" "${cmd[@]}"); fi
    ( cd "$HR_REPO" && "${cmd[@]}" < "$d/prompt.md" ) > "$d/transcript.jsonl" 2> "$d/stderr.log"
    local rc=$?
    grep '"type":"result"' "$d/transcript.jsonl" | tail -1 | yq -p json '.result // ""' > "$d/result.md" 2>/dev/null || true
    classify "$id" "$rc"
}

classify() { # classify <id> <claude-exit> → driver exit code
    local id="$1" rc="$2" d="$STATE/$1"
    if [ -f "$d/DONE" ]; then echo "DONE $id"; return 0; fi
    if [ -f "$d/NEEDS-HUMAN.md" ]; then echo "NEEDS-HUMAN $id → $d/NEEDS-HUMAN.md"; return 2; fi
    { echo "claude exited $rc without writing DONE or NEEDS-HUMAN.md at $(date -u +%FT%TZ)"; echo; echo "--- result.md"; cat "$d/result.md" 2>/dev/null
      echo; echo "--- stderr tail"; tail -20 "$d/stderr.log" 2>/dev/null; } > "$d/FAILED"
    echo "FAILED $id → $d/FAILED"; return 1
}

main() {
    mkdir -p "$STATE"
    case "$CMD" in
        --status) print_status ;;
        --next)   local id; id=$(next_step); [ -n "$id" ] || { echo "ALL STEPS DONE — see $HR_WORK/VERIFY-IN-SESSION.md"; return 4; }; run_step "$id" ;;
        --step)   [ -n "$(step_field "$ARG" 2)" ] || { echo "unknown step $ARG"; return 3; }; run_step "$ARG" ;;
        --skip)   mkdir -p "$STATE/$ARG"; echo "${ARG2:-skipped by operator}" > "$STATE/$ARG/SKIPPED"; echo "SKIPPED $ARG" ;;
        --reset)  rm -rf "${STATE:?}/$ARG"; echo "reset $ARG" ;;
        --dry-run) build_prompt "$ARG" ;;
        *) sed -n '2,14p' "$0"; return 3 ;;
    esac
}
main "$@"
