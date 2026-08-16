---
name: issue-fix-sweep
description: This skill should be used when asked to run a bug-fix sweep, start a nightly fix run, or process all open bugs automatically in priority order.
metadata:
  tier: pack
  pack: plan-lifecycle
  invocation: explicit
---

# Issue Fix Sweep

Process all open `kind:bug` entries in priority order — one bug at a time, one turn at a
time. Each bug's result appears in the conversation window as soon as its notification
arrives. Interrupted sweeps resume automatically: re-running re-enumerates from whatever
bugs are still open.

> **Preconditions:**
>
> - Xcode must be running (build and test steps require the Xcode MCP).
> - The git-bug store must be accessible (standard worktree setup; no lock contention).
> - Open bugs must already carry `priority:P*` labels. Run `/plan-lifecycle:issue-triage` first if any bugs
>   are untagged — untagged bugs are **skipped** by the sweep (not classified inline).

---

## Arguments

| Argument | Values | Default | Description |
|---|---|---|---|
| `--priority` | `P0` `P1` `P2` `P3` | (all tiers) | Limit to one priority tier. |

---

## How it works — one bug per turn

This skill runs as a **state machine driven by `<task-notification>` arrivals**. Each
response (whether the initial invocation or a notification-triggered continuation) does
exactly one unit of work:

1. Post the previous result (if a notification just arrived).
2. Re-enumerate open bugs.
3. If none remain → post final summary → **done**.
4. Take the **first** bug from the fresh enumeration.
5. Post its announcement.
6. Call `Workflow({ name: 'issue-fix', args: { bugId } })`.
7. **STOP.**

Because you re-enumerate on every turn, already-closed bugs vanish automatically.
No position index. No state file. Resume by re-invoking the skill — closed bugs won't appear.

---

## Invocation — follow this EXACTLY on every turn

### A. Enumerate (do this first, every time)

Run both Bash commands:

```bash
# 1. Total open bugs (all, including untagged)
TOTAL=$(harness exec plan-bug-enumerate.sh --kind bug \
  | wc -l | tr -d ' ')

# 2. Tagged bugs sorted P0→P3 (one line per bug: id<TAB>priority)
harness exec plan-bug-enumerate.sh --kind bug \
  | awk -F'\t' 'match($3, /priority:(P[0-3])/) { print $1 "\t" substr($3, RSTART+9, 2) }' \
  | sort -t$'\t' -k2,2
```

If `--priority P2` (or similar) was requested, append `| grep $'\t'P2$` after the sort.

### B. If a `<task-notification>` just arrived

Post the result **before** processing the next bug:

```text
→ action (fixed / closed-stale / closed-notapplicable / failed): one-line summary
```

### C. Check enumeration output

**If the tagged list is empty:** post the final summary (counts of each action) and stop.

### D. Process the next bug

Take the **first line** of the tagged enumeration output (highest priority open bug).

Post:

```text
**[Px — bugId] N tagged bugs remaining (of TOTAL total open)**
```

Then call:

```text
Workflow({ name: 'issue-fix', args: { bugId: '<id>' } })
```

### E. STOP IMMEDIATELY

**Do not write any more text. Do not call any more tools. End your response here.**

The `<task-notification>` will arrive when `plan-lifecycle:issue-fix` completes. That notification will
trigger your next response — at that point, go back to step A.

> **Why you must stop:** `Workflow()` returns a task ID immediately — the result is NOT
> yet available. If you write anything after the Workflow call, you will be fabricating
> results. The real result arrives later in a `<task-notification>`. Only post results
> from actual notifications.

---

## Per-Bug Handling

Each bug is assessed, fixed or closed, and recorded by `/plan-lifecycle:issue-fix`. See that skill for
the full protocol.

---

## Related Skills

- `/plan-lifecycle:issue-fix` — fix or close a single bug by ID
- `/plan-lifecycle:issue-triage` — classify and label open bugs by severity; run this first
- `/plan-lifecycle:issue-review` — inspect, annotate, label, or close a specific bug

---

`assets/graph-direct.mmd` · `assets/graph-direct.png` — first-degree invocation graph.
`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — full transitive invocation graph.
