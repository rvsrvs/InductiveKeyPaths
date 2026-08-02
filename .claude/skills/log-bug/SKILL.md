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
- `label` — one of: `deferred`, `design`, `test-gap`, `out-of-scope`, `evolution` (extra
  labels allowed as comma-separated list, e.g. `design,type:tooling,priority:med`)

## Labels

| Label | When to use |
|---|---|
| `deferred` | General catch-all — noticed but not addressable now |
| `design` | Architectural or design issue needing broader discussion |
| `test-gap` | Missing or inadequate test coverage |
| `out-of-scope` | Noticed during a phase but outside its scope |
| `evolution` | Should eventually be reflected in `Evolution.md` |

## Execution (scripted — do not re-author git-bug one-liners)

```bash
REPO=$(git rev-parse --show-toplevel)
eval "$(
  /opt/homebrew/bin/bash "$REPO/.claude/skills/log-bug/scripts/file-bug.sh" \
    -t "TITLE" \
    -m "BODY" \
    -l "LABEL"
)"
# prints BUG_ID=… TITLE=…  (and stamps kind:bug always)
```

Report `BUG_ID` and title to the user so it is visible in the session transcript.

## When called without /log-bug invocation

Any skill that identifies out-of-scope findings should call the same script (not raw
`git bug bug new` unless the host has no bash):

```bash
/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/log-bug/scripts/file-bug.sh" \
  -t "SHORT TITLE" \
  -m "Context: noticed during [phase/review].

File: …
Issue: …
Deferred because: …" \
  -l design
```

> **git-bug CLI note.** Every subcommand is under `git bug bug`: create with `git bug bug new`,
> list with `git bug bug` (filter via `git bug bug status:open`), label with
> `git bug bug label new <id> <label>`. There is no `git bug add`, `git bug ls`, or
> `git bug label add` on this version. Prefer `file-bug.sh` so agents do not re-learn that.
