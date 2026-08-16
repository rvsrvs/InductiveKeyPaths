#!/usr/bin/env bash
# when: after a phase impl agent returns with a dirty working tree — commits any staged or
#   modified-tracked state on behalf of the phase using the canonical commit-gate title format.
#   Called by plan-implement.js immediately after impl agent returns, before the commit gate.
# usage: phase-commit-recovery.sh <plan-slug> <phase-id>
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

# ── Args ───────────────────────────────────────────────────────────────────────
PLAN="${1:?usage: phase-commit-recovery.sh <plan-slug> <phase-id>}"
PHASE_RAW="${2:?usage: phase-commit-recovery.sh <plan-slug> <phase-id>}"
# Normalize "phase-5" → "5" to match the commit-gate pattern (plan-implement.js normalizeId).
PHASE="${PHASE_RAW#phase-}"

REPO="$(git rev-parse --show-toplevel)"
PLAN_FILE="$REPO/plans/${PLAN}.md"
CHANGELOG="$REPO/CHANGELOG.md"
TODAY="$(date +%Y-%m-%d)"

# ── 1. Check working tree ──────────────────────────────────────────────────────
STATUS="$(git -C "$REPO" status --porcelain 2>/dev/null)"
if [[ -z "$STATUS" ]]; then
    echo "RECOVERY=SKIPPED (tree already clean)"
    exit 0
fi

echo "RECOVERY=STARTING"
printf 'DIRTY_FILES=%s\n' "$(echo "$STATUS" | wc -l | tr -d ' ')"

# ── 2. Stage everything (tracked + new untracked) ──────────────────────────────
# `git add -u` re-stages tracked-file modifications (covers AM state from shfmt).
# We also pick up any truly untracked new files the agent wrote but didn't stage.
git -C "$REPO" add -u
# Stage any untracked files that are under .claude/ or plans/ (safe scope)
while IFS= read -r line; do
    status_code="${line:0:2}"
    filepath="${line:3}"
    if [[ "$status_code" == "??" ]]; then
        case "$filepath" in
            .claude/* | plans/* | CHANGELOG.md)
                git -C "$REPO" add -- "$REPO/$filepath" 2>/dev/null || true
                ;;
        esac
    fi
done <<<"$STATUS"

# ── 3. Fix plan file phase marks if present ────────────────────────────────────
if [[ -f "$PLAN_FILE" ]]; then
    # phases-at-a-glance table row: "| phase-N | [ ] not-started |"
    sed -i '' "s/| phase-${PHASE} | \[ \] not-started |/| phase-${PHASE} | [x] complete |/" "$PLAN_FILE" 2>/dev/null || true
    # Phase section header: "## Phase \`phase-N\` — [ ]"
    sed -i '' "s/## Phase \`phase-${PHASE}\` — \[ \]/## Phase \`phase-${PHASE}\` — [x]/" "$PLAN_FILE" 2>/dev/null || true
    git -C "$REPO" add -- "$PLAN_FILE"
fi

# ── 4. Add minimal CHANGELOG entry if missing ─────────────────────────────────
if [[ -f "$CHANGELOG" ]] && ! grep -qF "Plan ${PLAN} — Phase ${PHASE}" "$CHANGELOG" 2>/dev/null; then
    TMP="$(mktemp)"
    {
        head -2 "$CHANGELOG"
        printf '\n## [Plan %s — Phase %s] — %s\n\n### Added\n\n- Phase %s deliverables (auto-committed by workflow recovery — update this entry).\n\n---\n' \
            "$PLAN" "$PHASE" "$TODAY" "$PHASE"
        tail -n +3 "$CHANGELOG"
    } >"$TMP"
    mv "$TMP" "$CHANGELOG"
    git -C "$REPO" add -- "$CHANGELOG"
fi

# ── 5. Bail if nothing ended up staged ────────────────────────────────────────
STAGED="$(git -C "$REPO" diff --cached --name-only 2>/dev/null)"
if [[ -z "$STAGED" ]]; then
    echo "RECOVERY=SKIPPED (nothing to stage after add -u)"
    exit 0
fi

# ── 6. Commit ─────────────────────────────────────────────────────────────────
git -C "$REPO" commit -m "Plan ${PLAN} · Phase ${PHASE} — auto-commit recovery

Impl agent exited after review pass without committing (known failure mode).
Workflow recovered by staging dirty tree and committing. Update CHANGELOG entry.

Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>"

echo "RECOVERY=COMMITTED"
COMMIT="$(git -C "$REPO" log --oneline -1)"
echo "COMMIT=$COMMIT"
