---
name: phase-ledger
description: This skill should be used when the user asks which phases are complete, when starting a new plan session to orient from the ledger, or after committing a phase to record it as done.
metadata:
  tier: pack
  pack: plan-lifecycle
  invocation: discovered
---

# Phase Ledger

Maintains the durable, cross-session record of completed phases so a multi-phase run
survives context compaction, a crash, or a fresh session without re-implementing work
already in git.

## The ledger is the git-bug graph (post-cutover)

Since Plan `2026-07-28-plans-as-a-git-bug-backed-crdt-dag` (Phase 5) the plan/phase
state lives in **git-bug**, out of the working tree (Decision Log D5/D6). A plan is a
`kind:plan` bug; each phase (a DAG node) is a comment; **per-phase status is a
`phase/<slug>:<state>` label**. That label set — not a `.claude/progress/*` file — is
the durable audit/resume trace. Because it is stored in `refs/bugs/*` (global to the
repo, synced by lefthook), it survives compaction and `git clean -fdx`, and multiple
sessions on one worktree read/write it without contending on the tree.

> The former `.claude/progress/<file>.md` ledger is **retired**. Do not create, read, or
> write it. A resumed run reconstructs progress from the phase status labels.

## Role — the durable audit/resume trace

Together with the phase commit it records, each `phase/<slug>:complete` label is a
checkpoint: it persists the route-relevant fact "this phase is done" so a resumed run —
after compaction, a crash, or a fresh session — reconstructs progress and skips completed
phases without re-running any agent (`standards:coding-standards` →
`references/workflow/01-WorkflowRouteDiscipline.md`, checkpoint/resume discipline). See
`plan-lifecycle:plan-implement` → Checkpoint/resume discipline for how the run consumes this trace.

## On plan start — check before doing anything

Resolve the plan-bug and read the ready/blocked partition. Any phase already
`complete` is in git; resume at the first not-complete phase in dependency order:

```bash
eval "$(harness exec plan-resolve.sh "<plan-id>")"   # SOURCE, PLAN_BUG_ID
if [[ "$SOURCE" == "gitbug" ]]; then
  harness exec plan-project.sh ready "$PLAN_BUG_ID"  # READY / BLOCKED
else
  echo "(no plan-bug — file fallback; read plans/$PLAN_FILE checklist markers)"
fi
```

Do not re-read, re-implement, or re-commit a phase whose status label is already
`complete`.

## After Step 13 (Commit) — record the phase

After `git commit` succeeds, flip the phase's status label to `complete` (a pure label
op — conflict-free with a concurrent flip on a different phase, D4) AND regenerate
`plans/<slug>.md` so it reflects the new marker (the file is a projection, D6) in one call
— `plan-sync-and-project.sh` collapses the write-then-reproject sequence so the two steps
cannot land out of order or leave the file stale after a failed write (bug cdc688b item 6):

```bash
harness exec plan-sync-and-project.sh phase-status \
  --plan "$PLAN_BUG_ID" --node "<phase-slug>" --state complete
```

**File-fallback (no plan-bug yet):** for a not-yet-imported plan, `SOURCE=file` — the
reversible path still applies: mark the phase's checklist items `[x]` in `plans/<file>`
and rely on the commit + `git log` as the resume trace (D9).

## After compaction

Trust the git-bug status labels and `git log` over context memory. The
`phase/<slug>:complete` labels are authoritative — use them to orient even when the
session has no recollection of writing them. If git-bug is somehow unavailable, recover
from `git log --oneline` and the file projection.
