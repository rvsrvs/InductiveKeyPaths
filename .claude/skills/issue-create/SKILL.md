---
name: issue-create
description: This skill should be used when an agent needs to create a kind:bug or kind:plan entry in the git-bug store.
version: 1.1.0
date: 2026-08-05
---

# Issue Create

Canonical create path for both `kind:bug` and `kind:plan` entries in the CRDT store (Decision D1).

> **Invariant:** Never call `file-bug.sh` or `plan-bug.sh` directly for creation — always go through `issue-create.sh`. Agents that bypass this boundary risk acquiring locks out-of-order and break the documented single create interface.

For the enumerate/update/close lifecycle after creation, use the companion skills:

- `/issue-triage` — enumerate open bugs, classify by severity (P0–P3), produce a priority report
- `/issue-review` — show, annotate, label, or close a specific bug

---

## Invocation

> Set `REPO="$(git rev-parse --show-toplevel)"` once before calling.

### Create a bug (`kind:bug`)

```text
/opt/homebrew/bin/bash "$REPO/.claude/skills/issue-create/scripts/issue-create.sh" \
  --kind bug --title TEXT [--body TEXT] [--label LABEL]... [--priority LEVEL]
```

| Flag | Required | Description |
|---|---|---|
| `--title TEXT` | Yes | Bug title, ≤72 characters |
| `--body TEXT` | No | What was noticed, where (file:line), why deferred; defaults to title |
| `--label LABEL` | No, repeatable | Arbitrary label; see labels table below for deferred-finding vocabulary |
| `--priority high\|med\|low` | No | Appended as `priority:<value>` label |

Delegates to `scripts/file-bug.sh` — the locked create + `kind:bug` stamp path.

### Deferred-finding labels

Use these labels when filing out-of-scope findings noticed during a phase, review, or audit:

| Label | When to use |
|---|---|
| `deferred` | General catch-all — noticed but not addressable now |
| `design` | Architectural or design issue needing broader discussion |
| `test-gap` | Missing or inadequate test coverage |
| `out-of-scope` | Noticed during a phase but outside its scope |
| `evolution` | Should eventually be reflected in `Evolution.md` |

### Create a plan (`kind:plan`)

```text
/opt/homebrew/bin/bash "$REPO/.claude/skills/issue-create/scripts/issue-create.sh" \
  --kind plan --slug SLUG --phases-file PATH --release KIND --type TYPE \
  [--plan-title TEXT] [--body-file PATH]
```

| Flag | Required | Description |
|---|---|---|
| `--slug SLUG` | Yes | `YYYY-MM-DD-kebab-title` identifier |
| `--phases-file PATH` | Yes | One phase per line: `<node-slug> <state> [<deps>]`; caller owns cleanup |
| `--release patch\|minor\|major` | Yes | Semver increment kind |
| `--type tooling\|swift-macro` | Yes | Plan type |
| `--plan-title TEXT` | No | Human-readable title; defaults to slug when omitted |
| `--body-file PATH` | No | Longer plan description |

Delegates to `plan-bug.sh import` — batches all CRDT ops under a single store lock (Decision D2). Idempotent per slug. The caller writes the phases-file before calling and owns its cleanup (`trap 'rm -f "$phases_file"' EXIT`).

**Verify import:** After import, the script checks for the slug via the refs path and prints a warning if not found. Bleve may be stale and is not used for this check.

---

`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — invocation graph.
