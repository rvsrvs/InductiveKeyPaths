---
name: issue-create
description: This skill should be used when an agent needs to create a new bug or plan entry in the git-bug store — always invoke issue-create.sh instead of file-bug.sh or plan-bug.sh directly for creation.
---

# Issue Create

Canonical create path for both `kind:bug` and `kind:plan` entries in the git-bug CRDT store (Decision D1, Plan `2026-08-03-git-bug-import-batching-and-issue-skill-foundation`).

> **Invariant:** Never call `file-bug.sh` or `plan-bug.sh` directly for creation — always go through `issue-create.sh`. Agents that bypass this boundary risk acquiring locks out-of-order and break the documented single create interface.

For the enumerate/update/close lifecycle after creation, use the companion skills:

- `issue-triage` — enumerate open bugs, classify by severity (P0–P3), produce a priority report
- `issue-review` — show, annotate, label, or close a specific bug

---

## Invocation

### Create a bug (`kind:bug`)

```bash
REPO="$(git rev-parse --show-toplevel)"
BUG_ID="$(/opt/homebrew/bin/bash "$REPO/.claude/skills/issue-create/scripts/issue-create.sh" \
  --kind bug \
  --title "SHORT TITLE" \
  [--label LABEL]... \
  [--priority high|med|low])"
```

Delegates to `log-bug/scripts/file-bug.sh` unchanged — the locked create + `kind:bug` stamp path.

**Example:**

```bash
/opt/homebrew/bin/bash "$REPO/.claude/skills/issue-create/scripts/issue-create.sh" \
  --kind bug \
  --title "plan-import.sh: missing progress echo on skipped plans" \
  --label out-of-scope \
  --priority med
```

### Create a plan (`kind:plan`)

```bash
REPO="$(git rev-parse --show-toplevel)"
PLAN_ID="$(/opt/homebrew/bin/bash "$REPO/.claude/skills/issue-create/scripts/issue-create.sh" \
  --kind plan \
  --slug   "YYYY-MM-DD-kebab-title" \
  --phases-file "$phases_file" \
  --release "patch|minor|major" \
  --type    "tooling|swift-macro")"
```

Delegates to `plan-bug.sh import` which batches all CRDT ops (bug new + labels + phase comments + phase labels) under a single `with_gitbug_lock` acquisition (Decision D2). Idempotent per slug.

**Phases-file format** (one line per phase, whitespace-separated):

```text
<node-slug> <state> [<deps>]
```

Example:

```text
phase-0 complete
phase-1 not-started phase-0
phase-2 not-started phase-1
```

**Example invocation:**

```bash
phases_file="$(mktemp)"
trap 'rm -f "$phases_file"' EXIT
printf 'phase-0 complete\nphase-1 not-started phase-0\n' > "$phases_file"

/opt/homebrew/bin/bash "$REPO/.claude/skills/issue-create/scripts/issue-create.sh" \
  --kind plan \
  --slug "2026-09-01-my-new-plan" \
  --phases-file "$phases_file" \
  --release patch \
  --type tooling
```

---

## Design notes

- `issue-create.sh --kind bug` passes arguments through to `file-bug.sh` without adding new git-bug logic — the bug create path is unchanged.
- `issue-create.sh --kind plan` passes arguments through to `plan-bug.sh import` — the plan create path is unchanged; only the agent-facing interface is unified.
- The caller owns the temp phases-file lifecycle (write + EXIT trap `rm -f`).
- After `--kind plan`, verify the import via `plan-bug-enumerate.sh --kind plan` (refs path, not `git bug ls` which may be stale under bleve).
