---
name: issue-fix-sweep
description: This skill should be used when asked to run a bug-fix sweep, start a nightly fix run, or process all open bugs automatically in priority order.
version: 2.2.0
date: 2026-08-10
---

# Issue Fix Sweep

Enumerate all open `kind:bug` entries, read persisted `priority:P*` labels, then attempt to
fix or close each tagged bug serially — highest priority first. Each bug result is reported
as a conversation text message so progress is visible in all contexts (Xcode and CLI).

> **The bug store is the checkpoint.** Each bug is closed the moment it is resolved. If
> interrupted, re-running the sweep re-enumerates open bugs — already-processed bugs have
> been closed and simply won't appear. No separate checkpoint file is needed.
>
> **Preconditions:**
>
> - Xcode must be running (build and test steps require the Xcode MCP).
> - The git-bug store must be accessible (standard worktree setup; no lock contention).
> - Open bugs must already carry `priority:P*` labels. Run `/issue-triage` first if any bugs
>   are untagged — untagged bugs are **skipped** by the sweep (not classified inline).

---

## Recommended Workflow

Run `/issue-triage` before `/issue-fix-sweep` to ensure all bugs carry priority labels:

```text
# Step 1: Triage all open bugs (near-instant if already labeled)
Workflow({ name: 'issue-triage' })

# Step 2: Fix all tagged bugs in priority order
Workflow({ name: 'issue-fix-sweep' })
```

---

## Arguments

| Argument | Values | Default | Description |
|---|---|---|---|
| `--priority` | `P0` `P1` `P2` `P3` | (all tiers) | Limit the sweep to one priority tier. Use when running parallel sweeps on separate worktrees (e.g. P1 on slot2, P2 on slot3). |

---

## Invocation

### Step 1 — Prepare

Run the enumeration script directly via Bash tool (no agent needed to copy script output):

```bash
/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug
```

Capture the full stdout. Pass it to the workflow for pure-JS sorting and filtering:

```text
# All tiers (default)
Workflow({ name: 'issue-fix-sweep', args: { bugsRaw: '<full stdout from above>' } })

# Single tier (e.g. P2 only)
Workflow({ name: 'issue-fix-sweep', args: { bugsRaw: '<full stdout>', priority: 'P2' } })
```

Wait for the completion notification. When it arrives, post a triage summary:

```text
Prepare complete: N bugs — X P0, Y P1, Z P2, W P3 (M untagged, skipped). Starting fix loop…
```

### Step 2 — Fix loop (sequential Workflow calls)

Iterate through `result.bugs` one bug at a time. For **each** bug:

1. **Post a text message** announcing the bug before calling anything:

   ```text
   **[n/total] P2 — bugId: title**
   ```

2. **Call** the `issue-fix` workflow and wait for its notification:

   ```text
   Workflow({ name: 'issue-fix', args: { bugId: bug.id } })
   ```

   > **CRITICAL — one at a time:** Never call `Workflow({ name: 'issue-fix' })` for multiple
   > bugs in the same message. Dispatch one call, receive its notification, post the result,
   > then dispatch the next. This is what makes each result visible in the conversation window.

3. **Post a text message** with the result immediately after the notification arrives:

   ```text
   → action (fixed / closed-stale / closed-notapplicable / failed): one-line summary
   ```

4. Move to the next bug.

### Step 3 — Final summary

After the loop, post a Markdown table:

```text
| ID | Title | Priority | Outcome | Summary |
|---|---|---|---|---|
| abc1234 | ... | P2 | fixed | ... |
```

Followed by counts: `Fixed: N | Closed-stale: N | Closed-N/A: N | Failed: N | Errors: N`

---

## Resuming after interruption

**No manual resume step is needed.** Each bug is closed by `issue-fix` the moment it is
resolved. If the sweep is interrupted, just re-run from Step 1 — the re-enumeration will
return only still-open bugs, so the loop automatically continues from where it left off.

---

## Per-Bug Handling

Each bug is processed by `/issue-fix`. See that skill for the full assessment, fix, and
recording protocol.

---

## Related Skills

- `/issue-fix` — fix or close a single bug by ID
- `/issue-triage` — classify and label open bugs by severity; run this first
- `/issue-review` — inspect, annotate, label, or close a specific bug

---

`assets/graph-direct.mmd` · `assets/graph-direct.png` — first-degree invocation graph.
`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — full transitive invocation graph.
