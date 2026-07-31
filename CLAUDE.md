# InductiveKeyPath — CLAUDE.md

This file configures Claude Code for the InductiveKeyPath project.
Read it before any implementation work.

---

## Project overview

**InductiveKeyPath** is a Swift library providing Optics (Lens, Prism, Traversal) in Swift. The library evolves plan-to-plan.

Reference documents (read at the start of a session when the task needs them):

| File | Purpose |
|---|---|
| `Vision.md` | Foundational analysis expressed in Swift code for Swift programmers |
| `VisionSupplement.md` | The "theoretical" version of the Vision |
| `GeneralizedAlgebraicDataTypes.md` | A feature Swift is missing that the design works around |
| `Evolution.md` | Migration hard errors — constructs that must not be used |
| `plans/INDEX.md` | Index of all plans with status, PR, and version-tag links |

---

## Implementing a plan

Use `/plan-implement` (all phases) or `/phase-implement` (single phase). Run `/plan-review` before starting a new plan file.

---

## First-time setup

After cloning, run once:

```bash
brew install lefthook git-bug flock
brew install swiftlint swiftformat shellcheck shfmt markdownlint-cli2 vale node
brew install mermaid-cli
lefthook install
git bug user new
```

Line 1 installs git hooks that keep bug refs in sync on push/pull, plus `flock`, which
`plan-bug.sh` requires to serialize git-bug store access (git-bug's read path deadlocks
under concurrent access, so every plan-bug op runs under one store `flock`; see
`plan-archive` → `references/gitbug-plan-grammar.md` § D5). Line 2 installs the
linters `git-commit` and the review skills assume on `PATH` (`vale` uses vendored styles
under `.vale/styles/`, no `vale sync`); `node` backs the blocking workflow parse gate
(`node --check` on `.claude/workflows/*.js`, run by `git-commit` Step 6b and
`workflow-review`). Line 3 installs `mmdc` for `/skill-graph` and `/mermaid-diagram`.

---

## Tools

Prefer Xcode MCP tools over Bash for file operations. Prefer skills over MCP tools.
Invoke a skill with `/skill-name`. Use `Bash` only for git commands and files outside
the Xcode project tree (e.g. `CHANGELOG.md`, `CLAUDE.md`, `Evolution.md`).

Skills are project-local: use `.claude/skills/`, never `~/.claude/skills/`.

**Prefer an approved executable over a fresh one-liner.** `.claude/scripts/INDEX.md` is the
approved-first catalog of every shared `.claude/scripts/*.sh` and `.claude/workflows/*.js` with a
WHEN summary. Consult it before authoring a script or ad-hoc command; prefer an approved indexed
match; author new only when nothing fits (then add the `# when:`/`# usage:`/`# approved:` header —
`.claude/scripts/lib/executable-header.md` — and regenerate the index with
`build-executable-index.sh`).

> **Bash-5 only — never zsh, never stock macOS bash 3.2 (HARD).** Mechanism scripting and
> every non-trivial agent shell invocation MUST use brew bash 5:
> `#!/opt/homebrew/bin/bash` on every script; invoke as `/opt/homebrew/bin/bash path/to/script.sh`
> or `./script.sh` (shebang). **Forbidden:** zsh (including the agent tool’s default shell as an
> execution environment for project logic), stock `/bin/bash` (3.2), bare `bash` (PATH may resolve
> to 3.2), and bash-5-only builtins (`mapfile`/`readarray`/…) in a raw tool command that is not
> re-entered under `/opt/homebrew/bin/bash`. The agent “Bash” tool often **starts** in zsh — that
> is untrusted host default, not permission to write zsh or 3.2. Treat it as a thin launcher only:
> re-enter brew bash 5 immediately (`/opt/homebrew/bin/bash -c '…'` or a checked-in script).
> Putting `mapfile` in the raw tool shell silently yields an empty array in zsh; expanding it then
> runs unscoped (`--fix`/`rm` over the tree). Always guard a non-empty list before any mutating
> expansion. Enforced by commit-gate shebang check + the `.claude/hooks/block-zsh-hazards.sh`
> `PreToolUse` hook (denies `mapfile`/`readarray`, read-only `status=`/`path=` assignment, and an
> unguarded array expansion into `--fix`/`rm`/`--restore`).

**Build and test only via the Xcode MCP tools** — `BuildProject` to build, `RunAllTests`
to run tests. Raw command-line builds (`xcodebuild`, `swift build`, `swift test`) are blocked
by a `PreToolUse` hook (`.claude/hooks/block-raw-build.sh`) and are not on the unattended
allow-list — with no exceptions. Snapshot re-recording also goes through `RunAllTests`
(the `MacroTesting` suite records via `MACRO_TESTING_RECORD`; see `coding-standards` →
`references/swift/testing/02-MacroTesting/10-Recording.md` §10.5).

**Worktree path discipline:** run `git rev-parse --show-toplevel` and read/write `.claude/`
files using that root — never derive paths from the main repo in a worktree. The Write tool
tracks reads by exact absolute path, so a main-repo read + worktree write is rejected.

**Worktree branch discipline (MANDATORY PRE-FLIGHT).** Before ANY work in a `.worktrees/*`
tree — plan, phase, or ad-hoc — run this as the very first action (before reading, editing,
building, or committing). `--rebase` also rebases the branch onto latest `origin/master` so
work never starts stale:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase
```

If it exits non-zero, **HALT immediately and await instructions** — report to the user and do
not read, edit, build, or commit. Never switch branches, rebase, reset, or resolve conflicts
yourself to "fix" it; the script prints the reason (detached/wrong-branch tree, or a failed
rebase — all left restored). In the primary clone it reports N/A and exits 0. `git-commit`
runs the plain `--preflight` (no `--rebase`), since the tree is intentionally dirty then.
Assigned branches:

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

> **NEVER push to `master`; NEVER merge (HARD RULE).** Claude/the bot must never push
> `master` and never merge a PR — only the maintainer merges. Claude's land path ends at a
> merge-ready PR and STOPs. Claude commits and opens PRs as the non-admin bot
> `rvsrvs-reduced` (repo-local `user.name`/`user.email` + `gh` auth), which cannot bypass the
> `master` ruleset. Three layers enforce it: the non-admin identity, the `block-master-push.sh`
> `PreToolUse` hook, and a narrowed push allow-list (worktree-branch and tag pushes only).
> After the maintainer merges, the bot pushes only the annotated **tag ref** (a tag is not a
> branch push, so the ruleset permits it) via `plan-tag-on-merge.sh`. See `.claude/PROJECT.md`
> for the master-safe land model.

---

## Code conventions

Run `/coding-standards` for all rules, rationale, and the exception process.

> **ZERO WARNINGS IS MANDATORY** — `Package.swift` treats warnings as errors; fix all before marking a phase complete.
> **Package.swift dependency changes require explicit user approval** before any edit.

---

## Plan and phase numbering

Plan **labels** are date-prefixed slugs (`plans/YYYY-MM-DD-kebab-title.md`); phases stay Dewey-decimal and start at 1. Checklist markers: `[ ]` not started · `[x]` complete · `[~]` in progress · `[!]` blocked.

A label is not a version. A plan declares a **release kind** (`major`/`minor`/`patch`) at creation via a `> **Release:** <kind>` header; at land the concrete semver tag is **computed** from the current max tag plus that bump (Plan 3.2) and the binding is stamped into two immutable places — a `> **Landed:** X.Y.Z` plan-header line and a `plan: <label>` line in the annotated tag (Plan 3.8). The legacy Dewey label form (`PlanN.md`) is **deprecated**; no plan file uses it any longer (the former `Plan3.8.md` boundary was converted to a date-slug), but every resolver stays dual-form so historical Dewey labels — e.g. the `plan: Plan3.8` trailer on the immutable `0.3.8` tag — still resolve. See `.claude/PROJECT.md` for the full model.

Plan/phase state lives in **git-bug** (`kind:plan` bug; each phase a comment node with `deps`; per-phase status a `phase/<slug>:<state>` label), out of the working tree so concurrent sessions on one worktree never contend. `plans/<slug>.md` and `plans/INDEX.md` are **projections** (`plan-project.sh`); the file ledger is **retired**. Imported plans resolve `SOURCE=gitbug` (`plan-resolve.sh`); not-yet-imported / Dewey labels keep the reversible `SOURCE=file` fallback. **Store-health invariants:** `landed:` ⇒ bug `closed` (`plan-bug-backfill-close.sh`); list via `plan-bug-enumerate.sh --kind plan|bug` (not bare `git bug ls`); review-approval import (`plan-review` → `plan-import.sh`) so in-progress plans enter the live DAG. git-bug 0.10.1 bleve deadlocks are worked around (chunk-per-process + timeout + resume), not upgraded. Grammar: `plan-archive` → `references/gitbug-plan-grammar.md`.

The index of all plans with status, PR, and version tag links is the generated `plans/INDEX.md`.

---

## Working guidelines

- State assumptions explicitly. Surface tradeoffs. Ask rather than guess on architectural decisions.
- Minimum code for the task. No speculative features, abstractions, or error handling.
- Touch only what the task requires. Don't clean up unrelated code.
- Transform tasks into verifiable goals. Define "done" before starting.
- Read `.claude/learnings.md` at the start of implementation work. When a correction recurs, capture the rule with `/learning-capture`; escalate a repeated lesson to a hard rule here and prune it from learnings — or, if the lesson is an enforceable check, capture it as a verification loop instead (deterministic → `/script-extract`, judgment → a verification skill; see `coding-standards` → `references/context/02-VerificationLoops.md`).

### Repeatable-process principle

> Any step that must execute identically on every invocation belongs in a script or a CLI tool —
> never in skill prose. AI handles judgment and ambiguity; scripts handle repetition. Decision
> order: (1) use an existing brew-installable CLI if available; (2) otherwise write a script in
> `scripts/`. Route functions stay small: deterministic branching lives in code, judgment lives
> in agents — see `coding-standards` → `references/workflow/01-WorkflowRouteDiscipline.md`. Mechanism
> scripts are bash only (`.sh`); Workflow orchestration `.js` files are the sole exception.
> Rightsizing (rules→judgment, interface-over-examples, rich references) is bounded by the
> protected invariants. See `coding-standards` → `references/context/01-ContextEngineering.md`.
> Verification loops have a deliberate placement (standalone / embedded / chained / PR-wide) and
> an escalation signal. See `coding-standards` → `references/context/02-VerificationLoops.md`.
>
> **Scripting-language policy (deterministically enforced).** One policy, four facets:
> (1) **brew bash-5 only** — never zsh, never stock `/bin/bash` 3.2, never bare `bash` for
> scripts or ad-hoc logic (`#!/opt/homebrew/bin/bash` + invoke via that path);
> (2) **JavaScript is harness-only** (`.claude/workflows/*.js`);
> (3) **no Python/Perl** or other interpreters for scripting or ad-hoc commands;
> (4) **no bash-5-only builtins in the raw agent tool shell** (`mapfile`/`readarray` must run
> under `/opt/homebrew/bin/bash -c` or a script). Guard:
> `.claude/scripts/check-scripting-language-policy.sh` (commit) +
> `.claude/hooks/block-scripting-language-policy.sh` (`PreToolUse`). Exceptions via `governance/`.
> See `coding-standards` → `references/bash/01-ScriptDevelopment.md` §5.1.5.

Two mirrored detect→transform→audit chains keep skills on the right side of this line. A skill
that has grown too *graphy* (parallel fan-out) is flagged by `/skill-review`, promoted by
`/workflow-promote`, and audited by `/workflow-review`. A skill that has grown too *deterministic*
(a repeatable step-flow) is flagged by the scriptability signal in `/skill-review`, extracted by
`/script-extract`, and audited by `/script-review`.
