---
name: issue-fix
description: This skill should be used when asked to fix, diagnose, or close a specific bug entry in the git-bug store by its ID, when a bug fix needs build and test verification before close, or when an automated sweep delegates a single-bug fix task.
allowed-tools: [Bash, Skill]
---

# Issue Fix

Assess a single `kind:bug` entry and either close it (stale or not applicable)
or attempt a targeted fix — writing and running tests to verify the change —
then record the outcome via a comment.

Implemented by the `issue-fix` workflow. Dual-dispatch (`.grok/workflows/README.md`):

| Host | File | Invoke |
|---|---|---|
| `claude` | `.claude/workflows/issue-fix.js` | Claude `Workflow` `name: issue-fix` |
| `grok` | `.grok/workflows/issue-fix.rhai` | Grok `workflow` `name: issue-fix` |

Build and test inside the workflow follow the active host: Xcode MCP
(`BuildProject` / `RunAllTests`) on Claude; `swift build` / `swift test` on
Grok (see `.grok/rules/01-tooling.md`).

---

## Invocation

```bash
HARNESS_SCRIPT="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/scripts/detect-agent-harness.sh"
HARNESS=$( [[ -f "$HARNESS_SCRIPT" ]] && /opt/homebrew/bin/bash "$HARNESS_SCRIPT" --print || echo "claude" )
```

Missing file for the host → fail-closed.

| Argument | Type | Description |
|---|---|---|
| `bugId` | string | git-bug ID of the `kind:bug` entry to assess |
| `skillDir` | string | `${CLAUDE_SKILL_DIR}` — this skill's directory |
| `projectDir` | string | `${CLAUDE_PROJECT_DIR}` — subject-repo root |

The workflow returns:

| Field | Values |
|---|---|
| `bugId` | The ID passed in `args` |
| `action` | `fixed` · `closed-stale` · `closed-notapplicable` · `failed` · `error` |
| `success` | `true` when the bug was closed (fixed or dismissed) |
| `summary` | One-paragraph account of what was done or what blocked completion |

---

## Decision Criteria

| Decision | When |
|---|---|
| `close-stale` | Referenced code, API, or condition no longer exists; the bug is obsolete |
| `close-notapplicable` | A design decision renders it moot; it is a duplicate; it describes intentional behaviour; or it is explicitly out of scope for this package |
| `fix` | The bug is real, the root cause is identifiable in the current codebase, and a targeted fix is feasible without a new plan |

---

## Fix Protocol

See `${CLAUDE_SKILL_DIR}/references/fix-protocol.md` — the workflow executes these phases internally.

---

## Outcomes

The workflow closes resolved bugs with a rationale comment and leaves failed
fixes open. Recording goes through `issue-review.sh`.

| Result | Outcome |
|---|---|
| Stale / not applicable | Comment with rationale → close |
| Fix succeeded | Comment with change summary and test → close |
| Fix failed | Comment with attempted steps and blocker → left open for manual follow-up |

---

## Related Skills

- `/issue-review` — inspect, annotate, label, or close a specific bug
- `/issue-triage` — enumerate and prioritize all open bugs
- `/issue-create` — create a new `kind:bug` entry
- `/issue-fix-sweep` — unattended serial sweep over all open tagged bugs

---

`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — invocation graph.
