---
name: issue-fix-sweep
description: This skill should be used when asked to run a bug-fix sweep, start a nightly fix run, or process all open bugs automatically in priority order.
version: 1.1.0
date: 2026-08-09
---

# Issue Fix Sweep

Enumerate all open `kind:bug` entries, classify them by severity (P0–P3), then attempt to
fix or close each one serially — highest priority first.

> **Preconditions:**
>
> - Xcode must be running (build and test steps require the Xcode MCP).
> - The git-bug store must be accessible (standard worktree setup; no lock contention).

The sweep is **conversation-driven**: each bug result is reported here in the conversation
window as it finishes, not held until the end.

---

## Invocation

The sweep runs in two steps driven from the conversation:

### Step 1 — Triage

Call the `issue-fix-sweep` workflow to get a priority-sorted bug list:

```text
Workflow({ name: 'issue-fix-sweep' })
```

Wait for the completion notification. The workflow returns:

| Field | Description |
|---|---|
| `bugs` | Priority-sorted array of `{ id, title, priority, notes }` |
| `totalCount` | Total open bugs found |

When the notification arrives, report a triage summary to the user:

```text
Triage complete: N bugs — X P0, Y P1, Z P2, W P3. Starting fix loop…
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

## Triage Phase

Before fix attempts begin, the sweep enumerates all open `kind:bug` entries and classifies
them by severity (P0–P3). See `/issue-triage` for the standalone reporting equivalent
(no fix attempts).

---

## Related Skills

- `/issue-fix` — fix or close a single bug by ID
- `/issue-triage` — produce a standalone priority report without attempting fixes
- `/issue-review` — inspect, annotate, label, or close a specific bug

---

`assets/graph-direct.mmd` · `assets/graph-direct.png` — first-degree invocation graph (this skill and its direct callees).
`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — full transitive invocation graph (auto-generated).
