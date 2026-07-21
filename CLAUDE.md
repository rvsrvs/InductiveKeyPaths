# InductiveKeyPath — CLAUDE.md

This file configures Claude Code for the InductiveKeyPath project.
Read it before any implementation work.

---

## Project overview

**InductiveKeyPath** is a Swift library providing Optics (Lens, Prism, Traversal) in Swift. The library evolves plan-to-plan.

Key reference documents (read them at the start of every session):

| File | Purpose |
|---|---|
| `Vision.md` | Foundational analysis expressed in Swift code for Swift programmers |
| `VisionSupplement.md` | The "theoretical" version of the Vision |
| `GeneralizedAlgebraicDataTypes.md` | an explanation of a feature Swift is missing that we have to work around. |

---

## Implementing a plan

Use `/plan-implement` (all phases) or `/phase-implement` (single phase). Run `/plan-review` before starting a new `PlanN.md`.

---

## First-time setup

After cloning, run once:

```bash
brew install lefthook git-bug
lefthook install
git bug user new
```

This installs git hooks that keep bug refs in sync with every push and pull.

---

## Tools

Prefer Xcode MCP tools over Bash for file operations. Prefer skills over MCP tools.
Invoke a skill with `/skill-name`. Use `Bash` only for git commands and files outside
the Xcode project tree (e.g. `CHANGELOG.md`, `CLAUDE.md`, `Evolution.md`).

Skills are project-local: use `.claude/skills/`, never `~/.claude/skills/`.

**Worktree path discipline:** In any session, run `git rev-parse --show-toplevel` to
find the actual working tree root. Always read and write `.claude/` files using that
root — never derive paths from the main repo when operating in a worktree. The Write
tool tracks reads by exact absolute path; reading the main repo copy and writing the
worktree copy are different paths and the write will be rejected.

**Session branch discipline:** At the very start of every session, run:

```bash
git branch --show-current
```

Verify the result against this worktree map:

| Worktree directory | Branch |
|---|---|
| `.worktrees/claude` | `wt/claude` |
| `.worktrees/wiki` | `wt/wiki` |
| `.worktrees/docc` | `wt/docc` |
| `.worktrees/vision` | `wt/vision` |
| `.worktrees/scratch` | `wt/scratch` |

If the current branch does not match the session's assigned branch: **stop immediately and report the mismatch.** Do not switch branches, rebase, reset, or use any other mechanism to move to the correct branch. Git's refusal to share a branch across worktrees is the enforcement mechanism — not an obstacle to route around. The user must fix the assignment externally.

---

## Code conventions

Run `/coding-standards` for all rules, rationale, and the exception process.

### Scope

All production Swift except macro implementation targets (check `Package.swift`). Generated macro call-site code is also subject.

### Package.swift

> **Changes to `Package.swift` dependencies require explicit user approval before any edit.**
> Never add, remove, or version-bump a dependency without asking first.

### Build requirement

> **ZERO WARNINGS IS MANDATORY.** `Package.swift` passes `-warnings-as-errors`.
> A warning is a build failure. Do not suppress with `nonisolated(unsafe)` or
> `@unchecked Sendable` unless the plan explicitly calls for it.

### Migration constraints

Read `Evolution.md` for current constraints; all listed constructs are hard errors.

---

## Plan and phase numbering

Plans numbered 1–6 (with 4a/4b); phases start at 1. Checklist markers: `[ ]` not started · `[x]` complete · `[~]` in progress · `[!]` blocked.

Plan files live in `plans/PlanN.md`. The index of all plans with status, PR, and version tag links is `plans/INDEX.md`.

---

## Working guidelines

- State assumptions explicitly. Surface tradeoffs. Ask rather than guess on architectural decisions.
- Minimum code for the task. No speculative features, abstractions, or error handling.
- Touch only what the task requires. Don't clean up unrelated code.
- Transform tasks into verifiable goals. Define "done" before starting.

### Repeatable-process principle

> Any step that must execute identically on every invocation belongs in a script or a CLI tool —
> never in skill prose. AI handles judgment and ambiguity; scripts handle repetition. Decision
> order: (1) use an existing brew-installable CLI if available; (2) otherwise write a script in
> `scripts/`.
