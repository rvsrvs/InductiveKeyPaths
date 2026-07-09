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

## Implementing a phase

When asked to **"implement Phase N of PlanM"**:

### Step 1 — Orient

Read, in order:
1. `VisionSupplement.md` — to stay grounded in the underlying theory
2. `Vision.md` — for cross-plan constraints and migration rules
3. The full `PlanM.md` — for the complete phase list, design notes, and code
4. `CHANGELOG.md` — to confirm which phases are already recorded as complete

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

For any file in `Packages/ObservableBoxMacro/Sources/ObservableBoxMacro/`, invoke
the `macro-dev-standards` skill before writing code generation logic.

For any file in `Store/` (Plan 4+ — `AppStore.swift`, `AppReducer.swift`,
                          `Effect.swift`, `AppState.swift`), invoke the `udf-patterns` skill before writing.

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

### Step 5b — Code review

Run the `code-review` skill (low effort) against the files changed by this
phase. Specifically check for violations of the Plan 1 → Plan 2 migration
constraints in `Evolution.md` (`no deinit`, `no weak self in stored closures`,
                               `no inheritance`). Fix any violations before proceeding.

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

Construct a commit message that mirrors the CHANGELOG entry title and summary.
Stage only the files changed by this phase (never `git add -A`).

```
Plan M · Phase N — <Phase Title>

<2–4 sentence summary matching the CHANGELOG body>

Co-Authored-By: Claude Sonnet 4.6 <noreply@anthropic.com>
```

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
| Migration constraint check | `code-review` skill (low effort) |
| Macro code generation (Plan 2+) | `macro-dev-standards` skill |
| @ObservableBox expansion review | `observablebox-parity-check` skill |
| Observation behavior tests | `observation-behavior-tests` skill |
| UDF store/reducer/apply patterns (Plan 4+) | `udf-patterns` skill |
| Pure reducer unit test patterns (Plan 4+) | `reducer-testing` skill |
| Feature parity and isolation verification | `chronicle-verifier` skill |

**Skill-first rule:** When a skill and an MCP tool can both accomplish a task,
prefer the skill. Skills carry this project's context and produce more targeted
output. Use the `fetch` and `github` MCP servers only for tasks no skill covers
— fetching raw Swift Evolution proposal text, browsing source repositories
directly.

Use `Bash` only for git commands and for reading/writing files that live
outside the Xcode project tree (e.g. `CHANGELOG.md`, `CLAUDE.md`, `Evolution.md`).

---

## Code conventions

- `@Model final class` for SwiftData models
- 4-space indentation, PascalCase types, camelCase properties
- No comments except where the WHY is non-obvious
- No `Combine` — prefer Swift `async`/`await`
- No force unwraps
- Avoid backwards-compatibility stubs for removed code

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
