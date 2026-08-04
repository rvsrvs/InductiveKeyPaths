# Audit criteria: Hooks and allow list

## Hooks configuration

**Must fix** if:

- No `PostToolUse` hook block exists at all.
- A `swiftlint` command appears in `PostToolUse` — swiftlint is project-wide, flags semantic violations requiring code changes, and creates noise after every edit. It belongs as an explicit manual phase-gate step, not a hook.

**Should fix** if:

- The swiftformat hook does not use `|| true` (will fail the hook on parse errors in mid-edit files).
- The hook does not filter to `.swift` files (runs on markdown, JSON, etc.).
- The hook does not use `--quiet` (emits per-file output on every save).

## Allow list coverage (`permissions.allow`)

**Should fix** if any of these are absent:
`mcp__xcode-tools__XcodeRead(*)`, `mcp__xcode-tools__XcodeGrep(*)`, `mcp__xcode-tools__XcodeGlob(*)`, `mcp__xcode-tools__XcodeLS(*)`, `mcp__xcode-tools__XcodeRefreshCodeIssuesInFile(*)`, `mcp__xcode-tools__RunCodeSnippet(*)`, `mcp__xcode-tools__DocumentationSearch(*)`, `Bash(git status*)`, `Bash(git log*)`, `Bash(git diff*)`, `Bash(swiftformat*)`.

**Must fix** if any shell script referenced from a skill checklist (look for `bash .claude/skills/*/scripts/*.sh` patterns in skill bodies via grep) is absent from the allow list.
