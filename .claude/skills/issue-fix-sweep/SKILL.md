---
name: issue-fix-sweep
description: This skill should be used when asked to run a bug-fix sweep, start a nightly fix run, or process all open bugs automatically in priority order.
version: 1.1.0
date: 2026-08-09
---

# Issue Fix Sweep

Enumerate all open `kind:bug` entries, read persisted `priority:P*` labels, then attempt to
fix or close each tagged bug serially — highest priority first.

> **Preconditions:**
>
> - Xcode must be running (build and test steps require the Xcode MCP).
> - The git-bug store must be accessible (standard worktree setup; no lock contention).
> - Open bugs must already carry `priority:P*` labels. Run `/issue-triage` first if any bugs
>   are untagged — untagged bugs are **skipped** by the sweep (not classified inline).

The sweep is **conversation-driven**: each bug result is reported here in the conversation
window as it finishes, not held until the end.

---

## Recommended Workflow

Run `/issue-triage` before `/issue-fix-sweep` to ensure all bugs carry priority labels:

```text
# Step 1: Triage all open bugs (near-instant if already labeled)
Workflow({ name: 'issue-triage' })

# Step 2: Fix all tagged bugs in priority order
Workflow({ name: 'issue-fix-sweep' })
```

If `issue-triage` was run recently and all bugs are already labeled, Mode 1 returns
instantly (no LLM calls). Running it before a sweep costs nothing on a pre-triaged store.

---

## Arguments

| Argument | Values | Default | Description |
|---|---|---|---|
| `--priority` | `P0` `P1` `P2` `P3` | (all tiers) | Limit the sweep to one priority tier. Use when running parallel sweeps on separate worktrees (e.g. P1 on slot2, P2 on slot3). |

---

## Invocation

The sweep runs in two steps driven from the conversation:

### Step 1 — Prepare

Call the `issue-fix-sweep` workflow to get a priority-sorted bug list:

```text
# All tiers (default)
Workflow({ name: 'issue-fix-sweep' })

# Single tier (e.g. P2 only)
Workflow({ name: 'issue-fix-sweep', args: { priority: 'P2' } })
```

Wait for the completion notification. The workflow **Prepare** phase:

1. Enumerates all open `kind:bug` entries via `plan-bug-enumerate.sh --kind bug`.
2. Reads the `labels` column in pure JS — splits bugs into `tagged` (has `priority:P*`)
   and `untagged` (no priority label).
3. If any bugs are untagged, emits a persistent warning with their IDs:

   ```text
   Warning: 3 bugs have no priority label and will be skipped.
   Run: /issue-triage with these IDs: abc1234 def5678 ghi9012
   ```

   Paste those IDs as `args.bugIds` in a `/issue-triage` Mode 2 call to label them, then
   re-run the sweep.

4. Sorts `tagged` bugs P0 → P3.
5. Continues to the serial Sweep phase.

The workflow returns:

| Field | Description |
|---|---|
| `bugs` | Priority-sorted array of `{ id, title, priority, notes }` (tagged only) |
| `totalCount` | Total open bugs found (tagged + untagged) |

When the notification arrives, report a triage summary to the user:

```text
Prepare complete: N bugs — X P0, Y P1, Z P2, W P3 (M untagged, skipped). Starting fix loop…
```

### Step 2 — Fix loop (conversation-driven)

Iterate through `bugs` **serially**, highest priority first. For each bug:

1. **Announce** the bug in the conversation before starting:

   ```text
   **[n/total] P0 — bugId: title**
   ```

2. **Call** the `issue-fix` workflow:

   ```text
   Workflow({ name: 'issue-fix', args: { bugId: bug.id } })
   ```

3. **Wait** for the completion notification.

4. **Report** the result immediately in the conversation:

   ```text
   → action (fixed / closed-stale / closed-notapplicable / failed): one-line summary
   ```

5. Check the token budget before the next bug. If `budget.total` is set and
   `budget.remaining() < 50000`, stop and report how many bugs remain.

### Step 3 — Final summary

After the loop, post a Markdown summary table in the conversation:

```text
| ID | Title | Priority | Outcome | Summary |
|---|---|---|---|---|
| abc1234 | ... | P1 | fixed | ... |
```

Followed by counts: `Fixed: N | Closed-stale: N | Closed-N/A: N | Failed: N | Errors: N`

---

## Per-Bug Handling

Each bug is processed by `/issue-fix`. See that skill for the full assessment, fix,
and recording protocol.

---

## Prepare Phase (detail)

The Prepare phase replaces the former Triage phase. It is pure JS with no LLM agents —
all priority information comes from persisted `priority:P*` labels in the git-bug store
(written by a prior `/issue-triage` run). This makes the sweep startup near-instant
regardless of how many bugs are in the store.

| Former Triage phase | Prepare phase |
|---|---|
| Enumerate + group + LLM classify (~4–6 agents) | Enumerate + label-parse in pure JS (no LLM) |
| Re-classified every sweep run | Reads persisted labels; stale only if bugs added since last triage |
| No warning for untagged bugs | Warns with bug IDs; skips untagged bugs |

---

## Related Skills

- `/issue-fix` — fix or close a single bug by ID
- `/issue-triage` — classify and label open bugs by severity; run this first
- `/issue-review` — inspect, annotate, label, or close a specific bug

---

`assets/graph-direct.mmd` · `assets/graph-direct.png` — first-degree invocation graph (this skill and its direct callees).
`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — full transitive invocation graph (auto-generated).
