---
name: log-bug
description: This skill should be used to file a deferred issue in git-bug when a problem is noticed but cannot be addressed in the current scope. Use during code-review, phase-implement, plan-review, or any time an out-of-scope issue is consciously deferred.
allowed-tools: [Bash]
---

# Log Bug

File a deferred issue in git-bug. Use this whenever an agent notices something worth fixing that is outside the current scope — code quality, design, test gaps, or evolution candidates.

## Invocation

```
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
# File the bug and capture its ID
OUTPUT=$(git bug add -t "TITLE" -m "BODY")
echo "$OUTPUT"
BUG_ID=$(echo "$OUTPUT" | grep -oE '[0-9a-f]{8,}' | head -1)

# Apply the label
git bug label add "$BUG_ID" LABEL
```

Report the bug ID and title to the user so it is visible in the session transcript.

## When called without /log-bug invocation

Any skill that identifies out-of-scope findings may call git-bug directly:

```bash
git bug add -t "SHORT TITLE" -m "Context: noticed during [phase/review].\n\nFile: Sources/Foo.swift:42\nIssue: <description>\nDeferred because: <reason>"
git bug label add <ID_PREFIX> <LABEL>
```
