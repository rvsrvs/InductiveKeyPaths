---
name: issue-fix-sweep
description: This skill should be used when asked to run a bug-fix sweep, start a nightly fix run, or process all open bugs automatically in priority order.
version: 2.3.0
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

## Arguments

| Argument | Values | Default | Description |
|---|---|---|---|
| `--priority` | `P0` `P1` `P2` `P3` | (all tiers) | Limit the sweep to one priority tier. Use when running parallel sweeps on separate worktrees (e.g. P1 on slot2, P2 on slot3). |

---

## Invocation

One call. The workflow enumerates, sorts, and processes every bug itself.

```text
# All tiers (default)
Workflow({ name: 'issue-fix-sweep' })

# Single tier only (e.g. P2)
Workflow({ name: 'issue-fix-sweep', args: { priority: 'P2' } })
```

The workflow logs each result (`→ fixed / closed-stale / closed-notapplicable / failed: …`)
immediately as each bug completes, and prints a final count when done.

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
