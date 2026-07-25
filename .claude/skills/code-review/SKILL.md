---
name: code-review
description: This skill should be used when Swift files have been written or modified, before marking a phase complete, or before creating a PR.
allowed-tools: [Read, Bash, Skill, Agent]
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

Use the Agent tool with this prompt:

> You are an independent code reviewer. Assume nothing about code quality until you have read the changed files.
>
> Changed files: [list the changed files].
> Effort level: [low or full — default is low for phase gates].
>
> **Checklist (apply to each changed file):**
>
> 1. **Coding standards** — check against the quick-reference violations: `throws` (untyped), no-arg `func foo() -> T` (use computed property), method body >20 executable lines, top-level free function (use `init` on return type). Also check Embedded Swift restrictions (**[E]**) if the project targets Embedded Swift, and macro development rules (**[M]**) if the project has macro targets.
>
> 2. **Migration constraints** — read `Evolution.md` for the current prohibited constructs. Apply every listed constraint as a hard error. Run `scripts/check-prohibited.sh` if present.
>
> 3. **Surgical changes** — verify every changed line traces directly to the current phase's task. Flag any "cleanup" not requested.
>
> 4. **No speculative abstractions** — no features, flexibility, configurability, or error handling for impossible scenarios beyond what the phase requires.
>
> 5. **Lifetime-dependency correctness** — apply ONLY to files that use `~Escapable`, `@lifetime`, `Span`/`MutableSpan`/`OutputSpan`, or `borrowing`/`consuming`. Invoke the `swift-ownership-expert` skill and check each such site against its diagnostic→resolution table: every returned borrow has a declared source (`@lifetime(...)`), no `~Escapable` value is stored/returned/captured past its scope, and affine (`~Copyable`) values are consumed at most once. Skip this item entirely when no such construct appears in the changed files.
>
> **For full effort:** also read `references/dimensions.md` for the 10 review dimensions and dispatch one agent per applicable dimension (scoped to the file lists you received).
>
> **Report format** — for each violation:
>
> ```text
> FILE: Sources/Foo.swift:42
> RULE: @escaping closure prohibited outside macro targets
> CODE: func register(handler: @escaping () -> Void)
> FIX:  func register() async -> Void
> ```
>
> If no violations: "No violations found."
> For findings in files NOT in the changed-file list, include them in an `OUT-OF-SCOPE:` section at the end.
>
> Do not propose architectural changes.

Report the agent's verdict to the user.

---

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

Run `scripts/check-prohibited.sh` against changed Swift files to catch any Evolution.md-prohibited constructs not caught by the compiler.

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

Read `references/dimensions.md`. It defines 10 review dimensions, each scoped to
a target type (non-macro production, macro targets, test targets, all).

Dispatch strategy depends on the size of the changed-file set:

| File count | Strategy |
|---|---|
| ≤ 10 files | `parallel-agents` — one agent per applicable dimension, all start simultaneously |
| > 10 files | `for-each` — iterate over files; each file-agent checks all applicable dimensions |
| > 10 files + max coverage | Hybrid — `parallel-agents` for dimensions; each dimension agent uses `for-each` over files |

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
```

After receiving all agent reports, the orchestrating agent must file each out-of-scope finding as a bug before concluding the review:

```bash
git bug add -t "SHORT TITLE" -m "Noticed during code review.\n\nFile: Sources/Foo.swift:42\nIssue: <description>"
git bug label add <ID_PREFIX> out-of-scope
```

Or invoke `/log-bug` for each finding. Do not silently drop them.

## Capture recurring corrections

If a violation found here repeats one already corrected in an earlier review or
session, capture the underlying rule with `/learning-capture` so it stops
recurring — a repeated violation is a missing standing rule, not just a bug.
One-off violations need no capture: fix them and move on.
