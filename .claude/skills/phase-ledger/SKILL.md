---
name: phase-ledger
description: This skill should be used when the user asks which phases are complete, when starting a new plan session to orient from the ledger, or after committing a phase to record it as done.
---

# Phase Ledger

Maintains a durable scratch record of completed phases so multi-phase runs can survive context compaction without re-implementing work already in git.

## Role — the durable audit/resume trace

The ledger is the **durable audit/resume trace** for a plan-implement run (`coding-standards` →
`references/17-WorkflowRouteDiscipline.md`, checkpoint/resume discipline). Together with the
phase commit it records, each ledger line is a checkpoint: it persists the route-relevant fact
"Phase N is done" so a resumed run — after compaction, a crash, or a fresh session —
reconstructs progress and skips completed phases without re-running any agent. It is both the
audit trail (what happened, at which commit) and the resume index (where to pick up). See
`plan-implement` → Checkpoint/resume discipline for how the run consumes this trace.

## Ledger location

`.claude/progress/<file>.md` at the repo root, where `<file>` is the plan's **file stem** —
the same bare name `.claude/scripts/parse-plan-id.sh` resolves. The ledger name is therefore
dual-form (Plan 3.8):

- Dewey label `N` → `.claude/progress/PlanN.md` (e.g. `.claude/progress/Plan2.md`) — unchanged.
- Date-slug label `<slug>` → `.claude/progress/<slug>.md`
  (e.g. `.claude/progress/2026-07-27-affine-traversal.md`).

Resolve the stem once via the shared resolver so both forms land in the right file:

```bash
REPO="$(git rev-parse --show-toplevel)"
LEDGER="$REPO/.claude/progress/$(bash "$REPO/.claude/scripts/parse-plan-id.sh" "<plan-id>" | sed -n 's/^PLAN_FILE=//p')"
```

Add this path to `.gitignore`:

```text
.claude/progress/
```

The ledger is scratch — it survives compaction but not `git clean -fdx`. If missing, recover from `git log --oneline`.

## On plan start — check before doing anything

```bash
cat "$LEDGER" 2>/dev/null || echo "(no ledger)"
```

Any phase listed as `complete` is already in git. Resume at the first phase not in the ledger. Do not re-read, re-implement, or re-commit completed phases.

## After Step 8 (Commit) — record the phase

After `git commit` succeeds, append one line to the label-derived `$LEDGER` (resolved above):

```bash
mkdir -p "$REPO/.claude/progress"
echo "Phase N: complete — <Phase Title> ($(git rev-parse --short HEAD~1)..$(git rev-parse --short HEAD), build clean)" \
  >> "$LEDGER"
```

For Phase 1 (no prior commit in the plan), use the commit hash before Phase 1 began as the base — record it at plan start:

```bash
git rev-parse --short HEAD  # run before implementing Phase 1; save this as BASE
```

## After compaction

Trust the ledger and `git log` over context memory. The commit hashes in the ledger are authoritative — use them to orient even when the session has no recollection of writing them.
