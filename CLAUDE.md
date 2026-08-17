# InductiveKeyPath — CLAUDE.md

Read before implementation. Standing map of hard rules + skill pointers — not a manual.

## Project overview

See `README.md` — it is the entry point for both agents and human contributors,
and links into the wiki for deep process detail.

## Implementing a plan

Use `/plan-implement` (all phases) or `/phase-implement` (one phase). Run `/plan-review` before a new plan file.

## First-time setup

```bash
brew install lefthook git-bug flock
brew install swiftlint swiftformat shellcheck shfmt markdownlint-cli2 vale node
brew install mermaid-cli
brew install yq
lefthook install
git bug user new
# Wiki worktree (needed by all wiki skills and wiki-archive-bug.sh):
git worktree add .worktrees/wiki wt/wiki
```

## Tools

Prefer skills over MCP over Bash. Skills are project-local (`.claude/skills/`, never `~/.claude/skills/`). Prefer an approved executable from `.claude/scripts/INDEX.md` over a one-liner. Invoke `/bash-length` when reporting 300/50 hits or a driver/lib extract sketch.

> **Bash-5 only (HARD).** Every tracked shell script starts with `#!/usr/bin/env bash` **plus the bash-5 guard preamble, before any other executable line** — it re-execs under whatever bash 5 it can find and exits 78 if there is none, so the version is asserted at runtime instead of inferred from an interpreter path (a hook or MCP server can carry a stripped `PATH`). Invoke a script directly (`path/to/script.sh`) or wrap `/opt/homebrew/bin/bash path/to/script.sh`. Never zsh, stock `/bin/bash` 3.2, or bare `bash` for project logic; never `mapfile`/`readarray` in the raw tool shell. Enforced by commit-gate + `block-zsh-hazards.sh`. **Scripting-language policy (deterministically enforced):** bash-5 only; JS harness-only (`.claude/workflows/*.js`); no Python/Perl; no bash-5-only builtins in the raw tool shell — see `coding-standards` → `bash/01-ScriptDevelopment.md` §5.1.5 and the policy guard/hook.

**Build/test** only via Xcode MCP (`BuildProject`, `RunAllTests`). Raw `swift build` / `xcodebuild` blocked by the swift pack's `block-raw-build.sh`, which is opt-in per project via the `.claude/build-via-xcode-mcp` marker (present here). Macro re-record: MacroTesting §10.5.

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

> **NEVER push to `master`; NEVER merge (HARD).** Land ends at a merge-ready PR; maintainer merges; bot tags only via `plan-tag-on-merge.sh`. Enforced by bot identity + `block-master-push.sh`. See `README.md`.

## Code conventions

Run `/coding-standards` for rules and the exception process.

> **ZERO WARNINGS IS MANDATORY** — `Package.swift` treats warnings as errors.
> **Package.swift dependency changes require explicit user approval** before any edit.

## Tuist package wiring (App-track) — VERIFIED Tuist 4.203 / Swift 6.4 / Xcode 27

> **HARD.** Three dependency kinds, one correct wiring each — reproduced on the live rig
> (the `swift:project:create` command's `scripts/integration-test.sh` is the regression guard).

| Kind | Declare in | Target reference | `tuist install`? |
|---|---|---|---|
| Colocated local pkg (`Packages/<N>/`) | `Project.swift` `packages:` → `.local(path: "Packages/<N>")` | `.package(product: "<N>")` | No |
| Local sibling-repo pkg (`../<Repo>/`) | `Project.swift` `packages:` → `.local(path: "../<Repo>")` | `.package(product: "<Name>")` | No |
| Remote / pinned-version pkg | `Tuist/Package.swift` → `.package(url: …, from: …)` | `.external(name: "<Name>")` | Yes |

- Local packages (colocated **and** sibling) go in `Project.swift`'s top-level `packages:` via
  `.local(path:)` (path relative to `Project.swift`); **not** in `Tuist/Package.swift`; no
  `tuist install`. Only remote deps use `Tuist/Package.swift` + `.external(name:)`.
- **Never** `.project(target:path:)` for an SPM package (fails `tuist generate`:
  `Project.swift not found at path …`); **never** a `Packages/<N>` `.package(path:)` in
  `Tuist/Package.swift` (fails `tuist install`: `no Package.swift in <repo-root>`).
- `Tuist/Config.swift` deprecated → `Tuist.swift` at repo root. Do **not** run `tuist init`
  (interactive wizard; hangs headless) — write manifests by hand.

## Portability enforcement

`.claude/` artifacts must locate their own resources via the per-kind mechanism (not via `$(git rev-parse --show-toplevel)/.claude/…`). Rulebook: the `meta:skill:creator` command's `references/resource-resolution.md`. Classifier: `cc-harness exec check-portability.sh` (`.claude/scripts/check-portability.sh`). Gate rules in `coding-standards`, `script-review`, `workflow-review`, and the `portability` rule family in `skill-review`.

**Deploying portable artifacts to user scope:** packs deliver them — `claude plugin install <pack>@cc-harness --scope user`. What plugins cannot carry (Grok workflows, rules, `INDEX.md`, `.githooks/`) is `cc-harness sync`; `cc-harness sync --dry-run` previews and `cc-harness doctor --sync-drift` is the drift/staleness check. `/meta:portable-pack` is retired and now just says so. The **portable set** (never "manifest" — §7) is the live output of `cc-harness exec check-portability.sh --list-portable`. A whole project from nothing: `cc-harness new <archetype> <path>`.

## Plan and phase numbering

Plan labels are date-slugs (`plans/YYYY-MM-DD-kebab-title.md`); phases are Dewey-decimal from 1. Checklist: `[ ]` / `[x]` / `[~]` / `[!]`. A label is not a version — plans declare `> **Release:**` kind; semver is computed at land. Legacy Dewey labels still resolve. Plan state lives in **git-bug**; `plans/*.md` and `plans/INDEX.md` are projections. Full model: [[Development/Plan-Numbering]].

## Working guidelines

- State assumptions; ask on architecture; minimum code for the task.
- Verifiable goals before implementing.
- Read `.claude/learnings.md` at implementation start; capture recurring lessons with `/learning-capture`.

**Repeatable-process:** deterministic steps → scripts/CLIs; judgment → agents. See `coding-standards` → `context/01-ContextEngineering.md` and `workflow/01-WorkflowRouteDiscipline.md`. Too graphy → `/meta:workflow:promote`; too deterministic → `/script-extract`.
