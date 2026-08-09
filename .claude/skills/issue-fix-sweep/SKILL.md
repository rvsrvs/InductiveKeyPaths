---
name: issue-fix-sweep
description: This skill should be used when asked to run a bug-fix sweep, start a nightly fix run, or process all open bugs automatically in priority order.
version: 1.0.0
date: 2026-08-08
---

# Issue Fix Sweep

Enumerate all open `kind:bug` entries, classify them by severity (P0–P3), then attempt to
fix or close each one serially — highest priority first.

> **Preconditions:**
>
> - Xcode must be running (build and test steps require the Xcode MCP).
> - The git-bug store must be accessible (standard worktree setup; no lock contention).
> - Intended for unattended overnight runs. The sweep serialises bugs; it does not fan out.

Implemented by the `issue-fix-sweep` workflow (`.claude/workflows/issue-fix-sweep.js`),
which in turn calls the `issue-fix` workflow (`.claude/workflows/issue-fix.js`) for each bug.

---

## Invocation

Invoke the `issue-fix-sweep` workflow via the Workflow tool:

```text
Workflow({ name: 'issue-fix-sweep' })
```

No args are required. To limit token spend on large bug counts, pass a budget directive
(`+500k`) before invoking — the sweep checks `budget.remaining()` before each bug.

The workflow returns:

| Field | Description |
|---|---|
| `report` | Markdown table summarising all outcomes |
| `totalCount` | Total open bugs found at triage time |
| `results` | Array of per-bug result objects |
| `counts` | `{ fixed, closed-stale, closed-notapplicable, failed, error }` |

---

## Per-Bug Handling

Each bug is processed by `/issue-fix`. See that skill for the full assessment, fix,
and recording protocol.

---

## Triage Phase

Before fix attempts begin, the sweep enumerates all open `kind:bug` entries and classifies
them by severity (P0–P3). Bugs are processed in priority order within the workflow; no
Markdown report is produced at this stage. See `/issue-triage` for the standalone reporting
equivalent.

---

## Related Skills

- `/issue-fix` — fix or close a single bug by ID
- `/issue-triage` — produce a standalone priority report without attempting fixes
- `/issue-review` — inspect, annotate, label, or close a specific bug

---

`assets/graph-direct.mmd` · `assets/graph-direct.png` — first-degree invocation graph (this skill and its direct callees).
`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — full transitive invocation graph (auto-generated).
