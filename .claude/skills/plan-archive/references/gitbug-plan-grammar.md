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
| `phase/<slug>:<state>` | phase-slug + state | Per-phase status (D4), where `<state>` ∈ `not-started`, `in-progress`, `complete`, `blocked`. |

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

Two canonical filters (both blessed by the Phase 0 spike, git-bug v0.10.1):

- **List isolation** — the native flag: `git bug bug --label kind:plan`.
- **Projector** (needs full node/comment bodies): `git bug bug --format json | jq
  'map(select(any(.labels[]?; . == "kind:plan")))'`. The `.labels[]?` guard tolerates
  the `null`-labels shape git-bug emits for an unlabelled bug.

The query-qualifier form `git bug bug label:<x>` is **not** valid (`unknown
qualifier`); use the two forms above.
