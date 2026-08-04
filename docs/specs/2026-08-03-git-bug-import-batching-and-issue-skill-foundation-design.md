# Design — git-bug Import Batching and Issue Skill Foundation

> **Status:** design — approved, pending `plan-create`
> **Date:** 2026-08-03
> **Author:** Van Simmons (brainstormed with Claude)
> **Release (anticipated):** patch — tooling only, no Swift API change

---

## 1. Background & motivation

### 1.1 The performance problem (Group B bugs)

The CS performance plan (0.3.31) established the lock contract, dual metrics, and budget
infrastructure. It also exposed three open-question design bugs (`2cb3dcc`, `8dff2fd`,
`c67c8ea`) and left the core performance problem — plan-import.sh bulk-import hangs —
unresolved.

**Measured data** (bug `31d15d4`, bench: `--iters 20 --multi 10 --parallel 4`):

| Metric | p50 | p95 |
|---|---|---|
| `hold_ms` (git-bug CLI under flock) | 88ms | 98ms |
| `wait_ms` (blocked on plan-bug-store.lock) | 69ms | **4298ms** |

`hold_ms` is healthy — git-bug takes ~90ms per op. The store is not slow. The problem is
**lock queue depth** under contention.

`plan-import.sh import` drives ~300 sequential separate lock acquisitions for a 30-plan
store (30 plans × ~10 ops each: new + label × N + phase-add × N). Under any concurrent
git-bug activity, wait accumulates super-linearly. The measured consequence: 0-byte output
after 20+ minutes (bug `c0488ae`). The benched math: 150 hits × 4298ms ≈ 644s ≈ 11 min in
wait alone. The multi-same-process bench confirms **batching 10 ops under one lock is
6–45× faster than 10 separate acquisitions**, depending on contention level.

The plan-review workflow stall (bug `aecd3af`) is almost certainly the same root cause:
a concurrent bulk import held the queue long enough to starve review sub-agents.

### 1.2 The fragmentation problem (motivating issue skills)

Bug/issue creation is currently fragmented:

| Path | Kind | Ops | Lock pattern |
|---|---|---|---|
| `log-bug` → `file-bug.sh` | `kind:bug` | new + label | 1–2 locked CLIs, fine |
| `plan-import.sh` → `plan-bug.sh cmd_new` → `cmd_phase_add × N` | `kind:plan` | new + labels + phase-adds | **N+1 separate lock acquisitions** |

There is no unified, discoverable interface for issue lifecycle operations. Triage, review,
and close are all ad-hoc agent prompts with no skill wrapper.

### 1.3 Design insight

`issue-create.sh` becomes the **single canonical path** for all issue/bug creation. For
`kind:plan`, it calls a new `plan-bug.sh cmd_import` that runs the full
`new + all labels + all phase-adds` sequence under **one** `with_gitbug_lock` — exactly the
multi-same-process batching pattern the bench confirmed to be 6–45× faster. `plan-import.sh`
becomes a thin parsing loop that calls `issue-create.sh --kind plan` once per plan; the
child-deadlock constraint is preserved because plan-import.sh never holds the lock when calling
plan-bug.sh.

The issue skill family (`issue-create`, `issue-triage`, `issue-review`) then provides the
documented, agent-facing interface. Lock mechanics stay in `plan-bug.sh`; lifecycle UX lives
in the skills.

---

## 2. Architecture

```
Agent / skill dispatch
        │
        ├── issue-create.sh --kind bug   --title ... --labels ...
        │         └─► file-bug.sh  (existing locked path, ≤2 ops, unchanged)
        │
        ├── issue-create.sh --kind plan  --slug ... --phases-file ...
        │         └─► plan-bug.sh cmd_import (NEW: batch under one with_gitbug_lock)
        │
        ├── issue-triage   (skill; agent dispatch over plan-bug-enumerate.sh)
        │
        └── issue-review.sh --id <id> [--label-add ...] [--label-rm ...] [--close]
                  └─► git bug bug (via with_store_lock)
```

`plan-import.sh import` loop:
```
for each plans/*.md:
    parse → write phases-file to $TMPDIR
    issue-create.sh --kind plan --slug "$slug" --phases-file "$file"  # one lock per plan
    echo "Imported $slug"   # progress output
done
```

Lock acquisitions per plan: **~10 → 1**. For 30 plans: **~300 → 30**.

---

## 3. Component specifications

### 3.1 `plan-bug.sh cmd_import` (new subcommand)

**Interface:**
```bash
plan-bug.sh import --slug <slug> --release <kind> --type <type> \
                   --phases-file <path>  [--dry-run]
```

`--phases-file` is a newline-delimited file with one phase record per line:
```
<node> <state> <deps-comma-sep>
```
Same grammar as the phase-comment body in `plan-bug.sh` and the `plan-labels.sh`
`parse_plan_phases` output — no new grammar. `plan-import.sh` already produces this
shape; it writes the temp file, then calls `issue-create.sh`.

**Behavior under one `with_gitbug_lock`:**
1. `git bug bug new --title <slug> [--no-stdin]` → capture ID
2. `git bug bug label new <id> kind:plan slug:<slug> release:<release> type:<type>`
3. For each phase record: `git bug bug comment add <id> <phase-body>` + `git bug bug label new <id> phase/<node>:<state>`
4. Release lock.

Idempotent: pre-check (same as current cmd_new) runs **outside** the lock; if slug already
exists, return the existing ID without acquiring the lock.

**Bats coverage:** `plan-bug-cmd-import.bats` — dry-run output, idempotent re-import, phase
state round-trip, lock-release (re-uses `plan-store-lock.bats` pattern).

### 3.2 `issue-create` skill + `scripts/issue-create.sh`

**Skill location:** `.claude/skills/issue-create/`

**Script interface:**
```bash
issue-create.sh --kind bug   --title <title> [--label <k>]... [--priority <p>]
issue-create.sh --kind plan  --slug <slug>   --phases-file <path> \
                             --release <kind> --type <type>
```

For `kind:bug`: delegates to `file-bug.sh` (no change to existing locked path).
For `kind:plan`: calls `plan-bug.sh import` (see §3.1).

`SKILL.md` documents both forms, references `issue-triage` and `issue-review`, and
instructs agents to never call `file-bug.sh` or `plan-bug.sh` directly for creation — always
go through `issue-create.sh`.

### 3.3 `plan-import.sh import` updates

- Parse step unchanged (slug / release / type extraction from `plans/*.md`).
- Phase extraction: writes temp file to `$TMPDIR/issue-create-phases-$$` (one per plan;
  cleaned up on EXIT trap).
- Main loop body changes from:
  ```bash
  plan-bug.sh new --slug "$slug" ...
  plan-bug.sh phase-add --id "$id" --node "$node" ...  # × N
  ```
  to:
  ```bash
  issue-create.sh --kind plan --slug "$slug" --phases-file "$phases_file" \
                  --release "$release" --type "$type"
  echo "[plan-import] Imported $slug"
  ```
- Progress echo added per plan (fixes silent-hang symptom, bug `c0488ae`).
- **Existing bats** (`plan-import.bats`) updated: mock `issue-create.sh` rather than
  `plan-bug.sh` cmd_new/cmd_phase_add.

### 3.4 Budget tighten

`check-gitbug-cs-budget.sh` and `gitbug-store-lock.sh` default env values updated:

| Knob | Old seed | New value | Rationale |
|---|---|---|---|
| `GITBUG_CS_HOLD_P95_MAX_MS` | 2000 | **500** | 5× measured p95=98ms; leaves headroom for variance on loaded hosts without CI |
| `GITBUG_CS_WAIT_P95_MAX_MS` | 200 | **200** | Unchanged; correct for single-user / low-contention baseline |

Wait budget note: under import-campaign load, wait p95 will exceed 200ms per acquisition
but the total queue depth drops from ~300 to ~30 acquisitions, making the absolute wait time
acceptable. The budget is a single-user regression detector, not a campaign-load gate.

### 3.5 `issue-triage` skill

**Skill location:** `.claude/skills/issue-triage/`

Agent-dispatch skill (judgment-intensive; deterministic classification is a Non-Goal).

Dispatch shape:
1. Run `plan-bug-enumerate.sh --kind bug` to get the full open-bug list (all fields, via refs).
2. Dispatch parallel agent sweep: group by component labels (heuristic from label prefixes +
   title keywords); classify each bug P0–P3 by severity signals (blocking, performance,
   data-loss, deferred, out-of-scope).
3. Synthesize structured report: one table per component group, priority column, ID + title.
4. Output is Markdown suitable for a session summary or a design-doc section.

`SKILL.md` documents: when to use (session start, before plan selection, post-landing
cleanup), output shape, and the `--kind bug` enumerate precondition.

**No deterministic script** for the classification step — it requires judgment about label
semantics and cross-bug relationships. Agent dispatch is the correct pattern per
`workflow/01-WorkflowRouteDiscipline.md`.

### 3.6 `issue-review` skill + `scripts/issue-review.sh`

**Skill location:** `.claude/skills/issue-review/`

**Script interface:**
```bash
issue-review.sh --id <id>                             # show full bug
issue-review.sh --id <id> --label-add <label>...      # add labels
issue-review.sh --id <id> --label-rm  <label>...      # remove labels
issue-review.sh --id <id> --close                     # mark closed
issue-review.sh --id <id> --comment <text>            # add a comment
```

All mutations use `with_store_lock` / `with_gitbug_lock` (short, per-op, each ≤2 CLIs).
Show is a single locked read.

`SKILL.md` documents the update operations with examples; links to `issue-create` and
`issue-triage` as the create/enumerate partners.

### 3.7 Design-bug and accepted-residual closures

| Bug | Resolution |
|---|---|
| `2cb3dcc` measure hold/wait p95 defaults | **Closed:** hold p95=98ms measured; new ceiling 500ms enacted (§3.4) |
| `8dff2fd` CS budget on git-commit vs on-demand | **Closed:** on-demand + PR checklist (already settled in plan narrative, no code change) |
| `c67c8ea` which cmd_* stay atomic-multi | **Closed:** Phase 1+3 inventory is complete and authoritative; no residuals |
| `aecd3af` plan-review workflow stall | **Closed as resolved:** import batching reduces queue depth ~10×; MAX=1 policy retained as independent guard |
| `251d036` draft plan-bug pollution | **Closed as accepted residual:** no auto-prune; documented operator recovery path |
| `420568c` git-bug 0.10.1 deadlock class | **Remains accepted residual:** no upstream fix; unchanged |

---

## 4. Decision log

| ID | Decision | Options considered | Outcome |
|---|---|---|---|
| D1 | `issue-create.sh` is canonical create path for both kind:bug and kind:plan | Extend file-bug.sh / extend plan-bug.sh cmd_new / new skill script | **New skill script** — provides discoverable interface without mutating existing commands' contracts |
| D2 | `plan-bug.sh cmd_import` takes slug + phases-file; all CRDT ops under one `with_gitbug_lock` | Shell-out chain / new lib extract / cmd_import | **cmd_import** — stays in plan-bug.sh (already the CRDT driver); phases-file avoids arg-length limits |
| D3 | `issue-triage` uses agent dispatch, not a deterministic script | Deterministic grouper / agent dispatch | **Agent dispatch** — component grouping and severity classification require judgment; fits the skill/workflow router rule |
| D4 | Hold budget ceiling 500ms (5× measured p95=98ms) | Keep 2000ms / 500ms / 300ms | **500ms** — leaves 5× headroom on developer hardware without CI; re-measurable if hardware changes |
| D5 | Wait budget 200ms unchanged | Raise / lower / remove | **Unchanged** — correct single-user baseline; import campaigns operate at queue-depth reduction, not per-wait reduction |
| D6 | `plan-import.sh` remains the parsing loop; delegates only store writes to `issue-create.sh` | Merge into issue-create / keep plan-import.sh thin / eliminate plan-import.sh | **Keep plan-import.sh as parsing loop** — file→bug parsing logic belongs here; write delegation is the minimal change |
| D7 | `issue-review.sh` one-mutation-per-call (short CS, each ≤2 CLIs) | Batch multiple mutations / one-call | **One-mutation-per-call** — review is interactive; each mutation is an independent agent decision |

---

## 5. Non-goals

- Upgrading or replacing git-bug (stay on 0.10.1; work around upstream limits).
- Making `issue-triage` fully deterministic — judgment is the right tool here.
- CI integration of the budget gate — on-demand + PR checklist (settled by `8dff2fd`).
- Auto-pruning draft plan-bug pollution — operator-recovery only (`251d036` accepted residual).
- Any Swift source or `Package.swift` changes.

---

## 6. Risks & mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| `cmd_import` phases-file format drift from plan-bug.sh grammar | Med | Re-use `plan-labels.sh` parsers; bats exercise round-trip against known fixture |
| Tight 500ms hold ceiling false-positive on slow developer machine | Low | Env-override `GITBUG_CS_HOLD_P95_MAX_MS`; budget gate documents override recipe |
| plan-import.sh bats need updating (mock target changes) | Low | Phase 2 explicitly owns bats update |
| `issue-triage` agent dispatch burns tokens on large stores | Med | Skill documents max-open-bugs advisory; use `--kind bug` enumerate (not kind:plan) to bound input |
| `issue-review.sh` --close followed by immediate read returns stale bleve state | Low | Read via refs path (`plan-bug-enumerate.sh`) for verification, not bleve `git bug ls` |

---

## 7. Global constraints

- Brew bash-5 (`#!/opt/homebrew/bin/bash`) for all scripts.
- All `git bug` store ops route through `with_store_lock` / `with_gitbug_lock`; no bare
  `git bug` in scripts outside approved helpers.
- No nested re-entry: a body under outer lock must not call `with_store_lock` again.
- `plan-import.sh` must not hold the store lock when calling `plan-bug.sh` subprocesses
  (child deadlock rule, existing constraint).
- New bats suites must be listed in `.claude/scripts/tests/run-tests.sh` (explicit aggregator).
- `plans/INDEX.md` never staged on feature branches (master-only post-merge fill).
- Zero warnings; no `Package.swift` changes.

---

## 8. Phase plan

| # | Title | Delivers | Prerequisites |
|---|---|---|---|
| 0 | Housekeeping | Any uncommitted work from prior session; confirm clean baseline bench | None |
| 1 | `plan-bug.sh cmd_import` | New subcommand; phases-file format; `plan-bug-cmd-import.bats` | Phase 0 |
| 2 | `issue-create` skill + `plan-import.sh` update | `issue-create.sh`; plan-import.sh loop update + progress output; `plan-import.bats` updated; `issue-create` SKILL.md | Phase 1 |
| 3 | Budget tighten + design-bug closures | `check-gitbug-cs-budget.sh` hold ceiling 500ms; close `2cb3dcc`, `8dff2fd`, `c67c8ea`, `aecd3af`, `251d036`; `420568c` remains accepted residual | Phase 2 |
| 4 | `issue-triage` skill | SKILL.md + dispatch shape; enumerate + agent analysis; structured report format | Phase 3 |
| 5 | `issue-review` skill | `issue-review.sh` (show/label-add/label-rm/close/comment); `issue-review` SKILL.md | Phase 4 |
| 6 | Docs + land | PROJECT.md updates; inventory pointer; CHANGELOG; merge-ready PR | Phase 5 |

---

## 9. Affected bugs (Group B + C from 2026-08-03 triage)

| Bug | Group | Resolution in this plan |
|---|---|---|
| `31d15d4` | B P1 | Fixed — Phase 1 + 2 (cmd_import batches 10→1 lock per plan) |
| `c0488ae` | B P1 | Fixed — Phase 2 (plan-import.sh delegates + progress output) |
| `2cb3dcc` | B P2 | Closed Phase 3 (500ms ceiling enacted) |
| `8dff2fd` | B P2 | Closed Phase 3 (on-demand policy documented, no code) |
| `c67c8ea` | B P2 | Closed Phase 3 (inventory complete, no residuals) |
| `420568c` | B | Accepted residual, re-confirmed Phase 3 |
| `aecd3af` | C P1 | Closed Phase 3 (root cause resolved by batching) |
| `251d036` | C | Accepted residual, re-confirmed Phase 3 |
