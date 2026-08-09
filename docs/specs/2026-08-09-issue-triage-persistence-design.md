# Issue Triage Persistence & Duplicate Detection — Design

**Date:** 2026-08-09
**Release kind:** patch (tooling-only; no Swift source changes)

---

## Problem Statement

`issue-triage` classifies bugs P0–P3 but never writes those priorities back to the git-bug
store. Every invocation re-classifies from scratch, burning LLM tokens on bugs that have
already been assessed. `issue-fix-sweep` duplicates the full triage pipeline internally,
meaning each sweep run pays the classification cost again before it can process a single bug.
Separately, `issue-create` does not check for semantic duplicates before filing, so bugs
accumulate faster than they are retired.

---

## Goals

1. Priority decisions persist on each bug as a queryable git-bug label.
2. Re-running `issue-triage` on already-labeled bugs is near-instant (no LLM calls).
3. `issue-triage` accepts an explicit bug-ID list for targeted re-triage.
4. `issue-fix-sweep` reads persisted labels instead of re-classifying.
5. `issue-create` detects likely semantic duplicates before filing.

---

## Non-Goals

- Changes to any Swift source, `Package.swift` dependencies, or the build system.
- Cross-session priority history or audit trail beyond what git-bug already stores.
- Automatic deduplication or merging of bugs — only detection + user confirmation.
- Changing `plan-bug-enumerate.sh` output format (the labels column already carries the data).
- Migrating the bleve index or git-bug upgrade.

---

## Priority Label Convention

**Standardize on `priority:P0`–`priority:P3`** everywhere.

The existing `--priority high|med|low` flag on `issue-create.sh` (which writes
`priority:high/med/low`) is updated to accept `P0|P1|P2|P3` instead. Any existing
`priority:high/med/low` labels on open bugs are replaced on first contact by
`plan-bug-set-priority.sh` (which strips all `priority:*` labels before writing the new one).

| Label | Meaning |
|---|---|
| `priority:P0` | Blocking; no workaround; data-loss risk; CI/land path broken |
| `priority:P1` | Performance regression with measured numbers; hard workflow stall |
| `priority:P2` | Design-question or taxonomy bug; known resolution path but not yet implemented; soft degradation |
| `priority:P3` | Out-of-scope; accepted residual; cosmetic or doc-only |

---

## Architecture

### New script: `plan-bug-set-priority.sh`

**Path:** `.claude/scripts/plan-bug-set-priority.sh`

```text
plan-bug-set-priority.sh <bugId> <P0|P1|P2|P3>
```

Runs under the existing git-bug flock. Reads current labels, removes any existing
`priority:*` label via `git bug bug label rm`, then adds the new label via
`git bug bug label new`. Idempotent — writing the same priority twice is a no-op (remove
succeeds silently if absent, add succeeds silently if already present).

Exits non-zero and prints an error if:

- The bug ID does not exist in the store.
- The priority argument is not one of `P0 P1 P2 P3`.

---

### `issue-triage.js` — two modes

The workflow is dispatched by the `issue-triage` skill; the `args` global carries the mode.

#### Mode 1 — Default (no args or `args` absent)

1. **Enumerate** all open bugs via `plan-bug-enumerate.sh --kind bug`.
2. **Filter** the `labels` column in pure JS — skip any bug that already has a `priority:P*`
   label. Collect the remainder as `untagged`.
3. If `untagged.length === 0`: return immediately — `"All N bugs already have priority
   labels."` — no LLM call, near-instant on second run.
4. **Group → Classify** `untagged` bugs only (existing pipeline pattern).
5. **Write labels**: for each classified bug call `plan-bug-set-priority.sh` via a small agent
   or shell exec. Errors on individual bugs are logged and skipped; they do not abort the run.
6. Return a report of newly-labeled bugs only.

#### Mode 2 — Targeted re-triage (`args: { bugIds: string[] }`)

1. Read the specified IDs only (enumerate, then filter to `args.bugIds`).
2. Classify (LLM).
3. Overwrite labels via `plan-bug-set-priority.sh` (removes any existing priority first).
4. Return a report of the re-classified bugs.

`issue-triage` skill.md is updated to document both modes and show example invocations.

---

### `issue-fix-sweep.js` — triage phase replaced with Prepare

The current **Triage** phase (enumerate → group → classify, ~4–6 LLM agents) is replaced with
a lightweight **Prepare** phase (pure JS, no LLM):

1. Enumerate open bugs via `plan-bug-enumerate.sh --kind bug`.
2. Parse the `labels` column — split into `tagged` (has `priority:P*`) vs `untagged`.
3. If `untagged.length > 0`: emit a persistent warning:

   ```text
   Warning: N bugs have no priority label and will be skipped.
   Run: /issue-triage with these IDs: <id1> <id2> …
   ```

   The IDs are printed verbatim so the user can paste them directly as `args.bugIds` on the
   next triage invocation (Mode 2).

4. Sort `tagged` bugs P0→P3.
5. Continue to the existing serial Sweep phase unchanged.

`issue-fix-sweep` skill.md is updated to document the dependency on pre-triaged bugs and to
show the recommended workflow: run `issue-triage` first, then `issue-fix-sweep`.

---

### Duplicate detection in `issue-create`

#### Where the check lives

LLM calls cannot be made from inside bash, so the duplicate check lives in the **skill
layer** (`issue-create/skill.md` instructions to the agent). The script gains one new flag.

#### New flag on `issue-create.sh`

```text
issue-create.sh --kind bug --title TEXT [--body TEXT] [--label LABEL]... \
  [--priority P0|P1|P2|P3] [--force-create] [--most-recent N]
```

| Flag | Default | Description |
|---|---|---|
| `--force-create` | off | Skip duplicate check and create immediately. For programmatic callers that have already checked, or where duplication is intentional. |
| `--most-recent N` | 50 | Check only the N most-recently-filed open bugs for duplicates. |

The `--priority` flag is updated from `high|med|low` to `P0|P1|P2|P3`. Old values are
rejected with an error message.

#### Skill-layer duplicate check flow

When an agent invokes `issue-create` (interactively or programmatically):

1. **Enumerate** open bugs, take the `--most-recent N` most recently filed (by creation order
   in the TSV output).
2. **LLM similarity check**: classify each candidate as one of:
   - `likely-duplicate` — same root cause or nearly identical description
   - `related` — overlapping but distinct
   - `unrelated` — clearly different
3. **If any `likely-duplicate` found**: surface them with a brief explanation. Block creation.
   The user must either:
   - Abandon (the common case — comment on the existing bug instead), or
   - Pass `--force-create` explicitly to create anyway.
4. **If only `related` found**: display as FYI ("possibly related: …"), proceed without
   blocking.
5. **If no matches**: proceed normally.

Automated callers (e.g., `issue-fix` filing a follow-up bug) should pass `--force-create`
when they have already determined the bug is novel, to avoid the extra enumeration cost.

---

## Delivered vs. Deferred

| | Before | After |
|---|---|---|
| Priority persistence | Not written; re-classified every run | Stored as `priority:P*` git-bug label; survives across sessions |
| `issue-triage` second run cost | Full LLM classification (~N × group agents) | Near-zero — enumerate + JS filter only |
| Targeted re-triage | Not supported | `args.bugIds` Mode 2 |
| `issue-fix-sweep` triage cost | Full triage pipeline before every sweep | Label read only (pure JS); no LLM agents in Prepare phase |
| `issue-fix-sweep` untagged handling | Silent (all bugs triaged inline) | Warns with IDs; skips untagged |
| Priority label format | `priority:high/med/low` (3 levels) | `priority:P0/P1/P2/P3` (4 levels, consistent with triage table) |
| Duplicate detection at creation | Not performed | LLM check against N most-recent open bugs; blocks on likely duplicates |

## Unchanged Behaviors

- `plan-bug-enumerate.sh` output format is unchanged (id, status, labels, title TSV).
- `issue-triage` report format is unchanged when new bugs are found.
- `issue-fix-sweep` Sweep phase and the `issue-fix` sub-workflow are unchanged.
- `issue-review`, `issue-fix`, `issue-create` (modulo new flags) are unchanged.
- Flock discipline for all git-bug mutations is unchanged.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `git bug bug label rm` fails silently when label absent | Low | Script tests exit code; absence is treated as success (idempotent) |
| `plan-bug-set-priority.sh` runs during sweep contention | Med | Runs under existing flock; sequential writes to the CRDT store are safe |
| LLM dedup check produces false positives, blocking valid creation | Med | Two-tier system (likely vs. related); `--force-create` bypass always available |
| `priority:high/med/low` labels on existing bugs not visible in sweep sort | Med | `plan-bug-set-priority.sh` strips all `priority:*` on first touch; sweep's Prepare logs untagged IDs so the user knows which bugs still need re-triage |
| `--most-recent 50` misses an exact duplicate filed 51 bugs ago | Low | Accepted — the flag is tunable. Filing is cheap; false negatives are survivable |

---

## Global Constraints

- Bash-5 only — all scripts: `#!/opt/homebrew/bin/bash`; never zsh, stock `/bin/bash` 3.2,
  or bare `bash`.
- `shellcheck` must report zero warnings/errors on all modified scripts.
- `shfmt` diff must be clean before each phase commit.
- `script-review` must pass before each phase is marked complete.
- All scripts in `.claude/scripts/` must have `approved: yes` in their header.
- No changes to `Package.swift` or Swift source files.
- `node --check` must pass on all modified `.js` workflow files.
- `workflow-review` must pass before each workflow phase is marked complete.

---

## Plan Phases

| Phase | Deliverable |
|---|---|
| 0 | Housekeeping: branch pin, check open bugs against this plan, confirm no blockers |
| 1 | `plan-bug-set-priority.sh` — new script under `.claude/scripts/`; update `issue-create.sh` `--priority` flag to accept `P0\|P1\|P2\|P3`; add `--force-create` and `--most-recent N` flags |
| 2 | `issue-triage.js` Mode 1 — filter pre-labeled bugs; write labels via `plan-bug-set-priority.sh`; near-instant second run |
| 3 | `issue-triage.js` Mode 2 — `args.bugIds` targeted re-triage path |
| 4 | `issue-fix-sweep.js` — replace Triage phase with Prepare; log untagged IDs |
| 5 | Duplicate detection in `issue-create` skill layer |
| 6 | Skill doc updates: `issue-triage`, `issue-fix-sweep`, `issue-create` |

---

## Open Questions

_None at spec time._
