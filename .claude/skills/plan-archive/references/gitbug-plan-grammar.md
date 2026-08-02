# git-bug plan-tracking grammar

The reserved label vocabulary and phase-comment header grammar that encode a plan
and its phases as a git-bug bug. This is the single canonical reference; the
deterministic mechanism that emits, validates, and parses every form below lives
in `.claude/scripts/plan-labels.sh` (the one place the grammar is implemented) and
is exercised by `.claude/scripts/tests/plan-labels.bats`. Later plan-tracking
scripts (`plan-bug.sh`, `plan-project.sh`, `plan-import.sh`) reuse `plan-labels.sh`
and never re-encode the grammar.

Substrate: git-bug v0.10.1, whose bugs live in `refs/bugs/*` (out of the working
tree) and sync via the installed lefthook hooks. A plan is a bug; a phase is a
comment on that bug; per-phase status is a label. Encoding uses **labels,
comments, and status only** — never git-bug metadata-set, which the shipping CLI
does not dependably expose (Decision D4).

## Entities

| Concept | git-bug object | Discriminator |
|---|---|---|
| Plan | a bug | `kind:plan` label |
| Phase (DAG node) | a comment on the plan-bug | `node`/`deps` header in the comment body |
| Phase status | a label on the plan-bug | `phase/<slug>:<state>` label |
| Real defect (incl. `/log-bug`) | a bug | `kind:bug` label |

A plan is a **DAG of phases**, not a linear list: each phase comment declares its
dependency edges, and the human-readable linear phase order is a topological sort
computed on read (Decision D2). Order is never stored, so concurrent structural
edits union nodes and edges instead of merging a sequence.

## Reserved label vocabulary

Every label is an exact string; consumers match the whole string. The `<slug>` in
a `phase/` label and in the `node`/`deps` header is a **phase-slug** — a lowercase
kebab token `^[a-z0-9]+(-[a-z0-9]+)*$`. The `slug:` label additionally requires the
Plan 3.8 **date-slug** form `^[0-9]{4}-[0-9]{2}-[0-9]{2}-<kebab>$`.

| Label | Form | Meaning |
|---|---|---|
| `kind:plan` / `kind:bug` | fixed | Entity discriminator (D3). Every plan-bug carries `kind:plan`; every real bug carries `kind:bug`. |
| `type:swift-macro` / `type:tooling` | fixed | Plan class (D8). Default `swift-macro`; existing tooling plans import as `tooling`. The label only — templating is deferred. |
| `slug:<YYYY-MM-DD-kebab>` | date-slug | The human plan label (Plan 3.8 slug). |
| `release:<major\|minor\|patch>` | fixed set | Declared release kind; the land-time versioning input. |
| `landed:<X.Y.Z>` | semver | Stamped at land; the plan→tag half of the version binding (D7). |
| `priority:<high\|med\|low>` | fixed set | Stop-cause triage priority. Carried **only** by an auto-filed `kind:bug` (never a plan). Set by `plan-stop-triage.sh` from the stop-cause class (see below). |
| `phase/<slug>:<state>` | phase-slug + state | Per-phase status (D4), where `<state>` ∈ `not-started`, `in-progress`, `complete`, `blocked`. |

### Stop-cause self-triage (`priority:`)

When the `plan-implement` workflow STOPs on a genuine failure, it auto-files one
`kind:bug` carrying a `priority:` label so the stop-cause is triaged, not dropped
(Plan `2026-07-29-plan-dag-hardening-self-triage`, D3). The deterministic mechanism —
priority mapping, a stable de-dup signature, and the filing itself under the shared
`with_store_lock` — lives in `.claude/scripts/plan-stop-triage.sh`; the workflow only
supplies the stop-cause class and the captured handoff. The class → priority mapping is:

| Stop-cause class | Priority |
|---|---|
| `test-failure` / `test-validity` / `completeness` (a broken or incomplete gate) | `high` |
| `scope` (drifted from the phase spec) | `med` |
| anything else (including a bare warning) | `low` |

The de-dup signature is `stop-cause: plan=<label> phase=<id> class=<class>` — the same
failure class at the same phase of the same plan is one stop-cause, so a re-run files no
second bug. Triage runs **only** on a genuine STOP, never on clean completion.

`plan-labels.sh emit <kind> <parts…>` produces each label; `plan-labels.sh
validate-label <label>` accepts exactly the forms above and rejects everything else.

## Phase-comment header grammar

Every phase comment **opens** with a single write-once header line, followed by the
phase's markdown (goal / steps / acceptance):

```text
<!-- node: <phase-slug> --><!-- deps: <phase-slug>,<phase-slug> -->
```

- `node` is the phase's slug — its identity in the DAG.
- `deps` is a comma-separated list of the phase-slugs this phase depends on; it may
  be **empty** — an emitted header for a root phase carries `<!-- deps:  -->`.
- `node` and `deps` are **write-once**: once a phase comment exists, its identity and
  edges do not change. Editing the phase body is a last-writer-wins register on the
  comment; adding a phase is a grow-only-set insert.

`plan-labels.sh header <node> [dep,dep,…]` emits a header; `plan-labels.sh
parse-header --node|--deps <body>` extracts each field; `plan-labels.sh
validate-comment <body>` asserts a body opens with a well-formed header. Each body
argument may be a literal string or a path to a file holding the body.

### Status lives in a label, never in the body (D4)

Per-phase status is the `phase/<slug>:<state>` **label**, deliberately kept out of
the comment body. Flipping a phase's status is then a pure label op that never
rewrites the phase's markdown and never collides with a concurrent status flip on a
different phase. The status values form a monotonic lattice
(`not-started < in-progress < complete`) with `blocked` as an orthogonal flag; a
merge takes the max.

## Discriminator invariant (Emphasis A)

Plans and real bugs share `refs/bugs/*` and the same `git bug bug` list, so every
plan query filters on `kind:plan` and every bug query on `kind:bug`. The invariant,
asserted by the discriminator fixture in `plan-labels.bats`:

> A `kind:plan` bug never appears in a bug view, and a `kind:bug` bug never appears
> in a plan view.

The **sanctioned list path** is the ref-based, kind-scoped
`plan-bug-enumerate.sh --kind plan|bug` (Plan
`2026-07-30-plan-tracking-store-health-and-shell-safety-hardening`, Phase 2, D3/D6).
It reads bug ids straight from `refs/bugs/*` and each bug under the store lock, so it
is complete regardless of index state — unlike the two native filters below, which
ride the stale bleve index (see "The bleve read-path deadlock" and its rebuild
finding). `--kind` IS the delineation contract: a `--kind bug` listing excludes every
`kind:plan` bug and vice versa, so a bug listing can never show a plan. A bug carrying
neither discriminator, or both, is a delineation violation surfaced under `--strict`
(`DELINEATION-VIOLATION=<id>`, exit 2) rather than silently mis-filed. Every
operator-facing bug-view caller (`plan-implement`, `phase-implement`, `git-worktree`,
`plan-create`) uses `--kind bug`; a bare `git bug ls` is never a listing.

The two native filters (blessed by the Phase 0 spike, git-bug v0.10.1) are correct in
FORM but ride the unreliable index, so use them only where a result is verified
complete and kind-scoped — the ref-based enumeration is the default:

- **List isolation** — the native flag: `git bug bug --label kind:plan`.
- **Projector** (needs full node/comment bodies): `git bug bug --format json | jq
  'map(select(any(.labels[]?; . == "kind:plan")))'`. The `.labels[]?` guard tolerates
  the `null`-labels shape git-bug emits for an unlabelled bug.

The query-qualifier form `git bug bug label:<x>` is **not** valid (`unknown
qualifier`); use the forms above.

## Concurrency & the refs-global rollback trade (D5)

Plan state lives in `refs/bugs/*`, **out of the working tree**. That is the whole
point of the substrate: two sessions in one worktree can each advance the plan
without colliding on shared files or `HEAD`, because a status flip is a ref write,
not a file edit. The headline acceptance test (`plan-concurrency.bats`) pins this —
two sessions flip two different phases, both land, and the working tree is
byte-identical before and after.

**The trade (D5).** Because refs are global, plan state does **not** revert with a
code-level `git reset`/branch discard. Rolling a Swift change back does not roll the
plan's phase status back. This is a conscious choice: the coordination layer is not
code, and the multi-session win outweighs branch-atomic rollback. The generated
`plans/*.md` projection remains as the rollback/inspection surface.

**Store access is serialized, not parallel.** git-bug's local store is *not* safe
for concurrent access: on v0.10.1 the **read** path (`git bug bug show`) BLOCKS on
the bleve index under contention rather than failing fast, so two un-coordinated
`plan-bug.sh` operations against one store can **deadlock** (measured ~13% of
concurrent flips) inside a read that never returns — and a bounded retry cannot
rescue a call that never comes back. Therefore every store-touching op runs under
**one exclusive `flock`** on a repo-common lockfile
(`<git-common-dir>/plan-bug-store.lock`, via `with_store_lock`): at most one store
op touches git-bug at a time. `flock` is required on `PATH` (`brew install flock`).

**Critical-section contract** (Plan
`2026-08-02-git-bug-cs-performance-analysis-and-store-access-audit`):

1. Prep argv / pure work **outside** the lock.
2. `with_store_lock` → flock → **one short CLI** (or a documented `atomic-multi` body) →
   **release fd 9 before return** so the exclusive hold cannot leak past the function.
3. Handle stdout/stderr/exit **outside** the lock.

Optional dual metrics: `wait_ms` (time blocked acquiring the flock) and `hold_ms` (time
holding it) via `GITBUG_CS_TRACE` / `GITBUG_CS_TRACE_FILE`. Measure with
`bench-gitbug-cs.sh` (including `--parallel`); gate with `check-gitbug-cs-budget.sh`.
Site inventory: `.claude/scripts/references/gitbug-store-access-inventory.md`.

The safety the concurrency test demonstrates is therefore **concurrent sessions,
serialized store access** — the sessions fire in parallel and each completes intact
(no lost update, no partial read-modify-write, no working-tree write); they do not
access git-bug in parallel. Short CS keeps wait times low under multi-worktree load.
As defense-in-depth against a git-bug process *outside* plan scripts (e.g. the lefthook
ref-sync) touching the store, mutating writes additionally pass through the bounded
`with_gitbug_lock` retry.

### Every store access routes through the shared lock (all scripts)

The shared lock is no longer `plan-bug.sh`-only. Since Plan
`2026-07-29-verified-git-bug-store-migration-and-mechanical-land` (D5) **every**
plan-tracking script that touches the store — `plan-resolve.sh`, `plan-project.sh`,
`plan-import.sh`, `plan-cutover.sh`, `plan-migrate.sh`, `plan-stop-triage.sh`, and the
`log-bug` `file-bug.sh` helper — sources `lib/gitbug-store-lock.sh` and routes its
git-bug read **and** write through the one `with_store_lock` on
`<git-common-dir>/plan-bug-store.lock`. A scattered direct `git bug` call from any
script would defeat the lock and re-expose the deadlocking read path, so no script
makes one. The helper never re-wraps a lock a parent already holds: a child
re-acquiring the same `flock` self-deadlocks, so a script that runs under an
already-held lock calls git-bug directly rather than nesting a second `with_store_lock`.

## The bleve read-path deadlock and its permanent workaround

git-bug **v0.10.1 is the latest release** — there is no newer version to upgrade to, and
forking or patching git-bug's Go source is out of scope for plan tooling. Its bleve read
index has an **internal deadlock** that recurs even with zero concurrent readers and even
under the serialized `with_store_lock`: a **single-process multi-plan import** wedges
after the first plan, both processes sleeping at 0% CPU with no output. A lock cannot fix
an in-process wedge, so the deadlock is **engineered around, not fixed upstream** (D3 of
the migration plan). The permanent mechanism has three parts, all in `plan-cutover.sh`
(`chunked` / `migrate`) and `plan-migrate.sh`:

- **Chunk one plan per fresh git-bug process** — the single-file `plan-import.sh import
  --file <one plan>` is the reliable unit; a fresh process per plan never reaches the
  multi-plan wedge.
- **Per-plan timeout** — each import is bounded by `CUTOVER_PLAN_TIMEOUT` (via the
  coreutils `timeout`/`gtimeout`); a wedge turns into a named, surfaced failure instead of
  a hang.
- **Resumable skip-done loop** — import is an idempotent upsert-by-slug, so a re-run skips
  any plan already ignited and continues from the wedge until every plan resolves
  `SOURCE=gitbug`.

The land-time cutover (`plan-tag-on-merge.sh`) is additionally made **best-effort
non-blocking** (D6): it runs under a wall-clock timeout **after** the tag ref is already
pushed, so a cutover hang is a logged warning, never a release-blocking hang, and the
`SOURCE=file` fallback stays authoritative for any label the cutover has not yet ignited.

### The stale-index read surface and the ref-based enumeration fallback

Beyond the import-time wedge, the bleve **list** surface is separately unreliable on
0.10.1: `git bug ls` surfaces only a handful of the store's bugs (measured 3–7 of 135+
at the 2026-07-30 triage) and `git bug bug --format json` fails on ~19, while per-ref
`git bug bug show` and a direct `refs/bugs/*` scan are complete and reliable (bug
`aaf8251`).

**Rebuild finding (OQ3, measured 2026-07-30).** Deleting the cache/index under
`<git-common-dir>/git-bug/` and letting git-bug rebuild does **not** recover the store:
after a full cache+index removal and rebuild, `git bug bug ls` still surfaced only 6–7
of 147 bugs. The incompleteness is therefore an **upstream 0.10.1 limitation, not a
stale-cache artifact** — a rebuild is advisory at best and is not a repair. The
ref-based fallback ships regardless.

**Fallback contract.** `plan-bug-enumerate.sh` (Phase 2) is the reliable enumeration
every plan-tracking script uses instead of the native list filters: it lists bug ids
from `refs/bugs/*` (a plain git ref read, no lock) and reads each bug under the shared
`with_store_lock`, emitting a stable `id\tstatus\tlabels\ttitle` TSV filterable by
`--kind plan|bug` and `--label <k>`. `plan-resolve.sh` (slug → plan-bug lookup),
`plan-project.sh` (`all_plan_ids`), and `plan-bug-backfill-close.sh` (landed-but-open
work-list) all source or invoke it in place of the whole-store `git bug bug --format
json`. NOTE: this fixes the *enumeration* (which bugs exist); the per-bug
`git bug bug show` reads a projection then makes remain subject to the same 0.10.1
read-path flakiness — the documented upstream limitation this plan works around, not
fixes.
