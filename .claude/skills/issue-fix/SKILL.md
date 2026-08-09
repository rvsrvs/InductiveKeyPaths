---
name: issue-fix
description: This skill should be used when asked to fix, diagnose, or close a specific bug entry in the git-bug store by its ID, or when an automated sweep delegates a single-bug fix task.
version: 1.0.0
date: 2026-08-08
---

# Issue Fix

Assess a single `kind:bug` entry and either close it (stale or not applicable) or attempt
a targeted fix — writing and running tests to verify the change — then record the outcome
via a comment.

> **Precondition:** Xcode must be running. Build and test steps use `BuildProject` and
> `RunAllTests` from the Xcode MCP (`xcode-tools`). Raw `swift build` / `xcodebuild` are
> blocked by `block-raw-build.sh`.

Implemented by the `issue-fix` workflow (`.claude/workflows/issue-fix.js`).

---

## Invocation

Invoke the `issue-fix` workflow via the Workflow tool, passing `{ bugId: "<id>" }` as args:

```text
Workflow({ name: 'issue-fix', args: { bugId: '<id>' } })
```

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

When the decision is `fix`, the workflow:

1. Locates the defect location using `XcodeGrep` / `XcodeRead`.
2. Applies the minimal change addressing the root cause — no unrelated cleanup.
3. Writes a new `@Test` (Swift Testing, `import Testing`) or updates an existing test
   that reproduces the bug and verifies the fix. If a unit test genuinely cannot be
   written, the summary must explain why.
4. Builds via `BuildProject`. Zero warnings — the project treats warnings as errors.
5. Runs `RunAllTests`. All tests must pass.
6. Commits via the `git-commit` skill (invoked with the Skill tool inside the workflow
   subagent to preserve all pre-flight gates).

A fix is `success: true` only when the build and all tests pass and a commit is recorded.

---

## Outcomes

The workflow closes resolved bugs with a rationale comment and leaves failed fixes open.
All recording is handled by `issue-fix.js` via `issue-review.sh`.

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
- `/issue-fix-sweep` — run an unattended serial sweep over all open bugs

---

`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — invocation graph.
