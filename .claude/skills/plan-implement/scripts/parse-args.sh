#!/opt/homebrew/bin/bash
# Usage: bash parse-args.sh <PLAN> [--end-phase N] [--pause-before-pr]
#                           [--pause-before-merge] [--resume wf_ID]
# Outputs PLAN, PLAN_FILE, VERSION, END_PHASE, PAUSE_BEFORE_PR,
#         PAUSE_BEFORE_MERGE, RESUME_RUN_ID — one per line, shell-quoted.

PLAN="" END_PHASE="" PAUSE_BEFORE_PR=false PAUSE_BEFORE_MERGE=false RESUME_RUN_ID=""

if [[ -z "$1" || "$1" == --* ]]; then
  echo "Error: PLAN argument required" >&2; exit 1
fi
PLAN="$1"; shift
PLAN_FILE="Plan${PLAN}.md"

case "$PLAN" in
  *[a-z]) letter="${PLAN: -1}"; num="${PLAN%[a-z]}"
          ord=$(( $(printf '%d' "'$letter") - 96 ))
          VERSION="0.${num}.${ord}" ;;
  *.*)    major="${PLAN%%.*}"; minor="${PLAN#*.}"; VERSION="0.${major}.${minor}" ;;
  *)      VERSION="0.${PLAN}.0" ;;
esac

while [[ $# -gt 0 ]]; do
  case "$1" in
    --end-phase)          END_PHASE="$2";        shift 2 ;;
    --pause-before-pr)    PAUSE_BEFORE_PR=true;  shift   ;;
    --pause-before-merge) PAUSE_BEFORE_MERGE=true; shift ;;
    --resume)             RESUME_RUN_ID="$2";    shift 2 ;;
    *) echo "Unknown arg: $1" >&2; exit 1 ;;
  esac
done

printf 'PLAN=%q\nPLAN_FILE=%q\nVERSION=%q\nEND_PHASE=%q\n' \
  "$PLAN" "$PLAN_FILE" "$VERSION" "$END_PHASE"
printf 'PAUSE_BEFORE_PR=%q\nPAUSE_BEFORE_MERGE=%q\nRESUME_RUN_ID=%q\n' \
  "$PAUSE_BEFORE_PR" "$PAUSE_BEFORE_MERGE" "$RESUME_RUN_ID"
