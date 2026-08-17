# Core rules — Grok Build

Shipped by the `core` pack. `cc-harness sync` writes this into a `.grok/rules/` scope as
`00-core.md`, so it sorts before anything a project adds and the project layer extends rather
than replaces it.

The discipline is the same as `rules/claude.md`; what follows is only where the host differs.

## Tools, in preference order

1. Pack skills and commands (`/<pack>:<name>`)
2. Native Grok tools — `read_file`, `search_replace`, `grep`, `run_terminal_command`, subagents
3. Shell, for SwiftPM, git, `gh`, format and lint
4. MCP only when it is actually connected — do not invent Xcode MCP tool names

Xcode MCP is usually **absent** here. Do not block on it: build and test with SwiftPM.

## Shell — bash 5 only (HARD)

`run_terminal_command` may **start** in zsh (`SHELL=/bin/zsh`). That is a host default, not the
project interpreter. Anything with arrays, loops over files, or multi-statement logic must
re-enter bash 5 first:

```bash
/opt/homebrew/bin/bash -c 'set -euo pipefail; …'
/opt/homebrew/bin/bash path/to/script.sh …
```

Single-binary calls (`git`, `swift`, `gh`, `rg`) may run unwrapped. `mapfile`/`readarray` in the
raw tool shell silently yield an empty array — never use them there.

## Resolution

Same rule as Claude: reach another pack's mechanism through `cc-harness exec <script>.sh`, never by
path. `harness` is on `PATH` via `~/.local/bin/cc-harness`, which is what makes this work in a host
with no `${CLAUDE_PLUGIN_ROOT}`.

## Workflows

Grok has no plugin workflow surface: it discovers workflows from `<repo>/.grok/workflows/` and
`~/.grok/workflows/`. Those `.rhai` files are **generated** from a pack's `*.workflow.yaml` and
written by `cc-harness sync` — never hand-edit one. Each carries a provenance header naming its
source pack and version; `cc-harness doctor --sync-drift` fails when the installed pack has moved on.

Packs are **off by default** in Grok and Grok has no `dependencies` field, so `[plugins] enabled`
in `~/.grok/config.toml` must list a pack's dependencies too. `cc-harness doctor` checks that the
enabled set is closed under the pack graph.

## Everything else

Worktree discipline, git confirmation, zero warnings, `Package.swift` approval and working style
are exactly as in `rules/claude.md`.
