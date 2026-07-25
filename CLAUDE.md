# InductiveKeyPath — CLAUDE.md

This file configures Claude Code for the InductiveKeyPath project.
Read it before any implementation work.

---

## Project overview

**InductiveKeyPath** is a Swift library for providing what are commonly referred to in functional programming as Optics. The library is never "done";
it evolves from plan to plan.

Key reference documents (read them at the start of every session):

| File | Purpose |
|---|---|
| `Vision.md` | Foundational analysis expressed in Swift code for Swift programmers |
| `VisionSupplement.md` | The "theoretical" version of the Vision |
| `GeneralizedAlgebraicDataTypes.md` | an explanation of a feature Swift is missing that we have to work around. |

---

## Before implementing a plan

When a new `PlanN.md` has been created (by `plan-create` or manually), run the
`plan-review` skill against it **before starting Phase 1**. The skill evaluates the
plan for structural conformance, phase gate completeness, code example quality, and
naming conventions, then produces a prioritized recommendation table. Fix all
**Must fix** items before proceeding. **Should fix** items should be addressed unless
there is a documented reason to defer them.

---

## Implementing a phase

When asked to **"implement Phase N of PlanM"**:

### Step 1 — Orient

First, invoke the `phase-ledger` skill to check for a progress ledger. Any phase
already recorded there is complete — skip it and resume at the first unlisted phase.

Then read, in order:
1. `VisionSupplement.md` — to stay grounded in the underlying theory
2. `Vision.md` — for cross-plan constraints and migration rules
3. The full `PlanM.md` — for the complete phase list, design notes, and code
4. `CHANGELOG.md` — to confirm which phases are already recorded as complete

Then surface prior-phase lessons: pull the recalled memories (`feedback`/`project`
notes) and `CHANGELOG.md` caveats relevant to the types, macros, and skills this phase
will touch — e.g. macro `some` return-type limits, prism composition typing — and treat
them as constraints on the implementation, not just background. A known wall re-hit is an
expensive rollout wasted.

### Step 2 — Verify prerequisites

Find the target phase in `PlanM.md`. Every phase has a **Prerequisites** line.
Read the checklist of the preceding phase and confirm every item is marked
`[x]`. If any item is unchecked, **stop and report** — do not implement the
requested phase until the prerequisite phase is verified complete.

If the codebase state conflicts with what the checklist claims (e.g. a file is
                                                                empty but is marked `[x]`), report the discrepancy and ask the user how to
proceed before making any changes.

### Step 3 — Resolve ambiguity

Before writing any code, use `AskUserQuestion` for anything that is:
    - Not specified in the plan
- Specified but contradictory
- A genuine design choice the plan leaves open

Do not guess on architectural decisions. Also surface questions mid-phase if
an unexpected state is discovered. One targeted question is better than
proceeding on a wrong assumption.

### Step 4 — Implement

Follow the **Steps** section of the phase exactly. Where the plan provides
code examples, use them as the canonical implementation. Do not add features,
abstractions, or error handling beyond what the phase explicitly requires.

For any file in `Views/` or `Views/Components/`, invoke the
`xcode-integration:swiftui-specialist` skill before writing the view body to
confirm current API usage and patterns.

After writing each file, run `XcodeRefreshCodeIssuesInFile` for a fast
diagnostics pass. Fix any errors before moving on.

### Step 5 — Build check

Every phase ends with a **BUILD CHECK** item in the checklist. Run
`BuildProject` and confirm there are **no errors AND no warnings**.

> **ZERO WARNINGS IS MANDATORY.** `Package.swift` passes `-warnings-as-errors`
> to every target, so a warning IS a build failure. Do not mark a phase complete
> until `BuildProject` reports a clean build with an empty error list. If warnings
> appear, fix them before proceeding — do not suppress them with `nonisolated(unsafe)`
> or `@unchecked Sendable` unless the plan explicitly calls for it and documents why.

**On any failure — reflect before fixing.** `BuildProject` is the most expensive step
in the loop, so mine each run for maximum signal: **collect** the complete error+warning
set (not just the first), **diagnose** the shared root-cause class in one pass (API
hallucination / coding-standards violation / warning-as-error / law-or-property failure /
logic bug), **fix all instances** of each cause together, then rebuild **once**. Fixing
one error and immediately rebuilding spends a full build per error. This reflect-before-fix
rule applies to every gate below (`XcodeRefreshCodeIssuesInFile`, `code-review`, `swiftlint`).

### Step 5b — Code review

Run the `code-review` skill (low effort) against the files changed by this
phase. This invokes `coding-standards` for the full prohibited-construct check
and verifies the Plan 1 → Plan 2 migration constraints from `Evolution.md`
(`no deinit`, `no weak self in stored closures`, `no inheritance`).
Fix any violations before proceeding.

### Step 5c — Format and lint

Run `swiftformat .` and `swiftlint` on the changed files before marking a
phase complete. Both tools run automatically as pre-commit hooks; running them
manually here prevents surprises at commit time.

```bash
swiftformat .
swiftlint
```

`swiftformat .` rewrites files in place. Stage any reformatted files as part
of the same phase commit — do not let formatting changes bleed into the next
phase. `swiftlint` must report zero violations. Fix all violations before
proceeding.

### Step 6 — Mark the checklist

In `PlanM.md`, change every `[ ]` in the completed phase's **Checklist**
section to `[x]`. Do not alter any other phase's checklist.

### Step 7 — Update CHANGELOG.md

Prepend a new entry to `CHANGELOG.md` (just below `## [Unreleased]`) using
the structure below. Also update the **Evolution series — overall progress**
table at the bottom to reflect the newly completed phase.

```markdown
## [Plan M — Phase N] — YYYY-MM-DD

### Context

**Plan series:** Plan M of 6 (see Evolution.md).
**Phase goal:** <one sentence from the phase's Goal section>

### Added
- <file> — <what was added and why>

### Changed
- <file> — <what changed and why>

### Removed
- <file> — <what was deleted and why>

### Build
- Clean build ✓ — <one sentence on build state and any caveats>
```

Omit sections that have no entries.

### Step 8 — Commit

Invoke the `git-commit` skill with:
- the files changed by this phase (plus `PlanM.md` and `CHANGELOG.md` from Steps 6–7)
- title: `Plan M · Phase N — <Phase Title>`
- body: 2–4 sentence summary matching the CHANGELOG entry

After committing, invoke the `phase-ledger` skill to append a completion record for
this phase. This protects the run from context compaction if more phases follow.

### Step 8a — Tag if this is the final phase of the plan

After committing, check whether this phase is the **last phase of Plan M**
(i.e., no higher-numbered phase exists in `PlanM.md`). If it is, create an
annotated tag on the HEAD commit:

```
git tag -a <version> -m "Plan M complete — <one-line summary from plan overview>"
```

Version numbers follow the minor-version scheme — one minor bump per plan:

| Plan | Version |
|---|---|
| Plan 1 | `0.1.0` |
| Plan 2 | `0.2.0` |
| Plan 3 | `0.3.0` |
| Plan 4 | `0.4.0` |
| Plan 5 | `0.5.0` |
| Plan 6 | `0.6.0` |

Confirm with `git log --oneline -1` that the tag lands on the correct commit.
If the final phase has no code changes (e.g., it is a pure documentation or
commit-consolidation phase), the tag still goes on its commit.

### Step 9 — Stop

Do **not** proceed to Phase N+1 or any other phase. Report completion and
wait for the next instruction.

---

## Tools

Always prefer Xcode MCP tools over shell commands for file operations:

| Task | Tool |
|---|---|
| Read a project file | `XcodeRead` |
| Write a project file | `XcodeWrite` |
| Search for a symbol or string | `XcodeGrep` |
| List files by glob | `XcodeGlob` |
| Fast compiler diagnostics | `XcodeRefreshCodeIssuesInFile` |
| Full build | `BuildProject` |
| Apple API lookup | `DocumentationSearch` |
| SwiftUI view guidance | `xcode-integration:swiftui-specialist` skill |
| Visual UI verification | `verify` skill |
| Coding standards review | `coding-standards` skill |
| Migration constraint check + standards | `code-review` skill (low effort) |
| Full-effort parallel review dispatch manifest | `AGENTS.md` (repo root) |
| Track/resume multi-phase progress | `phase-ledger` skill |
| Implement a single phase end-to-end | `phase-implement` skill |
| Brainstorm/design before planning | `plan-brainstorm` skill |
| Create a new PlanN.md | `plan-create` skill |
| Review a PlanN.md for conformance | `plan-review` skill |
| Create a new skill | `skill-creator` skill |
| Review a skill for SDO and quality | `skill-review` skill |
| Dispatch independent agents concurrently | `parallel-agents` skill |
| Iterate sequentially over a list of items | `for-each` skill |
| Set up an isolated worktree for an agent | `git-worktree` skill |
| Full-package coding-standards audit | `package-standards-review` skill |
| Pre-flight and commit | `git-commit` skill |
| Push with rebase and conflict detection | `git-push` skill |
| Create a pull request via GitHub CLI | `gh-pr-create` skill |
| Generate a Mermaid diagram for a .md file | `mermaid-diagram` skill |
| Verify lens P1–P8 formal properties | `lens-law-verifier` skill |
| Verify prism round-trip laws | `prism-law-verifier` skill |
| Check algebra operator correctness | `optic-algebra-checker` skill |
| Review code against Vision documents | `vision-consistency-review` skill |
| Read/write Obsidian wiki notes | `obsidian-markdown` skill |
| Interact with the vault via CLI | `obsidian-cli` skill |
| Extract clean markdown from a web URL | `obsidian-defuddle` skill |

**Skill-first rule:** When a skill and an MCP tool can both accomplish a task,
prefer the skill. Skills carry this project's context and produce more targeted
output. Use the `fetch` and `github` MCP servers only for tasks no skill covers
— fetching raw Swift Evolution proposal text, browsing source repositories
directly.

**Project skills** live in `.claude/skills/<skill-name>/SKILL.md` or `.claude/commands/<skill-name>.md`. Each skill directory may contain `scripts/` (bash utilities) and `references/` (reference documents) subdirectories. Invoke a skill with `/skill-name`.

Use `Bash` only for git commands and for reading/writing files that live
outside the Xcode project tree (e.g. `CHANGELOG.md`, `CLAUDE.md`, `Evolution.md`).

---

## Code conventions

For full rules, rationale, and the exception process, invoke the `coding-standards` skill.
The tables below are the authoritative quick reference.

### Scope

These rules apply to **all production Swift code except macro implementation targets**.
To identify which targets are macro implementations, check `Package.swift`.
Code **generated** by macros at the call site is subject to these rules.

### Package.swift

> **Changes to `Package.swift` dependencies require explicit user approval before any edit.**
> Never add, remove, or version-bump a dependency without asking first.

### Prohibited constructs

| Construct | Alternative |
|---|---|
| `Any`, `AnyObject` as type | Generic `<T>` constraint |
| `@escaping` closure | `async/await` or `borrowing` |
| `throws` (untyped) | `throws(ErrorType)` or `Result<T, E>` |
| `class` (runtime instantiation) | `struct` or `actor` |
| `Mirror`, `type(of:)` | Compile-time generics |
| `@objc`, `NSObject` | Pure Swift types |
| `@dynamicMemberLookup` | Static `KeyPath` |
| `any Protocol` in stored property | `some Protocol` or generic parameter |
| `DispatchQueue` | Structured concurrency (`async`/`Task`) |
| `NSString`, `NSArray` | Swift native types |
| `[Error]` collections | Generic `ErrorCollection<E>` |
| Untyped pointers | Typed `UnsafePointer<T>` |
| `.tab` trivia in macro code | `.spaces(n)` |
| Top-level free function | `init` on return type |
| No-arg `func foo() -> T` | Computed property `var foo: T` |
| Static builder function on another type | `init` on return type |
| Method body > 20 executable lines | Refactor into smaller `init`s or properties |
| Force unwrap `!` | `guard let`, `if let`, or typed throws |
| `Combine` framework | Swift `async`/`await` |
| Backwards-compatibility stubs for removed code | Delete the code |

### Allowed patterns

| Pattern | Example |
|---|---|
| Generic types | `struct Container<T>` |
| `async/await` | `func work() async` |
| `Actor` types | `actor DataStore` |
| `Atomics` | `ManagedAtomic<Int>` |
| Typed throws | `throws(MyError)` |
| `borrowing` / `consuming` / `inout` | `func f(borrowing x: T)` |
| `~Copyable` | `struct Handle: ~Copyable` |
| Opaque return types | `-> some Protocol` |
| `KeyPath` | `\Model.property` |
| Structs | `struct Model { }` |
| SIMD types | `SIMD4<Float>` |
| `.spaces(n)` trivia | `leadingTrivia: .spaces(4)` |
| `@inlinable` | Core logic; `@inlinable @inline(__always)` for wrappers |

### Naming and formatting

- PascalCase for types, camelCase for properties and methods
- 4-space indentation
- No comments except where the WHY is non-obvious (not the what)

### Migration constraints (Plan 1 → Plan 2+, from `Evolution.md`)

These are hard errors — flag and fix immediately:

| Constraint | Rule |
|---|---|
| `deinit` | Prohibited in any type |
| `weak self` in stored closure | Prohibited |
| Inheritance | No `class Foo: Bar` |

---

## Plan and phase numbering

Plans are numbered 1–6 (with 4a/4b). Each plan has a `PlanN.md` file.
Phases within a plan are numbered sequentially starting at 1. The status key
in every checklist is:

| Marker | Meaning |
|---|---|
| `[ ]` | Not started |
| `[x]` | Complete |
| `[~]` | In progress |
| `[!]` | Blocked |

## General Working Guidelines

Behavioral guidelines to reduce common LLM coding mistakes. Merge with project-specific instructions as needed.

**Tradeoff:** These guidelines bias toward caution over speed. For trivial tasks, use judgment.

### 1. Think Before Coding

**Don't assume. Don't hide confusion. Surface tradeoffs.**

Before implementing:
    - State your assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them - don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

### 2. Simplicity First

**Minimum code that solves the problem. Nothing speculative.**

- No features beyond what was asked.
- No abstractions for single-use code.
- No "flexibility" or "configurability" that wasn't requested.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.

Ask yourself: "Would a senior engineer say this is overcomplicated?" If yes, simplify.

### 3. Surgical Changes

**Touch only what you must. Clean up only your own mess.**

When editing existing code:
    - Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code, mention it - don't delete it.

When your changes create orphans:
    - Remove imports/variables/functions that YOUR changes made unused.
- Don't remove pre-existing dead code unless asked.

The test: Every changed line should trace directly to the user's request.

### 4. Goal-Driven Execution

**Define success criteria. Loop until verified.**

Transform tasks into verifiable goals:
    - "Add validation" → "Write tests for invalid inputs, then make them pass"
- "Fix the bug" → "Write a test that reproduces it, then make it pass"
- "Refactor X" → "Ensure tests pass before and after"

For multi-step tasks, state a brief plan:
    ```
    1. [Step] → verify: [check]
2. [Step] → verify: [check]
3. [Step] → verify: [check]
```

Strong success criteria let you loop independently. Weak criteria ("make it work") require constant clarification.
