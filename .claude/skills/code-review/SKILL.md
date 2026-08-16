---
name: code-review
description: This skill should be used when Swift files have been written or modified, before marking a phase complete, or before creating a PR.
allowed-tools: [Read, Bash, Skill, Agent]
metadata:
  tier: pack
  pack: swift
  invocation: discovered
---

# Code Review

Dispatch code review to a fresh-context agent — do not run the review inline.

## Pre-filter (run before dispatch)

Before dispatching any agent, classify changed files by target scope so each dimension agent
receives only the files that apply to it. False positives drop sharply when a macro-codegen agent
never sees test files, or a testing agent never sees production sources.

Steps:

1. Read `Package.swift` and identify:
   - **macro targets** — targets whose names end in `Macros` or `MacroImpl`, or that depend on `swift-syntax` as a product (not just a transitive dep). Confirm by checking `targets[].name` and `targets[].dependencies`.
   - **test targets** — targets of type `.testTarget(...)`.
   - **production targets** — all remaining regular `.target(...)` entries.
2. Map each changed file to its target by path prefix (e.g. `Sources/InductiveKeyPathMacros/` → macro target).
3. Build three lists before dispatch:
   - `production_files` — files in production targets
   - `macro_files` — files in macro targets
   - `test_files` — files in test targets
4. When dispatching a dimension agent, pass only the list(s) its scope requires:

| Scope tag | Lists to pass |
|---|---|
| `non-macro production` | `production_files` |
| `macro targets only` | `macro_files` |
| `test targets only` | `test_files` |
| `all targets` | all three lists |

If a dimension's list is empty (no changed files in its scope), skip that dimension entirely.

## Dispatch

Use the Agent tool. Read the full prompt from `references/agent-brief.md` and substitute:

- `[list the changed files]` with the pre-filtered file lists from the step above
- `[effort level]` with `low` (default for phase gates) or `full` when explicitly requested

The brief references `scripts/check-prohibited.sh` for the prohibited-construct grep step.

Report the agent's verdict to the user.

---

## When to invoke — hard triggers

These are **mandatory, non-optional** invocations:

- **After writing or modifying any Swift source file** — invoke before marking a phase complete
  (Step 8 of `plan-lifecycle:phase-implement` post-flight; must not be skipped even when changes seem trivial)
- **Before creating a PR** — always at full effort

Soft trigger (invoke when explicitly requested):

- When the user asks for a "low effort" or "full" review on demand

## Effort levels

**Low effort** (default for phase gates):

- Migration constraints
- Top violations from `standards:coding-standards` quick reference
- Surgical-changes check

Run as a single sequential pass. No parallel dispatch needed.

**Full effort** (for PRs or when explicitly requested):

Read `references/dimensions.md`. It defines 10 review dimensions, each scoped to
a target type (non-macro production, macro targets, test targets, all).

Dispatch strategy depends on the size of the changed-file set:

| File count | Strategy |
|---|---|
| ≤ 10 files | `core:parallel-agents` — one agent per applicable dimension, all start simultaneously |
| > 10 files | `core:for-each` — iterate over files; each file-agent checks all applicable dimensions |
| > 10 files + max coverage | Hybrid — `core:parallel-agents` for dimensions; each dimension agent uses `core:for-each` over files |

For each dimension agent, supply:

1. The changed files that fall within the dimension's scope
2. The reference file paths listed in `references/dimensions.md` for that dimension
3. The violation report format from the "Report format" section below

After all agents return, deduplicate findings across dimensions (the same line may be flagged
by more than one dimension), then produce a consolidated report grouped by file.

## Report format

For each violation found:

```text
FILE: Sources/Foo.swift:42
RULE: @escaping closure prohibited outside macro targets
CODE: func register(handler: @escaping () -> Void)
FIX:  func register() async -> Void
```

If no violations: "No violations found."

## Out-of-scope findings

If the review agent notices issues in files **not** in the changed-file list, it should include them in a separate `OUT-OF-SCOPE` section at the end of its report:

```text
OUT-OF-SCOPE:
FILE: Sources/Foo.swift:42
ISSUE: <description>
REASON: <why it should eventually be fixed>
OWNER: <person | role | plan slug>
RESOLUTION: <how to fix — prose>
HORIZON: next-session|next-plan|next-minor|next-major|open|unknown
```

After receiving all agent reports, file each out-of-scope finding that has full actionability via
`/plan-lifecycle:issue-create`. For findings where OWNER, RESOLUTION, or HORIZON is `unknown`, include them in the
review report's OUT-OF-SCOPE section as informational notes only — do not file.

```bash
harness exec issue-create.sh \
  --kind bug \
  --title "<SHORT TITLE>" \
  --body "Noticed during code review.\n\nFile: <file:line>\nIssue: <description>" \
  --label out-of-scope \
  --owner "<OWNER>" \
  --resolution-path "<HOW TO FIX>" \
  --defer-horizon "<HORIZON>" \
  --force-create
```

Do not silently drop findings — either file them or include them as informational notes.

## Capture recurring corrections

If a violation found here repeats one already corrected in an earlier review or
session, capture the underlying rule with `/meta:learning-capture` so it stops
recurring — a repeated violation is a missing standing rule, not just a bug.
One-off violations need no capture: fix them and move on.

## Post-completion audit (optional)

After this skill completes, run:

```bash
harness exec session-subagent-audit.sh \
  --since-minutes 90 --sidechains
```

to audit spawned subagent contexts and surface scriptability candidates.
