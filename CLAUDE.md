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
brew install swiftlint swiftformat shellcheck shfmt markdownlint-cli2 vale
brew install mermaid-cli
lefthook install
git bug user new
```

The first line installs git hooks that keep bug refs in sync with every push and pull.
The second installs the linters and formatters the process depends on: `swiftlint`
and `swiftformat` for Swift, `shellcheck` and `shfmt` for bash scripts,
`markdownlint-cli2` for markdown structure, and `vale` for markdown prose. The
`git-commit` pre-flight enforces every one except `vale`; the `/code-review`,
`/script-review`, and `/markdown-review` skills all assume these are on `PATH`.
`vale` needs no `vale sync` — its styles are vendored under `.vale/styles/`.
The third installs `mermaid-cli`, which provides the `mmdc` renderer the
`/skill-graph` and `/mermaid-diagram` skills use to render `.mmd` sources to `.png`.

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

**Worktree branch discipline (MANDATORY PRE-FLIGHT).** Before beginning ANY work in a
`.worktrees/*` tree — a plan, a phase, or ad-hoc changes — run the gate as the very first
action, before reading, editing, building, or committing. `--rebase` also rebases the
worktree branch onto the latest `origin/master` so work never starts from a stale base:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase
```

If it exits non-zero, **HALT immediately and await instructions**: do not read, edit, build,
or commit; report to the user. A non-zero exit means the tree was detached or on the wrong
branch (a clean drift is auto-corrected onto its assigned branch; a dirty one stops without
changes), or the rebase onto master failed — a dirty tree, a failed fetch, or conflicts, in
which case the rebase is aborted and the tree restored. Never switch branches or resolve
conflicts yourself to "fix" it. This does **not** apply in the primary clone — there the gate
reports N/A and exits 0. The same script also runs as a `post-checkout` hook (reactive); the
pre-flight is the proactive counterpart that catches a tree left off-branch by a previous
session. (At commit time `git-commit` runs the plain `--preflight` without `--rebase`, since
the tree is intentionally dirty then.) Assigned branches:

| Worktree directory | Branch |
|---|---|
| `.worktrees/claude` | `wt/claude` |
| `.worktrees/wiki` | `wt/wiki` |
| `.worktrees/docc` | `wt/docc` |
| `.worktrees/vision` | `wt/vision` |
| `.worktrees/scratch` | `wt/scratch` |

---

## Code conventions

Run `/coding-standards` for all rules, rationale, and the exception process.

> **ZERO WARNINGS IS MANDATORY** — `Package.swift` treats warnings as errors; fix all before marking a phase complete.
> **Package.swift dependency changes require explicit user approval** before any edit.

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
- Read `.claude/learnings.md` at the start of implementation work. When a correction recurs, capture the rule with `/learning-capture`; escalate a repeated lesson to a hard rule here and prune it from learnings.

### Repeatable-process principle

> Any step that must execute identically on every invocation belongs in a script or a CLI tool —
> never in skill prose. AI handles judgment and ambiguity; scripts handle repetition. Decision
> order: (1) use an existing brew-installable CLI if available; (2) otherwise write a script in
> `scripts/`.
