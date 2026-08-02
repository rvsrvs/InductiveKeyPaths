# InductiveKeyPath — CLAUDE.md

Read before implementation. Standing map of hard rules + skill pointers — not a manual.

## Project overview

**InductiveKeyPath** is a Swift optics library (Lens, Prism, Traversal). It evolves plan-to-plan.

| File | Purpose |
|---|---|
| `Vision.md` | Foundational analysis in Swift |
| `VisionSupplement.md` | Theoretical companion |
| `GeneralizedAlgebraicDataTypes.md` | Missing language feature the design works around |
| `Evolution.md` | Migration hard errors — do not use listed constructs |
| `plans/INDEX.md` | Plans with status, PR, and version-tag links |

## Implementing a plan

Use `/plan-implement` (all phases) or `/phase-implement` (one phase). Run `/plan-review` before a new plan file.

## First-time setup

```bash
brew install lefthook git-bug flock
brew install swiftlint swiftformat shellcheck shfmt markdownlint-cli2 vale node
brew install mermaid-cli
lefthook install
git bug user new
```

## Tools

Prefer skills over MCP over Bash. Skills are project-local (`.claude/skills/`, never `~/.claude/skills/`). Prefer an approved executable from `.claude/scripts/INDEX.md` over a one-liner.

> **Bash-5 only (HARD).** Use brew bash 5 (`#!/opt/homebrew/bin/bash`; invoke `/opt/homebrew/bin/bash path/to/script.sh`). Never zsh, stock `/bin/bash` 3.2, or bare `bash` for project logic; never `mapfile`/`readarray` in the raw tool shell. Enforced by commit-gate + `block-zsh-hazards.sh`. **Scripting-language policy (deterministically enforced):** bash-5 only; JS harness-only (`.claude/workflows/*.js`); no Python/Perl; no bash-5-only builtins in the raw tool shell — see `coding-standards` → `bash/01-ScriptDevelopment.md` §5.1.5 and the policy guard/hook.

**Build/test** only via Xcode MCP (`BuildProject`, `RunAllTests`). Raw `swift build` / `xcodebuild` blocked by `block-raw-build.sh`. Macro re-record: MacroTesting §10.5.

**Worktree path discipline:** `git rev-parse --show-toplevel` before any `.claude/` read/write — never use the main-repo path from a worktree.

**Session start (MANDATORY in a `.worktrees/*` tree; recommended everywhere).** Run in order:

```bash
# 1) Branch pin — first action in any .worktrees/* tree
bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase

# 2) Agent Swift AST CLIs (butler, swiftastlinttool) when doing Swift / agent AST work
bash "$(git rev-parse --show-toplevel)/.claude/scripts/check-agent-swift-tools.sh"
```

Step 1 non-zero → **HALT**. Never switch/rebase/reset yourself to “fix” it. Step 2 non-zero → install missing tools (script prints hints) before relying on AST preflight. Assigned branches:

| Worktree directory | Branch |
|---|---|
| `.worktrees/claude` | `wt/claude` |
| `.worktrees/wiki` | `wt/wiki` |
| `.worktrees/docc` | `wt/docc` |
| `.worktrees/vision` | `wt/vision` |
| `.worktrees/scratch` | `wt/scratch` |
| `.worktrees/slot1` | `wt/slot1` |
| `.worktrees/slot2` | `wt/slot2` |
| `.worktrees/slot3` | `wt/slot3` |
| `.worktrees/slot4` | `wt/slot4` |

> **NEVER push to `master`; NEVER merge (HARD).** Land ends at a merge-ready PR; maintainer merges; bot tags only via `plan-tag-on-merge.sh`. Enforced by bot identity + `block-master-push.sh`. See `.claude/PROJECT.md`.

## Code conventions

Run `/coding-standards` for rules and the exception process.

> **ZERO WARNINGS IS MANDATORY** — `Package.swift` treats warnings as errors.
> **Package.swift dependency changes require explicit user approval** before any edit.

## Plan and phase numbering

Plan labels are date-slugs (`plans/YYYY-MM-DD-kebab-title.md`); phases are Dewey-decimal from 1. Checklist: `[ ]` / `[x]` / `[~]` / `[!]`. A label is not a version — plans declare `> **Release:**` kind; semver is computed at land. Legacy Dewey labels still resolve. Plan state lives in **git-bug**; `plans/*.md` and `plans/INDEX.md` are projections. Full model: `.claude/PROJECT.md`.

## Working guidelines

- State assumptions; ask on architecture; minimum code for the task.
- Verifiable goals before implementing.
- Read `.claude/learnings.md` at implementation start; capture recurring lessons with `/learning-capture`.

**Repeatable-process:** deterministic steps → scripts/CLIs; judgment → agents. See `coding-standards` → `context/01-ContextEngineering.md` and `workflow/01-WorkflowRouteDiscipline.md`. Too graphy → `/workflow-promote`; too deterministic → `/script-extract`.
