# git-bug store-access inventory

Canonical audit of every `git bug` / `with_store_lock` / `with_gitbug_lock` site under
`.claude/` (Plan `2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit`,
Phase 1, Decision D6).

**Contract:** prep outside lock → flock → one short CLI (or minimal locked body) → unlock →
handle result outside lock. Multi-write units that must stay atomic are marked
`atomic-multi` (D5).

## Operator entry points

| Need | Command |
|---|---|
| Single-op / multi-process CS bench | `/opt/homebrew/bin/bash .claude/scripts/bench-gitbug-cs.sh --iters 20 --multi 5` |
| Parallel stress (N≥4 workers; hang must be 0) | `/opt/homebrew/bin/bash .claude/scripts/bench-gitbug-cs.sh --parallel --workers 4 --ops 5` |
| Budget gate (hold/wait p95) | `/opt/homebrew/bin/bash .claude/scripts/check-gitbug-cs-budget.sh` |
| Score existing JSONL | `check-gitbug-cs-budget.sh --jsonl PATH --skip-bench` |

Env ceilings: `GITBUG_CS_HOLD_P95_MAX_MS` (default **500**, updated 2026-08-03: 5× measured p95=98ms), `GITBUG_CS_WAIT_P95_MAX_MS` (default 200).

**Canonical agent-facing create path (updated 2026-08-03):** `issue-create.sh` is the single
documented entry point for both `kind:bug` and `kind:plan` creation. Agents must not call
`file-bug.sh` or `plan-bug.sh` directly for creation. `plan-import.sh` delegates store writes
via `issue-create.sh --kind plan` (replaces old `plan-bug.sh cmd_new + cmd_phase_add × N` loop).

## Scan recipe (re-run to verify coverage)

```bash
# Scripts (primary)
rg -n 'git bug |with_store_lock|with_gitbug_lock' .claude --glob '*.sh'
# Hooks (any extension; scan even when empty)
rg -n 'git bug |with_store_lock|with_gitbug_lock' .claude/hooks || true
# Skill prose that instructs agents to bare-invoke git bug (not a shell site)
rg -n 'git bug ' .claude/skills --glob '**/SKILL.md'
```

Scan date: 2026-08-02. Hooks: **no hits**.

## Classification columns

| Column | Values |
|---|---|
| lock pattern | `definition` / `outer-cmd` / `per-op` / `helper-under-outer` / `bypass` / `via-other-script` / `intentional-bench` |
| risk | `ok` / `wide` / `bypass` / `atomic-multi` |
| action | `none` / `narrow` / `wrap-lock` / `document` / `done` |

## Inventory table

| File | Function / site | Op | Lock pattern | CLI count (est.) | Risk | Action | Notes |
|---|---|---|---|---|---|---|---|
| `lib/gitbug-store-lock.sh` | `with_store_lock` / `with_gitbug_lock` | flock + retry | definition | 0 (wrapper) | ok | none | Foundation; fd 9 released before return; dual `wait_ms`/`hold_ms` trace |
| `plan-bug.sh` | `cmd_new` | new + labels | outer-cmd + helper-under-outer | ~2–3 | atomic-multi | done | Create+labels under one outer CS (D5) |
| `plan-bug.sh` | `cmd_phase_add` | show + comment + label | outer-cmd + helper-under-outer | ~3–4 | atomic-multi | done | RMW phase node under one CS (D5) |
| `plan-bug.sh` | `cmd_phase_status` | show + label rm/new | outer-cmd + helper-under-outer | ~2–4 | atomic-multi | done | Status flip RMW (D5) |
| `plan-bug.sh` | `cmd_land` / `_land_store_side` | show release; stamp+close | per-op (split) | 1 + ~2 | ok | done | Tag/network outside flock; short locked store half |
| `plan-bug.sh` | `cmd_finish_land` | show + label + close | outer-cmd + helper-under-outer | ~2–3 | atomic-multi | done | Post-merge finish under one CS |
| `plan-project.sh` | `cmd_plan` | one `bug show` + format | per-op | 1 | ok | done | Snapshot under lock; markdown write unlocked |
| `plan-project.sh` | `cmd_ready` | one `bug show` + partition | per-op | 1 | ok | done | Snapshot under lock; partition unlocked |
| `plan-project.sh` | `cmd_index` | enumerate / project | per-op via enumerate | N | ok | none | Explicitly unlocked outer; enumerate locks per show |
| `plan-bug-enumerate.sh` | main loop | `bug show` | per-op | 1 per id | ok | none | Good shape |
| `plan-resolve.sh` | `_read_plan_bug` | show / scan | per-op (one outer for resolve) | 1–N | ok | none | One locked read unit |
| `plan-import.sh` | existing-id / kindless / labels | show list + label | per-op | 1 per locked call | ok | none | Multi-plan campaigns use process boundary elsewhere |
| `plan-cutover.sh` | slug imported / kind count | list/show | per-op | 1 | ok | none | Chunked import process policy |
| `plan-migrate.sh` | slug id / verify | list/show | per-op | 1 | ok | none | Chunked |
| `plan-bug-verify.sh` | `_read_bug_json` | show | per-op | 1 | ok | none | |
| `plan-bug-backfill-close.sh` | close one | status close | per-op | 1 | ok | none | One close per process by design |
| `plan-stop-triage.sh` | `_do_file` | list + new + label | outer-cmd + with_gitbug_lock | multi | atomic-multi | done | De-dup + create one CS (D5); prep outside |
| `plan-stop-triage.sh` | `_list_open` helper | `git bug bug --format json` | helper-under-outer | 1 | ok | none | Under `_do_file` outer lock |
| `plan-tag-on-merge.sh` | finish plan-bug | via `plan-bug.sh` | via-other-script | — | ok | none | No direct store mutate |
| `bench-gitbug-cs.sh` | single/multi probes | show | intentional-bench | 1 per op (or multi anti-pattern probe) | ok | none | Measurement; multi-same is diagnostic anti-pattern |
| `skills/plan-archive/scripts/plan-index.sh` | `_read_kind_plan_count` | list count | per-op | 1 | ok | none | |
| `skills/gh-pr-merge/scripts/plan-final-tag.sh` | landed stamp / release read | show + label | per-op | 1 | ok | none | Locked show/label |
| `skills/log-bug/scripts/file-bug.sh` | `_do_file` | new + label | outer-cmd + with_gitbug_lock | 2 | ok | done | Phase 3: locked create/label; skill points here |
| `skills/log-bug/SKILL.md` | Execution block | via file-bug.sh | via-other-script | — | ok | done | No bare `git bug` recipe |
| `skills/issue-create/scripts/issue-create.sh` | main | via file-bug.sh or plan-bug.sh import | via-other-script | — | ok | none | **Canonical agent-facing create path** (D1, 2026-08-03); delegates to file-bug.sh (bug) or plan-bug.sh import (plan); no direct store access |
| `skills/issue-review/scripts/issue-review.sh` | `--label-add`, `--label-rm`, `--comment`, `--close` | label/comment/close | per-op via with_gitbug_lock | ≤2 | ok | done | One-mutation-per-call (D7); --close is mutually exclusive with all other mutations |
| `skills/issue-review/scripts/issue-review.sh` | `--show` (default) | bug show | per-op | 1 | ok | none | Single locked read |

## Seed-table completeness (plan seed vs scan)

| Seed row | Present in inventory |
|---|---|
| `lib/gitbug-store-lock.sh` | yes |
| `plan-bug.sh` | yes |
| `plan-project.sh` | yes |
| `plan-bug-enumerate.sh` | yes |
| `plan-resolve.sh` | yes |
| `plan-import.sh` | yes |
| `plan-cutover.sh` / `plan-migrate.sh` | yes |
| `plan-bug-verify.sh` / `plan-bug-backfill-close.sh` | yes |
| `plan-stop-triage.sh` | yes |
| `plan-tag-on-merge.sh` | yes |
| `plan-final-tag.sh` | yes (`skills/gh-pr-merge/…`) |
| `plan-index.sh` | yes (`skills/plan-archive/…`) |
| `log-bug` / `file-bug.sh` | yes (locked helper + skill) |
| `bench-gitbug-cs.sh` | yes |
| `issue-create.sh` | yes (canonical agent create path, via-other-script) |
| `issue-review.sh` | yes (per-op locked mutations, D7) |

## Phase 3 Must-fix list (bypasses) — resolved

1. **`log-bug` bare `git bug`** — **done:** `file-bug.sh` + skill rewrite.
2. Agent-ad-hoc bare `git bug` remains policy-forbidden (Global Constraints).

## Phase 3 priority wide sites — resolved

1. `plan-project.sh` `cmd_plan` / `cmd_ready` — **done** (one locked show; format unlocked).
2. `plan-bug.sh` `land` — **done** (tag outside; store half locked). Other `cmd_*` remain **atomic-multi** (D5).
3. `plan-stop-triage.sh` `_do_file` — **atomic-multi** (de-dup + create); prep outside.

## Hooks

`.claude/hooks/**` — **zero** `git bug` / store-lock hits (re-run recipe).

## Coverage check

Every path from the fenced scan (`.sh` under `.claude` matching the three symbols) is either:

- a row in the inventory table, or
- a comment/string-only match with no executable store access (not listed as a call site).

Bats fixtures under `.claude/scripts/tests/*.bats` exercise locked paths via the scripts above; they are not separate production call sites.

## Residual judgment trackers

- Design bug `2cb3dcc` — measure hold/wait p95 defaults after CS baseline.
- Design bug `8dff2fd` — budget on every git-commit vs on-demand.
- Residual split judgment for atomic-multi sites after hold traces (Phase 3).
