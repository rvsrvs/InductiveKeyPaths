# Skills and commands under Grok

## Discovery

Project skills live in **this worktree**:

- `.claude/skills/<name>/SKILL.md` — shared procedures (primary)
- `.claude/commands/*.md` — slash-style commands (e.g. `wiki`)
- `.grok/skills/`, `.grok/commands/` — optional Grok-only overrides (higher priority when present)

Use the worktree root from `git rev-parse --show-toplevel`. Do not load skills from another worktree or the main repo path.

User-global skills under `~/.grok/skills/` are fine for personal helpers. **Do not** prefer `~/.claude/skills/` over project skills for this package.

## How to invoke

Grok does not always run Claude Code’s slash runtime. Treat `/skill-name` as:

1. Locate `$ROOT/.claude/skills/<skill-name>/SKILL.md` (or `.grok/skills/...` if overridden)
2. Read the skill and follow it end-to-end
3. Run skill scripts with **brew bash 5** from `$ROOT`, e.g.  
   `/opt/homebrew/bin/bash .claude/skills/phase-implement/scripts/parse-args.sh 2.3-1`  
   Never bare `bash` or `/bin/bash` (see `01-tooling.md` → Shell).

Same pattern for commands: read `.claude/commands/<name>.md` and execute its instructions.

## High-value skills (see AGENTS.md for the full map)

| Trigger | Skill |
|---|---|
| Implement one plan phase | `phase-implement` |
| After Swift edits / before phase complete or PR | `code-review` |
| Style / EmbeddedSwift / macros | `coding-standards` |
| Commit | `git-commit` |
| Push / PR / merge | `git-push`, `gh-pr-create`, `gh-pr-review`, `gh-pr-merge` |
| New or review `PlanN.md` | `plan-create`, `plan-review`, `plan-brainstorm` |
| Audit skill descriptions | `sdo-audit` |
| Place a verification loop | `verification-loop` |
| Review many first-party skills (`--all` or a name list) | `skill-review-sweep` |
| Phase progress bookkeeping | `phase-ledger` |
| Optic API usage | `inductive-keypath` |
| Optic laws | `law-verify` |
| Bash 300/50 hits / extract sketch | `bash-length` |
| Wiki notes under `wiki/` | `obsidian-markdown` (+ `wiki` command, `obsidian-cli` if needed) |

## Workflow dual-dispatch (Claude JS vs Grok Rhai)

Project workflows are dual-runtime. Contract: `.grok/workflows/README.md`.

| Host | Scripts | Tool |
|---|---|---|
| Claude Code | `.claude/workflows/<name>.js` | Claude `Workflow` |
| Grok Build | `.grok/workflows/<name>.rhai` | Grok `workflow` |

Detect: `cc-harness exec detect-agent-harness --print` (or `AGENT_HARNESS=claude|grok`).

Named ports: `plan-review`, `plan-implement`, `skill-review`, `wiki-audit`, `issue-fix` (same `meta.name`).

Skills `plan-review`, `plan-implement`, `skill-review` (`--deep`), and `wiki-audit` include dual-dispatch steps. `skill-review-sweep` is a caller: it dual-dispatches the `skill-review` unit (no sweep workflow). Prefer the Rhai port on Grok — do not hand-roll subagents when `.rhai` exists.

## Skill steps that name Claude-only tools

When a skill says `BuildProject`, `XcodeRefreshCodeIssuesInFile`, or `AskUserQuestion`:

| Skill text | Grok action |
|---|---|
| `BuildProject` | `swift build` (clean = zero warnings) |
| `XcodeRefreshCodeIssuesInFile` | targeted `swift build --target …` or full `swift build` |
| `AskUserQuestion` | ask the user in chat (or Grok’s question UI if available) |
| Claude `Task` / scout subagent | Grok `spawn_subagent` (read-only explore/plan when appropriate) |
| Claude `Workflow` by name | Grok `workflow` tool with the same `name` + `.grok/workflows/<name>.rhai` |
| `parallel-agents` / `for-each` | follow those skills; map fan-out to Grok subagents |

Do not skip skill gates (build, review, format, checklist, CHANGELOG, commit) because a tool name differs.

## Subagent dispatch

From `AGENTS.md`:

- ≤ 10 independent files/dimensions → parallel subagents
- > 10 or fail-fast/resume → sequential `for-each` pattern
- Full code-review → dimension agents; each may walk files sequentially

Keep subagent prompts self-contained: skill path, file list, and the standard report format from `code-review`.
