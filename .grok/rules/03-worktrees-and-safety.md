# Worktrees, git, and safety

## Worktree path discipline

This repo is often used from git worktrees (this branch is one).

1. Resolve root every session: `git rev-parse --show-toplevel`
2. Read and write **only** under that root for project files (including `.claude/` and `.grok/`)
3. Never edit the main checkout’s `.claude/` or sources when the session CWD is a worktree — path identity matters for tools and for git

If unexpected files, branches, or dirty state appear, investigate before deleting or overwriting.

## Session start (Grok)

Before implementation in a `.worktrees/*` tree (product law in `CLAUDE.md` / `AGENTS.md`):

```bash
/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase
# When doing Swift / agent AST work:
/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/check-agent-swift-tools.sh"
```

PR create / land surfaces must run under the non-admin bot via
`cc-harness exec ensure-bot-gh.sh` (see the `vcs:gh-pr-create` skill) — not the maintainer `gh` account.

## Git and shared-state actions

Confirm with the user before:

- `git push` / force-push / amending published commits
- Creating, closing, or commenting on PRs/issues (unless the user explicitly ordered that skill end-to-end)
- Destructive resets, hard cleans, or deleting branches/worktrees
- Changing CI, hooks, or shared permissions

Phase skills that **mandate** commit after a green gate may commit **locally** without re-asking when the user invoked `/phase-implement` (or equivalent). Still confirm before **push**, **PR**, and **merge** unless the user already asked for the full land sequence.

## Commit quality

Use the `git-commit` skill. Do not commit secrets, `.env`, or local-only files (e.g. `.claude/settings.local.json`). Prefer HEREDOC commit messages as in project skills.

## Scope discipline

- Minimum code for the task; no speculative abstractions
- Touch only what the task requires
- State assumptions; ask on architectural choices
- Define “done” before implementing (checklist / tests / build gate)

## Hard product constraints (reminder)

Full text is in `CLAUDE.md` / `Evolution.md`. Short form:

- Zero warnings mandatory
- No unapproved `Package.swift` dependency changes
- No forbidden migrated imports/symbols from `Evolution.md`
- No `nonisolated(unsafe)` / `@unchecked Sendable` unless the plan documents why
