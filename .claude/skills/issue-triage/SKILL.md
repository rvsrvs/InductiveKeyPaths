---
name: issue-triage
description: This skill should be used when starting a session before plan selection, when a plan has just landed and follow-up bugs need identifying, or when asked to prioritize, categorize, or report on outstanding bugs.
---

# Issue Triage

Enumerate open `kind:bug` entries in the bug tracker, classify untagged bugs by severity in
parallel, persist priority decisions as `priority:P*` git-bug labels, and synthesize a
structured priority report. Implemented by the `issue-triage` workflow
(`.claude/workflows/issue-triage.js`).

> **Precondition:** Always enumerate via `plan-bug-enumerate.sh --kind bug` — the bleve index
> is stale on git-bug 0.10.1 and the `--kind bug` flag excludes `kind:plan` entries from the
> sweep.

For creating new issues, use `/issue-create`. For updating or closing a specific bug after
triage, use `/issue-review`.

---

## Priority Label Convention

Priority decisions are stored as `priority:P*` git-bug labels and persist across sessions.

| Label | Meaning |
|---|---|
| `priority:P0` | Blocking; no workaround; data-loss risk; CI/land path broken |
| `priority:P1` | Performance regression with measured numbers; hard workflow stall |
| `priority:P2` | Design-question or taxonomy bug with a known resolution path not yet implemented; soft degradation where a workaround exists and there is no data-loss risk. When a bug is *purely* a deferred design question with no observable workflow impact, prefer P3. |
| `priority:P3` | Out-of-scope; accepted residual; cosmetic or doc-only |

Labels are written by `plan-bug-set-priority.sh` (`.claude/scripts/`), which strips any
existing `priority:*` label before writing the new one (idempotent, atomic under flock).

---

## Invocation

Invoke the `issue-triage` workflow (`.claude/workflows/issue-triage.js`) via the Workflow
tool. It operates in two modes depending on whether `args.bugIds` is supplied.

### Mode 1 — Default (all open bugs)

Omit `args` or pass an empty object to triage all open bugs:

```text
Workflow({ name: 'issue-triage' })
```

**What the workflow does:**

1. **Enumerate** all open bugs via `plan-bug-enumerate.sh --kind bug`.
2. **Filter** — skip any bug that already carries a `priority:P*` label (pure JS, no LLM).
   If every bug is already labeled, return immediately:
   `"All N bugs already have priority labels."` — near-instant on second run.
3. **Classify** untagged bugs only via LLM agents (parallel group → classify pipeline).
4. **Write labels** — call `plan-bug-set-priority.sh` then `triage-cache-write.sh` for each newly classified bug; both must succeed.
   Individual errors are logged and skipped; they do not abort the run.
5. **Return** a report of newly labeled bugs only.

**Example output (second run on an already-triaged store):**

```text
All 14 bugs already have priority labels. (0 LLM calls made)
```

### Mode 2 — Targeted re-triage

Pass `args.bugIds` (string array) to re-triage specific bugs by ID:

```text
Workflow({ name: 'issue-triage', args: { bugIds: ['abc1234', 'def5678'] } })
```

**What the workflow does:**

1. **Enumerate** all open bugs, then filter to the requested IDs.
   Warn on any IDs not found in the store.
2. **Classify** the filtered set via LLM.
3. **Overwrite labels** — `plan-bug-set-priority.sh` removes any existing priority label
   before writing the new one.
4. **Return** a report showing old priority → new priority for each re-classified bug.

**When to use Mode 2:**

- A bug description changed and its priority needs re-assessment.
- A P3 has become P1 (escalation).
- `issue-fix-sweep` warned about untagged bugs and printed their IDs (paste them directly
  as `args.bugIds`).

**Example invocation after an `issue-fix-sweep` warning:**

```text
Workflow({
  name: 'issue-triage',
  args: { bugIds: ['abc1234', 'def5678', 'ghi9012'] }
})
```

---

## Actionability Compliance

After priority labeling, the workflow runs a **compliance sweep** over all enumerated open bugs.
A bug is compliant when all three fields are present:

| Field | Check |
|---|---|
| `Owner:` | Bug body contains a line matching `/^Owner:/m` |
| `Resolution:` | Bug body contains a line matching `/^Resolution:/m` |
| `horizon:*` | Bug carries at least one `horizon:<value>` label |

Non-compliant bugs that do not already carry `needs-actionability` are flagged by adding the
`needs-actionability` label (via `git bug bug label new`, under the store lock). The sweep is
idempotent — bugs already carrying `needs-actionability` are skipped.

When one or more bugs are flagged, the triage report includes an **Actionability Compliance**
section:

```text
Actionability Compliance: N bugs flagged `needs-actionability` (missing Owner/Resolution/Horizon).
These are NOT auto-closed. Run /issue-review on each to add fields or close manually.
```

If zero bugs are flagged, this section is omitted from the report.

> **Note:** `needs-actionability` flagging is retroactive — it applies to all open bugs,
> including those filed before the actionability gate was introduced. Flagged bugs are never
> auto-closed; a human must run `/issue-review` to supply the missing fields or close
> the bug manually.

---

## Related Skills

- `/issue-create` — create a new `kind:bug` or `kind:plan` entry
- `/issue-review` — show, annotate, label, or close a specific bug after triage
- `/issue-fix-sweep` — fix or close all open bugs in priority order (requires pre-triaged bugs)

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `.claude/skills/skill-review/scripts/refresh-graph.sh`.
