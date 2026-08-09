---
name: issue-create
description: This skill should be used when an agent needs to create a kind:bug or kind:plan entry in the git-bug store.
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
| `--priority P0\|P1\|P2\|P3` | No | Appended as `priority:<value>` label; `high\|med\|low` rejected with migration hint |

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

## Duplicate check flow (kind:bug only)

Before calling `issue-create.sh` to file a new `kind:bug`, the invoking agent MUST run a
duplicate check against the most-recently-filed open bugs. The script exposes two flags to
control this:

| Flag | Default | Description |
|---|---|---|
| `--most-recent N` | 50 | Limit the duplicate check to the N most-recently-filed open bugs |
| `--force-create` | off | Skip the duplicate check and create immediately |

### Check procedure

1. **Enumerate open bugs.** Run `plan-bug-enumerate.sh --kind bug` and take the `--most-recent N`
   most-recently-filed rows (last N lines of TSV output, which is in creation order).

2. **LLM similarity check.** For each candidate, ask the LLM to classify the relationship
   between the new bug title/body and the candidate as one of:
   - `likely-duplicate` — the same underlying defect or issue
   - `related` — overlapping concern, but distinct enough to file separately
   - `unrelated` — clearly a different issue

3. **Act on the classification:**
   - **Any `likely-duplicate` found:** Surface each match with its bug ID, title, and a brief
     explanation of the overlap. Block creation — do not call `issue-create.sh`. The user must
     either abandon the filing or explicitly pass `--force-create` to bypass.
   - **Only `related` matches:** Display as FYI ("possibly related: ID — title"), but do not
     block. Proceed to create the new bug normally.
   - **No matches (all `unrelated`):** Proceed to create the new bug normally.

### Automated callers

Automated callers (e.g. `issue-fix` filing a follow-up bug, `phase-implement` filing a
deferred finding) that have already determined the new bug is novel SHOULD pass
`--force-create` to skip the duplicate check. This avoids false-positive LLM blocks in
scripted pipelines where the caller has context the LLM does not.

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph.
