---
name: log-bug
description: This skill should be used when a problem is noticed during code-review, phase-implement, plan-review, or any phase where an out-of-scope issue is consciously deferred.
allowed-tools: [Bash]
---

# Log Bug

File a deferred issue in git-bug. Use this whenever an agent notices something worth fixing that is outside the current scope — code quality, design, test gaps, or evolution candidates.

## Invocation

```text
/log-bug "title" "body" label
```

- `title` — short description, ≤ 72 chars
- `body` — what was noticed, where (file:line if known), and why it is being deferred
- `label` — one of: `deferred`, `design`, `test-gap`, `out-of-scope`, `evolution`

## Labels

| Label | When to use |
|---|---|
| `deferred` | General catch-all — noticed but not addressable now |
| `design` | Architectural or design issue needing broader discussion |
| `test-gap` | Missing or inadequate test coverage |
| `out-of-scope` | Noticed during a phase but outside its scope |
| `evolution` | Should eventually be reflected in `Evolution.md` |

## Execution

```bash
# File the bug and capture its ID. Every bug command is namespaced under `git bug bug`.
OUTPUT=$(git bug bug new -t "TITLE" -m "BODY")
echo "$OUTPUT"
# `git bug bug new` prints a short 7-char id (e.g. `51366d1 created`), so match {6,}.
BUG_ID=$(echo "$OUTPUT" | grep -oE '[0-9a-f]{6,}' | head -1)

# Apply the label. `git bug label` alone only LISTS labels; the verb must follow `git bug bug label`.
# Stamp kind:bug alongside so the plan/bug split stays symmetric (a plan is a kind:plan
# bug; every real bug is kind:bug — Plan 2026-07-28-plans-as-a-git-bug-backed-crdt-dag, D3).
git bug bug label new "$BUG_ID" LABEL kind:bug
```

Report the bug ID and title to the user so it is visible in the session transcript.

## When called without /log-bug invocation

Any skill that identifies out-of-scope findings may call git-bug directly:

```bash
git bug bug new -t "SHORT TITLE" -m "Context: noticed during [phase/review].\n\nFile: Sources/Foo.swift:42\nIssue: <description>\nDeferred because: <reason>"
git bug bug label new <ID_PREFIX> <LABEL> kind:bug
```

> **git-bug CLI note.** Every subcommand is under `git bug bug`: create with `git bug bug new`,
> list with `git bug bug` (filter via `git bug bug status:open`), label with
> `git bug bug label new <id> <label>` (and `… label rm` to remove). There is no `git bug add`,
> `git bug ls`, or `git bug label add` — those forms error on this version.
