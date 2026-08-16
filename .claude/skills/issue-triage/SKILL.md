---
name: issue-triage
description: This skill should be used when classifying open kind:bug entries by severity, writing priority labels, and running an actionability compliance sweep — one bug at a time with visible per-bug output. Invoke before a bug-fix sweep, after a plan lands, or when asked to prioritize, categorize, or report on outstanding bugs.
metadata:
  tier: pack
  pack: plan-lifecycle
  invocation: explicit
---

# Issue Triage

Two-phase flow: (1) classify untagged bugs and write priority labels, (2) check each bug for
actionability compliance one at a time with visible per-bug output in the Xcode console.
Compliance results appear as conversation text — not hidden in workflow logs.

> **Precondition:** Always enumerate via `plan-bug-enumerate.sh --kind bug` — the bleve index
> is stale on git-bug 0.10.1 and the `--kind bug` flag excludes `kind:plan` entries from the
> sweep.

For creating new issues, use `/plan-lifecycle:issue-create`. For updating or closing a specific bug after
triage, use `/plan-lifecycle:issue-review`.

---

## Arguments

| Argument | Values | Default | Description |
|---|---|---|---|
| `args.all` | `true` / omit | omit | Re-evaluate **all** open bugs including pre-labeled ones. Default: untagged bugs only. |
| `args.bugIds` | `string[]` | omit | Targeted re-triage of specific bugs (Mode 2). Skips compliance sweep. |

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

## Compliance Labels

| Label | Meaning |
|---|---|
| `compliance-ok` | Bug passed the compliance check (Owner, Resolution, horizon all present) |
| `needs-actionability` | Bug is non-compliant — missing Owner, Resolution, or horizon |

These labels are written by the `plan-lifecycle:issue-compliance-check` workflow, one bug at a time.
Both labels are used by `scripts/enumerate-compliance-queue.sh` to skip already-decided bugs
on subsequent runs.

---

## How it works — two phases, state-machine driven

This skill runs as a **state machine driven by `<task-notification>` arrivals**. Each
response does one unit of work, then **STOPS**. The `<task-notification>` triggers the next.

### Phase 1 — Triage (classification + priority labels)

**Turn 1 (initial invocation, no notification present):**
Call `Workflow({ name: 'issue-triage', args })` — pass `args.all`, `args.bugIds` as given. Then **STOP**.

**Turn 2 (triage workflow notification arrives):**
Post the full triage report from the notification result, then proceed to Phase 2.

### Phase 2 — Compliance Sweep (one bug per turn)

**Every turn in Phase 2 (including Turn 2 after posting the triage report):**

#### A. Enumerate

```bash
# Compliance queue (respects args.all scope; outputs one bug ID per line)
/opt/homebrew/bin/bash "${CLAUDE_SKILL_DIR}/scripts/enumerate-compliance-queue.sh" ${ARGS_ALL:+--all}

# Total open bugs (for the count line)
TOTAL=$(harness exec plan-bug-enumerate.sh --kind bug | wc -l | tr -d ' ')
```

#### B. If a `<task-notification>` just arrived (compliance check result)

The result has the shape `{ bugId, action, reason }`. Post:

```text
→ compliance <action> (<bugId short>): <reason>
```

Where `action` is one of: `compliant` · `flagged` · `already-flagged` · `already-ok` · `error`.

#### C. Check enumeration output

**If the compliance list is empty:** post the final summary and stop:

```text
Compliance sweep complete. N compliant, M flagged, K skipped.
```

#### D. Process the next bug

Take the **first line** of the compliance enumeration (first bug needing a check).

Post:

```text
**compliance: <bugId short> — N bugs remaining**
```

Then call:

```text
Workflow({ name: 'issue-compliance-check', args: { bugId: '<fullId>' } })
```

#### E. STOP IMMEDIATELY

**Do not write any more text. Do not call any more tools. End your response here.**

See [`references/stop-protocol.md`](references/stop-protocol.md) for why stopping is required.

---

## Actionability Compliance Fields

A bug is compliant when all three are present:

| Field | Check |
|---|---|
| `Owner:` | Bug body contains a line matching `/^Owner:/m` |
| `Resolution:` | Bug body contains a line matching `/^Resolution:/m` |
| `horizon:*` | Bug carries at least one `horizon:<value>` label |

Non-compliant bugs get `needs-actionability`. They are NOT auto-closed — run `/plan-lifecycle:issue-review`
to add the missing fields or close manually.

---

## Related Skills

- `/plan-lifecycle:issue-create` — create a new `kind:bug` or `kind:plan` entry
- `/plan-lifecycle:issue-review` — show, annotate, label, or close a specific bug after triage
- `/plan-lifecycle:issue-fix-sweep` — fix or close all open bugs in priority order (requires pre-triaged bugs)
