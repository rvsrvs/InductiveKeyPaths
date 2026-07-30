# Tooling (Grok harness)

`CLAUDE.md` prefers Xcode MCP (`BuildProject`, `XcodeRefreshCodeIssuesInFile`, etc.). Those tools are often **not** available in Grok. Use the fallbacks below.

## Prefer in this order

1. **Project skills** under `.claude/skills/` (and `.grok/skills/` overrides if present)
2. **Native Grok tools** (`read_file`, `search_replace`, `grep`, `run_terminal_command`, subagents)
3. **Shell** for SwiftPM, git, `gh`, format/lint — **brew bash 5 only** (see below)
4. **MCP** only when connected and required (do not invent Xcode MCP tool names)

Do not block a phase because `BuildProject` is missing. Use SwiftPM.

## Shell (HARD — brew bash 5 only)

`run_terminal_command` may **start** in zsh (`SHELL=/bin/zsh`). That is an untrusted host
default, **not** the project interpreter.

| Forbidden | Required |
|---|---|
| zsh / `/bin/zsh` for project logic | `/opt/homebrew/bin/bash` (brew bash 5) |
| stock `/bin/bash` (3.2) | shebang `#!/opt/homebrew/bin/bash` on every script |
| bare `bash …` (PATH may be 3.2) | `/opt/homebrew/bin/bash path/to/script.sh` or `./script.sh` |
| `mapfile` / `readarray` in the raw tool shell | wrap under `/opt/homebrew/bin/bash -c '…'` or a script |

Pattern for any non-trivial command:

```bash
/opt/homebrew/bin/bash -c 'set -euo pipefail; …'
# or
/opt/homebrew/bin/bash "$ROOT/.claude/scripts/some-script.sh" …
```

Single-binary calls (`git`, `swift`, `gh`, `rg`) may run without a bash wrapper. Anything with
arrays, loops over files, or multi-statement logic must re-enter brew bash 5 first.

## Worktree root

At session start (and after any directory change):

```bash
/opt/homebrew/bin/bash -c 'git rev-parse --show-toplevel'
```

All package commands, skill paths, and edits are relative to that root. Never use the main checkout path when operating in a worktree.

## Build and test

Package uses Swift 6.4 tools and `-warnings-as-errors` on first-party targets. A warning is a failure.

```bash
# Default gate (whole package)
swift build

# Tests when the task or skill requires them
swift test

# Narrow when iterating on one target (examples)
swift build --target InductiveKeyPath
swift test --filter InductiveKeyPathTests
```

Clean gate: **zero errors and zero warnings**. Do not “finish” a phase or commit that claims green without a clean build.

## Format and lint

After Swift edits, before commit / phase complete:

```bash
swiftformat .
swiftlint
```

Both must report clean. Stage auto-format changes with the same phase/commit; do not leave formatting for later.

## Diagnostics while editing

There is no `XcodeRefreshCodeIssuesInFile` here. After non-trivial edits:

- Re-run `swift build` (or a targeted `--target` build)
- Fix compile errors before expanding scope

## Package.swift

**Never** add, remove, or version-bump dependencies without explicit user approval. That rule is absolute regardless of harness.

## Snapshot / macro re-recording

Follow the `coding-standards` references and any project scripts. Prefer the documented recording script over ad-hoc `xcodebuild` or manual snapshot overwrite.
