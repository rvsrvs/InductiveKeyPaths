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

**Never** bare-invoke `git bug` for filing — always use the locked helper (shared store flock):

```bash
REPO="$(git rev-parse --show-toplevel)"
BUG_ID="$(/opt/homebrew/bin/bash "$REPO/.claude/skills/log-bug/scripts/file-bug.sh" \
  --title "TITLE" \
  --body "BODY" \
  --label LABEL)"
```

`file-bug.sh` creates the bug under `with_store_lock`, stamps `kind:bug` plus each
`--label`, and prints the new id on stdout. Repeat `--label` for multiple labels.

Report the bug ID and title to the user so it is visible in the session transcript.

## When called without /log-bug invocation

Any skill that identifies out-of-scope findings must use the same locked helper (not bare
`git bug`):

```bash
REPO="$(git rev-parse --show-toplevel)"
/opt/homebrew/bin/bash "$REPO/.claude/skills/log-bug/scripts/file-bug.sh" \
  --title "SHORT TITLE" \
  --body "Context: noticed during [phase/review].

File: Sources/Foo.swift:42
Issue: <description>
Deferred because: <reason>" \
  --label out-of-scope
```

> **git-bug CLI note.** Store access goes through `file-bug.sh` / plan-tracking scripts and
> `with_store_lock`. Agents must not raw-`git bug` plan/bug store ops outside approved scripts.
