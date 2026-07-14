---
name: code-review
description: This skill should be used after writing or modifying Swift files and before marking a phase complete. Produces a violation report at low or full effort; use low effort for phase gates, full effort for PRs.
allowed-tools: [Read, Bash, Skill, Agent]
---

# Code Review

## When to invoke

- After writing or modifying Swift source files (Step 5b in CLAUDE.md)
- Before creating a PR
- When the user asks for "low effort" review

## Review checklist

For each changed file:

### 1. Run `coding-standards`

Invoke the `coding-standards` skill and check every changed file against its quick-reference table.
Pay particular attention to:
- `@escaping` closures (use `async` or `borrowing`)
- Untyped `throws` (must be `throws(ErrorType)`)
- `Any` / `AnyObject` as type (use generics)
- `class` declarations outside macro targets (use `struct` or `actor`)
- No-arg functions (must be computed properties)
- Top-level free functions (must be `init` on return type)
- Methods >20 executable lines (refactor)

### 2. Migration constraints

Read `Evolution.md` for the current migration constraints. Apply every listed constraint as a hard error. Do not enumerate constraints here — derive them at runtime so the skill stays current across plans.

### 3. Surgical changes

Verify every changed line traces directly to the current phase's task.
Flag any "cleanup" that was not requested.

### 4. No speculative abstractions

No features beyond what the phase requires.
No "flexibility" or "configurability" not requested.
No error handling for impossible scenarios.

## Effort levels

**Low effort** (default for phase gates):
- Migration constraints
- Top violations from `coding-standards` quick reference
- Surgical-changes check

Run as a single sequential pass. No parallel dispatch needed.

**Full effort** (for PRs or when explicitly requested):

Read `AGENTS.md` at the repo root. It defines 10 review dimensions, each scoped to
a target type (non-macro production, macro targets, test targets, all).

Dispatch strategy depends on the size of the changed-file set:

| File count | Strategy |
|---|---|
| ≤ 10 files | `parallel-agents` — one agent per applicable dimension, all start simultaneously |
| > 10 files | `for-each` — iterate over files; each file-agent checks all applicable dimensions |
| > 10 files + max coverage | Hybrid — `parallel-agents` for dimensions; each dimension agent uses `for-each` over files |

For each dimension agent, supply:
1. The changed files that fall within the dimension's scope
2. The reference file paths listed in `AGENTS.md` for that dimension
3. The violation report format from `AGENTS.md`

After all agents return, deduplicate findings across dimensions (the same line may be flagged
by more than one dimension), then produce a consolidated report grouped by file.

## Report format

For each violation found:

```
FILE: Sources/Foo.swift:42
RULE: @escaping closure prohibited outside macro targets
CODE: func register(handler: @escaping () -> Void)
FIX:  func register() async -> Void
```

If no violations: "No violations found."
