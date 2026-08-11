# Post-review git-bug sync (plan-review)

`plan-review-complete.js` runs the sync automatically when `apply:true`. `post-review-sync.md`
documents the protocol for reference and manual recovery.

## Why sync is mandatory

`plan-project.sh` regeneration reads from the git-bug store. Any review prose, Phase 0
sections, or traceability tables not synced here are silently overwritten on the next
regeneration.

## New-plan vs existing-plan detection (HARD)

The sync command differs depending on whether the plan is already registered in git-bug.
Use `plan-resolve.sh` to detect:

```bash
REPO=$(git rev-parse --show-toplevel)
eval "$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-resolve.sh" "<PLAN>")"
# Sets: SOURCE (gitbug|file), PLAN_BUG_ID, PLAN_FILE
```

| `SOURCE` | Command | INDEX.md |
|---|---|---|
| `gitbug` | `/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-reimport.sh" --file "<PLAN_ABS>"` | No change (already registered) |
| `file` | `/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-import.sh" import --file "<PLAN_ABS>"` | Append one row additively (see below) |

**`plan-reimport.sh`** updates the preamble comment and each phase comment in the plan-bug
in place, then writes the canonical projection back to `plans/<slug>.md`.

**`plan-import.sh import --file`** creates a new plan-bug for a plan never previously
registered. Idempotent per slug (re-run on an already-imported slug is a no-op), but use
`plan-reimport.sh` for updates to avoid silent no-ops skipping edits.

## Additive INDEX.md update (new plans only)

When `SOURCE=file`, append exactly one row and verify the diff is `1 insertion`:

```bash
if ! grep -qF "<PLAN>" "$REPO/plans/INDEX.md"; then
  TITLE=$(grep -m1 '^# ' "<PLAN_ABS>" | sed 's/^# //')
  printf '| [%s](%s.md) | %s | — (pending) | in-progress | — |\n' \
    "<PLAN>" "<PLAN>" "$TITLE" >> "$REPO/plans/INDEX.md"
  git diff --stat "$REPO/plans/INDEX.md"  # must show exactly 1 insertion
fi
```

**Never use `plan-index.sh add` or `plan-index.sh regen`** — both regenerate the full
INDEX from the partial git-bug store, silently dropping rows and producing phantoms (bug
`8b0f94a`). The only safe write is the additive `printf` append above.

## Canonical projection commit (when projection changed)

If `plan-reimport.sh` normalizes the plan file format and the committed file differs, commit
the updated file immediately:

| Field | Value |
|---|---|
| Files | `plans/<PLAN_FILE>` |
| Title | `Plan <PLAN> — canonicalize projection after plan-review reimport` |
| Body | `Canonical plan-project.sh projection after plan-reimport.sh sync.` |
