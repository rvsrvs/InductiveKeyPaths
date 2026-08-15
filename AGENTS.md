# AGENTS.md — Agent Guide for InductiveKeyPath

Vendor-neutral guide for any agentic coding tool working in this repository. It mirrors the
project law in `CLAUDE.md` in tool-agnostic terms and maps the full set of skills under
`.claude/skills/`. Claude Code reads `CLAUDE.md`; other tools should read this file.

This is a map plus the hard constraints — not a manual. Procedural detail lives in the skills
referenced below (`.claude/skills/<name>/SKILL.md`), which every tool can read and follow.

---

## Project overview

See `README.md` — it is the entry point for both agents and human contributors,
and links into the wiki for deep process detail.

---

## Hard constraints

> Canonical source: `CLAUDE.md`; reproduced here for non-Claude tools. Kept in sync by
> `.claude/scripts/check-agents-claude-sync.sh`.

- **ZERO WARNINGS IS MANDATORY** — `Package.swift` treats warnings as errors. Fix all before
  marking a phase complete.
- **`Package.swift` dependency changes require explicit user approval** before any edit.
- **Session branch discipline** — verify the current branch matches the worktree's assigned
  branch (below). On mismatch: stop and report. Never switch, rebase, reset, or detach to fix it;
  git's refusal to share a branch across worktrees *is* the isolation mechanism.
- **Worktree path discipline** — resolve the working-tree root with `git rev-parse --show-toplevel`
  and read/write `.claude/` files using that root. The main repo and each worktree have separate
  copies; never derive a path from the main repo while operating in a worktree.

**Session start (MANDATORY in a `.worktrees/*` tree; recommended everywhere).** Run in order:

```bash
# 1) Branch pin — first action in any .worktrees/* tree
bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase

# 2) Agent Swift AST CLIs (butler, swiftastlinttool) when doing Swift / agent AST work
bash "$(git rev-parse --show-toplevel)/.claude/scripts/check-agent-swift-tools.sh"
```

Step 1 non-zero → **HALT**. Never switch/rebase/reset yourself to “fix” it. Step 2 non-zero →
install missing tools (script prints hints) before relying on AST preflight.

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

---

## Working guidelines

- State assumptions explicitly. Surface tradeoffs. Ask rather than guess on architectural decisions.
- Minimum code for the task. No speculative features, abstractions, or error handling.
- Touch only what the task requires. Don't clean up unrelated code.
- Transform tasks into verifiable goals. Define "done" before starting.

**Repeatable-process principle:** any step that must execute identically on every invocation
belongs in a script or CLI tool — never in skill prose. AI handles judgment and ambiguity; scripts
handle repetition. Decision order: (1) use an existing brew-installable CLI if available;
(2) otherwise write a script in `scripts/`.

**Scripting-language policy (deterministically enforced):** one policy, four facets —
(1) brew bash-5 only (`#!/opt/homebrew/bin/bash`; **never** zsh, stock `/bin/bash` 3.2, or bare
`bash` for project logic — the agent tool shell may *start* in zsh; re-enter brew bash 5
immediately); (2) JavaScript is harness-only (`.claude/workflows/*.js`); (3) no Python/Perl or
other interpreters for scripting or ad-hoc commands; (4) no `mapfile`/`readarray` in the raw
agent tool shell (wrap under `/opt/homebrew/bin/bash -c` or a script). Guard:
`.claude/scripts/check-scripting-language-policy.sh` (git-commit) and
`.claude/hooks/block-scripting-language-policy.sh` (`PreToolUse`). Exceptions via `governance/`.

---

## Plan and phase numbering

Plan **labels** are date-prefixed slugs (`plans/YYYY-MM-DD-kebab-title.md`); phases stay
Dewey-decimal and start at 1. Checklist markers: `[ ]` not started · `[x]` complete ·
`[~]` in progress · `[!]` blocked.

A label is not a version. A plan declares a **release kind** (`major`/`minor`/`patch`) at creation
via a `> **Release:** <kind>` header; at land the concrete semver tag is computed from the current
max tag plus that bump, and the binding is stamped into two immutable places — a
`> **Landed:** X.Y.Z` plan-header line and a `plan: <label>` line in the annotated tag. The legacy
Dewey label form (`PlanN.md`) is **deprecated**; no plan file uses it any longer (the former
`Plan3.8.md` boundary was converted to a date-slug), but every resolver stays dual-form so historical
Dewey labels — e.g. the `plan: Plan3.8` trailer on the immutable `0.3.8` tag — still resolve. Full
model: [[Development/Plan-Numbering]].

Plan/phase state lives in **git-bug** (`kind:plan` bug; each phase a comment node with `deps`;
per-phase status a `phase/<slug>:<state>` label), out of the working tree so concurrent sessions on
one worktree never contend. `plans/<slug>.md` and `plans/INDEX.md` are **projections**
(`plan-project.sh`); the file ledger is **retired**. Imported plans resolve `SOURCE=gitbug`
(`plan-resolve.sh`); not-yet-imported / Dewey labels keep the reversible `SOURCE=file` fallback.
**Store-health invariants:** `landed:` ⇒ bug `closed` (`plan-bug-backfill-close.sh`); list via
`plan-bug-enumerate.sh --kind plan|bug` (not bare `git bug ls`); review-approval import
(`plan-review` → `plan-import.sh`) so in-progress plans enter the live DAG. git-bug 0.10.1 bleve
deadlocks are worked around (chunk-per-process + timeout + resume), not upgraded. Grammar:
`plan-archive` → `references/gitbug-plan-grammar.md`.

Use `plan-implement` (all phases) or `phase-implement` (single phase). Run `plan-review` before
starting a new plan file.

---

## First-time setup

After cloning, run once:

```bash
brew install lefthook git-bug yq
lefthook install
git bug user new
```

This installs git hooks that keep bug refs in sync with every push and pull.

---

## Invoking skills

Skills live in `.claude/skills/<name>/SKILL.md` — project-local, never `~/.claude/`.

- **Claude Code:** invoke a skill with `/<name>`.
- **Other tools:** read `.claude/skills/<name>/SKILL.md` and follow it end-to-end. Run skill
  scripts with bash from the repo root, e.g.
  `bash .claude/skills/phase-implement/scripts/parse-args.sh 2.3-1`.

**Tool preference order:** skills first, then MCP/editor tools, then `Bash` (reserve `Bash` for git
and files outside the source tree, e.g. `CHANGELOG.md`, `CLAUDE.md`, `AGENTS.md`, `Evolution.md`).

**Tool-name neutrality:** skills may name Claude-specific tools. Map them to your equivalent and do
not skip the gate:

| Skill text | Neutral equivalent |
|---|---|
| `BuildProject` | `swift build` (clean build = zero warnings) |
| `XcodeRefreshCodeIssuesInFile` | targeted `swift build --target …` or full `swift build` |
| `AskUserQuestion` | ask the user in chat |
| `Task` / scout subagent | your tool's subagent mechanism |

---

## Skill map

Skills grouped by category (canonical groupings in
`.claude/skills/skill-graph/references/categories.md`).

### plan — Plan Lifecycle

| Skill | When to invoke |
|---|---|
| `plan-brainstorm` | Ideation before drafting a plan; new type/protocol/approach not yet specified |
| `plan-create` | Draft a new plan file (date-slug label) |
| `plan-review` | Evaluate a plan before implementation begins |
| `plan-implement` | Run all remaining phases of a plan end-to-end |
| `plan-lifecycle` | Detect plan state and route to the right sub-skill |
| `plan-archive` | Mark a plan complete after its final PR merges |

### phase — Phase Lifecycle

| Skill | When to invoke |
|---|---|
| `phase-implement` | Implement one phase end-to-end: orient → implement → build → review → commit → (final) PR |
| `phase-review` | Verify a committed phase against the plan |
| `phase-ledger` | Read/write the phase completion ledger; orient at plan start, record after commit |

### gitpr — Git / GitHub

| Skill | When to invoke |
|---|---|
| `git-commit` | Pre-flight and create a commit (after code-review passes) |
| `git-push` | Push commits to origin with divergence check |
| `git-worktree` | Create/manage isolated worktrees for parallel work |
| `gh-pr-create` | Open a pull request |
| `gh-pr-review` | Gate CI status and code quality before merge |
| `gh-pr-merge` | Gate a plan-final PR to merge-ready then STOP (Claude never merges); post-merge, the bot pushes only the annotated tag ref on the master merge commit |
| `land-branch` | Push → PR → review → STOP at a merge-ready PR (final-phase landing; Claude never merges or pushes `master`) |

### issues — Bug / Issue Tracking

| Skill | When to invoke |
|---|---|
| `issue-create` | Create a kind:bug or kind:plan entry in the git-bug store |
| `issue-review` | Show, annotate, label, or close a specific bug in the git-bug store |
| `issue-triage` | Prioritize, categorize, or report on outstanding bugs at session start or after a land |
| `issue-fix` | Fix, diagnose, or close a specific kind:bug entry by ID |
| `issue-fix-sweep` | Process all open tagged bugs automatically in priority order |

### review — Verification

| Skill | When to invoke |
|---|---|
| `code-review` | After modifying Swift files, before marking a phase complete, or before a PR |
| `verify` | Multi-dimensional verdict after a commit: fans out code-review, vision-consistency, phase-review |
| `law-verify` | Verify optic laws (lens, prism, algebra) against the implementation |
| `vision-consistency-review` | Check types/conformances against the canonical design in `Vision.md` |
| `package-standards-review` | Audit `Package.swift` before a release tag / full-package style audit |
| `script-review` | Review shell scripts under `.claude/skills/*/scripts/` |
| `markdown-review` | Review modified markdown (plans, skills, docs) beyond the git-commit lint gate |
| `coding-standards` | Swift style rules, naming, comment policy, and the exception process |
| `route-verify` | Verify routing logic or decision function contracts in a workflow or extracted script |
| `swift-project-rules` | Add, modify, or audit a custom Swift AST lint rule in the SwiftProjectRules package |

### project — Swift Project Management

| Skill | When to invoke |
|---|---|
| `project-create` | Scaffold a new Swift project from an archetype (macro, library, embedded, plugin, SwiftUI app) |
| `project-add` | Add a target, dependency, or playground to an existing Package-track or App-track project |
| `project-review` | Audit a project's folder structure and manifest hygiene against the canonical layout |
| `project-distribute` | Build an XCFramework, compute its checksum, and emit a binary-distribution Package.swift snippet |

### orch — Orchestration

| Skill | When to invoke |
|---|---|
| `pipeline-map` | Identify the next stage in the develop→plan→implement→review→merge pipeline, or route to the right skill for a given intent |
| `scout` | Distil ≥3 large reference docs before dispatching parallel agents |
| `parallel-agents` | Fan out ≥2 independent research/review/exploration tasks |
| `for-each` | Process a list one item at a time with fail-fast/resume |
| `skill-creator` | Create or update one skill; owns four quality dimensions (trade-offs) |
| `sdo-audit` | Audit a set of skill descriptions for SDO (WHEN-only) compliance |
| `verification-loop` | Place a recurring manual check; then `/skill-creator` or `/workflow-promote` |
| `skill-review` | Gate enforceable skill rules (structure/SDO/body/resources/shape/scriptability/decomposition) |
| `skill-review-sweep` | Review first-party skills one per turn with `--all` or an explicit name list |
| `skill-graph` | Visualize/render the skill invocation graph |
| `learning-capture` | Capture a recurring correction or non-obvious lesson for future sessions |
| `session-audit` | Review skill and script usage at session end; identify missed skill invocations |
| `session-refine` | Cross-session harness synthesis; propose and apply CRUD ops to memory and skill layers based on recurrence signals |
| `workflow-create` | Scaffold a new `.claude/workflows/*.js` orchestration script |
| `workflow-promote` | Promote a workflow-shaped skill to a workflow script |
| `script-extract` | Extract a deterministic step-flow from a skill body into a script (dual of `workflow-promote`) |
| `workflow-review` | Review a `.claude/workflows/*.js` script for correctness |

### workflows — Orchestration scripts (`.claude/workflows/*.js`)

Multi-agent scripts run via the `Workflow` tool (not the `Skill` tool). Several are the
promoted, fan-out form of a same-named skill; `wiki-audit` is workflow-only.

| Workflow | When to invoke |
|---|---|
| `plan-implement` | Run all remaining phases of a plan unattended with a per-phase review gate |
| `plan-review` | Deep plan review — fan five evaluation dimensions out in parallel, adversarially verify each Must-fix, synthesize a verdict |
| `skill-review` | Deep skill review — compute signals, fan each enforceable rule family out to its own agent, synthesize a verdict |
| `wiki-audit` | Audit the whole wiki vault against `wiki-standards` — one verifier per page in parallel, then a structural assessment (report-only) |

### util — Utilities

| Skill | When to invoke |
|---|---|
| `inductive-keypath` | Add optic paths to a Swift struct/enum using this library |
| `swift-testing-pro` | Write, review, or migrate Swift Testing code |
| `swift-ownership-expert` | Write/review `~Escapable`, `~Copyable`, `@lifetime`, `Span`, borrowing/consuming; linear/affine/region APIs |
| `xcode-build-expert` | Invoke Xcode builds, choose MCP vs xcodebuild, select schemes/destinations, archive for distribution, interpret build diagnostics, or navigate Apple platform SDK constraints |
| `swift-syntax-expert` | Traverse a SwiftSyntax AST, implement SyntaxVisitor/SyntaxRewriter, construct syntax nodes, or preserve/modify trivia in source transformations |
| `swift-macro-expert` | Declare a Swift macro role, implement an expansion entry point, emit diagnostics from a macro body, or set up a `@CompilerPlugin` module layout |
| `swift-compiler-expert` | Work with Swift generics, existential/opaque types, ABI stability, symbol mangling, stdlib protocols, or diagnose generic constraint failures and missing conformances |
| `mermaid-diagram` | Generate/render a Mermaid diagram to embed in markdown |
| `bash-length` | Report bash 300/50 file or function hits, or propose a driver/lib extract sketch |
| `context-review` | Audit `CLAUDE.md`/`AGENTS.md`, skills, hooks, and allow-list for staleness |
| `log-bug` | File a git-bug issue for an out-of-scope problem noticed during a phase |
| `wiki-standards` | Create/review a wiki page; check naming, frontmatter, links, tags, type, or namespace |
| `wiki-ingest` | Ingest a URL/file/note into the wiki, or import existing notes into it |
| `wiki-query` | Answer a question from wiki knowledge via two-stage hub-index routing |
| `wiki-lint` | Lint, prune, health-check, or report status of the wiki |
| `wiki-maintenance` | Publish/push the wiki to GitHub; sync GitHub root hyphen slugs |
| `obsidian-markdown` | Create/edit Obsidian-flavoured markdown |
| `obsidian-cli` | Interact with an Obsidian vault from the CLI |
| `obsidian-defuddle` | Fetch/read/summarise a web page from a URL |
| `x-reader` | Fetch and summarise an X (Twitter) post or article |

There are no project-local commands under `.claude/commands/`; every capability is a skill.

---

## Subagent dispatch patterns

Used by `code-review` and other fan-out skills. Full dispatch rules live in the `code-review` skill.

| Pattern | When |
|---|---|
| `parallel-agents` | ≤ 10 files, independent dimensions, speed matters |
| `for-each` | > 10 files, fail-fast required, or resume needed |
| Hybrid | > 10 files + full effort: parallel dimension agents, each using `for-each` internally |

---

## Code review

All code-review knowledge — the 10 review dimensions, scope tags, dispatch strategy, and the
violation-report format — lives in the `code-review` skill. See
`.claude/skills/code-review/SKILL.md` and its `references/dimensions.md`. Do not duplicate the
dimension index here.
