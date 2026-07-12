---
name: code-review
description: Use after writing or modifying Swift files, before marking a phase complete (Step 5b in CLAUDE.md). Checks style violations, migration constraints, and coding-standards compliance.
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

### 2. Migration constraints (Plan 1 → Plan 2+)

These are hard errors from `Evolution.md`:
- No `deinit` in any type
- No `weak self` in stored closures
- No inheritance (`class Foo: Bar`)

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

**Full effort** (for PRs or when explicitly requested):
- All rules above
- Ownership defaults (`borrowing`/`consuming`/`inout` on all params)
- `~Copyable` defaults
- `async` defaults
- Full test coverage categories from `coding-standards` testing.md

## Report format

For each violation found:

```
FILE: Sources/InductiveKeyPath/Foo.swift:42
RULE: @escaping closure prohibited outside macro targets
CODE: func register(handler: @escaping () -> Void)
FIX:  func register() async -> Void
```

If no violations: "No violations found."
