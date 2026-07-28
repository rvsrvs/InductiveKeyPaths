# Plans as a git-bug-backed CRDT DAG

> **Release:** patch
> **Landed:** _assigned at land_
> **Version target:** assigned at land (release: patch) — expected `0.3.9` on top of `0.3.8`, staying in the 0.3 series (per user).
> **Depends on:** `0.3.8` (Plan 3.8 implemented and tagged) — **hard dependency**. This plan builds
> directly on Plan 3.8's date-slug scheme (the slug becomes a plan-bug label) and its annotated-tag
> `plan:` trailer (the tag→plan binding). It must land on top of a tagged `0.3.8`. Phase 0 re-confirms
> the tag as a guard.

---

## Overview

This is a tooling/meta plan: it modifies the `.claude/` skill, workflow, and mechanism-script
infrastructure plus the `plans/` tracking surface only — it touches no Swift and no library API. It
reworks how plans and phases are **tracked** so that the process becomes a **more productive
parallel-AI workflow**: multiple AI sessions attached to one worktree can each advance a different
_ready_ unit of work conflict-free, instead of contending on the working-tree files that hold plan
state today (`plans/*.md` checklist markers, the `.claude/progress/*` ledger, and `INDEX.md`, all
under a single `HEAD`).

The model shift: a plan is a **DAG of work-units**, not a linear phase list. The linear phase-list
humans read is a **rendered view** (a topological sort of the DAG), not stored state — which is what
makes concurrent structural edits mergeable (you never merge _order_, you union nodes and edges). Two
levels are modelled now — a **plan** (container) and its **phases** (DAG nodes with dependency edges)
— architected so it can grow to nested units later without a rewrite (dependency edges are ID
references; a later plan widens the target set to reach cross-plan / program-wide graphs).

The substrate is **git-bug** (v0.10.1, already installed and lefthook-synced), chosen over Dolt (too
heavy — the reason the user left `beads`' Dolt backend), `beads` itself (right semantics, unusable
quality), a hand-rolled op-log, and a Swift/Go program (Swift is reserved for the CAINS product
research; no Go). git-bug stores issues in **refs, out of the working tree**, which is precisely what
makes concurrent same-worktree sessions contention-free. All new mechanism code is **bash + `jq`**,
consistent with this repo's "mechanism scripts are bash only" mandate; the human-readable `plans/…md`
and `INDEX.md` become **generated projections** over the git-bug issue graph.

Provenance for the design (this multi-turn read-only brainstorm, and the superseded
`compositional-ai/process-1` / `process-kzb` exploration it rejected) is filed as a git-bug in
Phase 0, mirroring Plan 3.3/3.4's handling of external sources.

### Delivered vs. deferred

| | Plan 3.8 state (tracking) | This plan's end state |
|---|---|---|
| Plan storage | working-tree `plans/*.md` (date-slug) is source of truth | git-bug **bug** is source of truth (`kind:plan`); `plans/*.md` becomes a generated projection |
| Phase state | checklist markers + `.claude/progress/*` ledger + commit subjects (3 places) | one git-bug **comment per phase** (node) + a `phase/<slug>:<state>` **label** (single source; ledger retired) |
| Dependencies / order | implicit linear Dewey order | explicit **DAG** (`deps` in each phase comment); linear order is a topo-sort **view** |
| Plan index | `INDEX.md` hand/awk-maintained | `INDEX.md` **generated** by the projector from `kind:plan` bugs + tags |
| Plan ↔ version binding | `Landed:` header in file + tag `plan:` trailer | tag `plan:<bug-id>` trailer (unchanged anchor) + `landed:` **label**; no working-tree half |
| Plan vs. real bug | undistinguished in `refs/bugs/*` | explicit **`kind:plan`** vs **`kind:bug`** on every bug (existing bugs retro-labelled) |
| Plan class (tooling vs Swift) | undistinguished | a **`type:swift-macro\|tooling`** label reserved and stamped (default `swift-macro`) — the _label_ only; the template machinery is **deferred** |
| Multi-session on one worktree | collides (shared files/`HEAD`) | contention-free (state in refs); headline acceptance test in Phase 6 |
| Concurrency of edits | not a CRDT | state-based CRDT: G-Set(nodes) ⊕ G-Set(edges) ⊕ status lattice ⊕ body LWW, realised via git-bug ops |

> The canonical Lens/Prism/Traversal rows of the plan-template Delivered-vs-deferred table are
> intentionally absent: this is a meta/tooling plan with no optic-API deliverables, so the rows track
> tracking-infrastructure capabilities instead. The Decision Log (D1–D9) stands in for a titled
> "Architectural Notes" section, per the plan-create convention for tooling plans (Plan 3.4).

### Unchanged behaviors

Explicit regression contract — must be identical after this plan:

- All `Sources/`, `Package.swift`, and every `.swift` file — byte-for-byte unchanged; the package
  still builds with zero warnings. This plan adds no public symbols.
- The **code-commit subject grammar** `Plan <label> · Phase <n> — <title>` on Swift/tooling commits
  is unchanged — it is orthogonal to where tracking state lives and remains the CHANGELOG/history key.
- Existing version tags `0.1.0`–`0.3.8` and their annotated `plan:` trailers are immutable and
  untouched. Land-time semver computation (`next-version.sh` collision-retry, Plan 3.2/3.8) is
  reused, not replaced — only its _input source_ for the release kind changes (a label, not a header).
- Plan 3.8's date-slug scheme is **built on, not replaced**: the slug becomes the plan-bug's
  `slug:` label; `parse-plan-id.sh` keeps resolving date-slug (and deprecated Dewey) labels.
- The `/log-bug` label vocabulary (`deferred`/`design`/`test-gap`/`out-of-scope`/`evolution`) still
  fires; those issues gain a `kind:bug` label but keep their existing labels and behavior.
- Until the **explicit cutover gate (Phase 5)** is passed, the file-based path (`plans/*.md`,
  `.claude/progress/*`, hand-maintained `INDEX.md`) keeps working unchanged — migration is additive.

---

## Non-Goals

- No Swift library changes — no edits to `Sources/`, `Package.swift`, or any `.swift` file. The
  tracking tool stays bash + `jq` + git-bug; Swift is reserved for the CAINS product research.
- No Go, no Dolt, no `beads` adoption, and no hand-rolled CRDT engine — git-bug owns storage, merge,
  and sync.
- **Does not build the plan-type templating machinery.** The `type:swift-macro|tooling` _label_ is
  reserved and stamped in this plan; the dedicated `plan-template-tooling.md` and the
  `plan-create --type` selection/rework are **deferred to a follow-up plan** (D8, Open Questions).
- Does not resurrect or target `process-kzb` / the `process-1` role framework (superseded by this
  repo's skill/workflow/script process).
- Does not model cross-plan or nested-unit DAGs yet — two-level only, architected not to preclude
  them (D2).
- Does not delete any historical `plans/*.md` file or rewrite any existing tag; the files remain as a
  generated projection and as a rollback path.
- Does not rely on git-bug **metadata-set** (unavailable/unreliable via the shipping CLI) — encoding
  uses **labels, comments, and status only** (D4).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| git-bug CLI cannot filter by label (`git bug bug --label kind:plan`), so plan/bug separation can't be queried cleanly | Med (High impact) | **Phase 0 spike** confirms the flag; if it fails, the projector filters `--format json` output with `jq` on the `labels` array. Either path keys on `kind:plan`. |
| Two sessions writing the **same** plan-bug race on git-bug's local store lock | Med | Partition work by _phase_ (distinct `phase/<slug>` labels, distinct comment adds → commute); wrap every mutating `git bug` call in a bounded **retry wrapper** (mirrors `tag-release.sh`'s collision-retry). **Superseded at Phase 6:** git-bug's read path _blocks_ under contention (deadlock, not fail-fast), so retry cannot rescue it — every `plan-bug.sh` op now serializes behind one `flock` (`with_store_lock`); see the D5 land-time correction. |
| Projector round-trip is lossy — generated `.md` doesn't faithfully represent the imported plan | Med (High impact) | **Dual-run validation gate (Phase 4)** semantically diffs imported-bug→projected-`.md` against the original before any cutover; files remain until it passes. |
| Rewiring land-time versioning / `phase-implement` mid-stream breaks an in-flight plan | Med | Additive until the **explicit cutover gate (Phase 5)**; old file path stays live and reversible; cutover is one gated, revertible step. |
| Retro-labelling ~40 existing bugs `kind:bug` mislabels or double-labels | Low | Idempotent labeler with a `--dry-run` that prints the plan and a count; re-runnable; a bats/route-verify fixture asserts every non-plan bug ends `kind:bug` and no plan-bug does. |
| Loss of branch-atomic rollback (refs are global) surprises a rollback workflow | Med | Documented as a conscious trade (D5); the coordination layer is not code; the Phase 6 acceptance test exercises the intended concurrent model. |
| git-bug refs not shared to a fresh clone / CI | Low | Refs ride the existing remote via the lefthook bug-ref sync already installed; Phase 0 confirms push/pull of `refs/bugs/*` works. |

---

## Global Constraints

- **All scripting code is bash** — every new mechanism script is a bash `.sh` file with the
  `#!/opt/homebrew/bin/bash` (brew bash-5) shebang, shellcheck-clean and `shfmt`-formatted. `jq` is
  the only additional dependency (already used); no Python/Node/Ruby for mechanism.
- **bats** suites for every new or changed script pass; discriminator/ready-set/idempotency
  properties are expressed as **executable fixtures** (bats / `route-verify`-style), not prose.
- **Never `mapfile` in a raw Bash-tool call** and always guard a non-empty list before any mutating
  expansion (CLAUDE.md hard rule; the `run-linters.sh` corruption precedent).
- **git-bug encoding uses labels, comments, and status only** — no reliance on metadata-set (D4).
- **Skill/markdown changes** pass `markdown-review`; skill `description:` fields stay WHEN-only,
  third person, ≤ 500 chars (verified by `/context-review` in Phase 7).
- **Repeatable-process principle** — every deterministic step (create, label, project, import,
  retro-label) lives in a script, never in skill or agent prose.
- **No Swift changes** — do not edit `Sources/`, `Package.swift`, or any `.swift` file.
- **Migration is additive and reversible** — no phase before the Phase 5 cutover gate removes or
  overwrites a file-based tracking artifact; files remain as the rollback path after cutover.
- **Worktree discipline** — `enforce-worktree-branch.sh --preflight --rebase` before any work;
  resolve `.claude/` paths via `git rev-parse --show-toplevel`; stay on the assigned worktree branch.
- **Code-review gate for bash/markdown-only phases** — every phase touches only bash and markdown, so
  `/script-review` (on changed scripts) plus `/markdown-review` (on changed markdown) is the
  intentional code-review gate; the absence of a Swift `/code-review` line is by design.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping, gate & git-bug spike | `0.3.8` tag guard, clean ledger, provenance git-bug, and a confirmed answer on `git bug` label-filter vs `jq` fallback |
| 1 | Label grammar & entity discriminators | Reserved label vocabulary (`kind:plan`/`kind:bug`, `type:…`, `slug:`, `release:`, `landed:`, `phase/<slug>:<state>`) + node/deps comment-header grammar + a discriminator fixture (Emphasis A) |
| 2 | Plan/phase CRUD scripts | `plan-bug-new`, `phase-add`, `phase-status`, `plan-land` over `git bug`, with a lock-retry wrapper |
| 3 | Projector (read path) | `jq` projector: `kind:plan` bugs → topo-sorted `plans/<slug>.md` + generated `INDEX.md` + ready/blocked report; idempotency + ready-set fixtures |
| 4 | Migration importer & dual-run | `plans/*.md` → plan-bugs importer; retro-label existing bugs `kind:bug`; semantic round-trip validation (Emphasis B, pre-cutover) |
| 5 | Rewire tooling & cutover gate | Rewire resolver/index/log/land + phase/plan skills to git-bug; retire `.claude/progress/*`; explicit, reversible cutover gate (Emphasis B) |
| 6 | Concurrency acceptance | Headline test: two sessions advance two different ready phases in one worktree, no lost update, no working-tree conflict; document the refs-global rollback trade |
| 7 | Exports, Docs, CHANGELOG | CLAUDE.md / PROJECT.md / coding-standards / wiki updates; skill-graph refresh; `/context-review`; CHANGELOG |
| 8 | Commit & Tag | `0.3.9` release commit + land-time tag (release: patch) |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Substrate is git-bug | Need a git-native, light, CRDT store already in the dev flow | (a) Dolt; (b) beads; (c) hand-rolled op-log; (d) Swift/Go program; (e) git-bug | git-bug — refs-based, lefthook-synced, already installed; reject Dolt (heavy), beads (quality/Go), Swift/Go (product-only), hand-rolled (needless engine) |
| D2 | A plan is a DAG; linear phase-list is a rendered view | Concurrent edits to a _list_ force sequence-CRDTs; a DAG unions nodes/edges | (a) linear list; (b) DAG with order stored; (c) DAG with order derived | DAG with order **derived** (topo-sort); two-level now, nesting later via ID-reference edges |
| D3 | Explicit `kind:plan` / `kind:bug` on every bug | Plans and real bugs share `refs/bugs/*` and the same list surface | (a) absence of `kind:plan`; (b) stamp both sides | Stamp **both** — plan-bugs `kind:plan`, all real bugs retro-labelled `kind:bug` (cleaner queries; explicit) |
| D4 | Encode on labels + comments + status only | git-bug metadata-set is unavailable/unreliable via the CLI | (a) use metadata; (b) labels/comments/status only | Labels/comments/status only; status is a `phase/<slug>:<state>` **label**, never in the comment body |
| D5 | Refs-global storage; trade away branch-atomic rollback | git-bug refs are global (contention-free) but do not revert with a code `git reset` | (a) working-tree `.beads`-style (rollback, but collides); (b) refs (no rollback, no collision) | Refs — the coordination layer is not code; the multi-session win is the priority |
| D6 | `plans/*.md` and `INDEX.md` are generated projections | Source of truth must be the mergeable op-log, but humans/PRs/wiki still read files | (a) files canonical; (b) op-log canonical + files generated | Op-log (git-bug) canonical; files generated + committed for readability/review |
| D7 | Plan↔tag binding needs no separate mapping file | Version binding must survive in git objects, not a mutable file | (a) mapping file; (b) tag trailer + issue label | tag `plan:<bug-id>` trailer (stable anchor; slug is decoration) + `landed:` label; INDEX version/tag columns generated |
| D8 | Reserve the `type:swift-macro\|tooling` label now; defer templating | User wants to _begin_ distinguishing tooling vs Swift plans, but full templating is its own scope | (a) full templating now; (b) label now, templating later; (c) nothing | Reserve + stamp the label (default `swift-macro`); defer `plan-template-tooling.md` + `plan-create --type` to a follow-up plan |
| D9 | Migration is additive + reversible with an explicit cutover gate | Rewiring live tracking mid-flight is dangerous | (a) hard cutover; (b) additive dual-run + gate | Additive import + round-trip validation, then one gated, reversible cutover; files remain |

### D1 — Substrate is git-bug

The whole point is a coordination layer that (a) lives in git like the rest of the flow, (b) merges
concurrently, and (c) is light. git-bug already ships in the repo's first-time setup, stores issues in
`refs/bugs/*` synced by the installed lefthook hooks, and provides the CRDT merge and query surface.
Dolt was rejected because it is a _separate_ versioned store with its own remote (the weight the user
abandoned when leaving beads' Dolt backend); beads has the right semantics but unusable quality and is
Go; a hand-rolled op-log would duplicate git-bug's engine; a Swift/Go program spends the effort in the
wrong place (Swift is for the product, Go is off the table).

### D2 — A plan is a DAG; the linear phase-list is a rendered view

Merging a _linear phase list_ means merging order, which is the hard case (sequence CRDTs). Modelling
a plan as a DAG of nodes (phases) and dependency edges makes the state a union of sets, and the linear
order humans read a **topological sort** computed on read. The DAG decomposes into standard,
trivially-mergeable CRDTs: a grow-only set of nodes, a grow-only set of edges, a per-node monotonic
**status lattice** (`not-started < in-progress < complete`, with `blocked` as an orthogonal flag;
merge = max), and a per-node body LWW-register. Two levels (plan → phase) are modelled now; because
edges are ID references, a later plan reaches nested and cross-plan graphs by widening what an edge may
target — no rewrite.

### D3 — Explicit `kind:plan` / `kind:bug` on every bug (Emphasis A)

git-bug's entity type is hard-coded to "bug", so genuine defects (including `/log-bug` issues) and
plans share `refs/bugs/*` and the same `git bug bug` list. Every plan-tooling query and the projector
therefore filter on a reserved **`kind:plan`** label; to make the split symmetric and unambiguous,
existing real bugs are **retro-labelled `kind:bug`** in Phase 4 and `/log-bug` is updated to stamp
`kind:bug` on new ones. A fixture asserts no `kind:bug` issue ever appears in a plan view and no
`kind:plan` issue ever appears in a bug list.

### D4 — Encode on labels + comments + status only

The shipping `git bug` CLI reliably sets comments (markdown bodies), labels (arbitrary strings), and
status (`open`/`closed`); metadata-set is not dependably exposed. So: a **plan** is a bug; each
**phase (node)** is a **comment** whose body carries a write-once header
`<!-- node: <slug> --><!-- deps: <slug>,<slug> -->` plus the phase's markdown (goal/steps/acceptance);
**per-node status** is a **label** `phase/<slug>:<state>` — deliberately _not_ in the comment body, so
flipping a phase's status is a pure label op that never rewrites the phase's markdown and never
collides with a concurrent status flip on another phase.

### D5 — Refs-global storage; trade away branch-atomic rollback

git-bug stores in refs that are global to the repo, which is exactly why concurrent same-worktree
sessions do not contend on the working tree — the primary requirement. The conscious cost, relative to
a `beads`-style working-tree store, is that plan/issue state does **not** roll back with a code
`git reset`. Because this is a coordination layer (not code), that trade is correct; Phase 6's
acceptance test validates the intended concurrent model rather than a rollback model.

> **Update (Phase 6, land-time correction).** The acceptance test uncovered that git-bug's local
> store is _not_ safe for parallel access: on v0.10.1 the read path (`git bug bug show`) BLOCKS on the
> bleve index under contention rather than failing fast, so two un-serialized `plan-bug.sh` operations
> deadlock (~13% of concurrent flips) — the "partition by phase → commute" + bounded-retry mitigation
> in Risk-2 below cannot rescue a read that never returns. Resolution: every `plan-bug.sh` operation
> now runs end-to-end under one exclusive `flock` on `<git-common-dir>/plan-bug-store.lock`
> (`with_store_lock`), so store access is **serialized, not parallel**. The D5 win is preserved —
> concurrent _sessions_ are safe (no lost update, no working-tree write) because their store access is
> serialized — but the promise is serialized-safe concurrency, not parallel commuting writes. Flips are
> sub-second, so serialization is immaterial. Canonical detail: `plan-archive` →
> `references/gitbug-plan-grammar.md` § "Concurrency & the refs-global rollback trade (D5)".

### D6 — `plans/*.md` and `INDEX.md` are generated projections

The mergeable git-bug op-log is the source of truth, but humans, PR review, the wiki, and DocC still
read files. So the projector renders `plans/<slug>.md` (a topo-sorted phase-list with
`[ ]/[x]/[~]/[!]` derived from status labels) and `INDEX.md` (from all `kind:plan` bugs + tags), and
those are committed for readability. Regeneration is idempotent (byte-stable), so a projection diff is
always meaningful.

### D7 — Plan↔tag binding needs no separate mapping file

The tag→plan direction already lives immutably in the annotated tag's `plan:` trailer (Plan 3.8); this
plan anchors that trailer on the **bug ID** (truly stable) with the slug as decoration. The plan→tag
direction is a `landed:<X.Y.Z>` label stamped on the bug at land. `INDEX.md`'s Version/Tag columns are
therefore generated, never hand-maintained, and there is no separate mapping file to keep in sync.

### D8 — Reserve the `type:` label now; defer the templating machinery

The user wants to _begin_ distinguishing tooling plans from Swift-development plans. The cheap,
durable first step is a reserved **`type:swift-macro|tooling`** label, stamped by `plan-bug-new` and
the importer (default `swift-macro`; existing tooling plans 3.2–3.8 imported as `tooling`). The heavier
work — a dedicated `plan-template-tooling.md` and a `plan-create --type swift-macro|tooling` selection
that picks the template — is deferred to a follow-up plan (recorded in Open Questions with the settled
`--type` design), so this plan stays a lean spine.

### D9 — Migration is additive and reversible with an explicit cutover gate

Rewiring the live tracking system is the riskiest part. The importer is additive (it creates bugs but
leaves every `plans/*.md`, the `.claude/progress/*` ledger, and the hand-maintained `INDEX.md` in
place); a **round-trip validation gate** must pass before the single, explicit **cutover** step in
Phase 5 flips the tooling to read/write git-bug and retires the ledger. Cutover is revertible: the file
path remains as the rollback surface.

---

## Phase 0 — Housekeeping, gate & git-bug spike

### Goal

Confirm a clean ledger and the `0.3.8` hard dependency, file the design provenance as a git-bug, and
**spike git-bug's label-filter capability** so Phases 1–3 know whether to rely on `git bug bug --label`
or a `jq` fallback.

### Interfaces

- **Consumes:** current git state; `git tag --list '0.3.*'`; `git bug bug` list + `--format json`;
  `/log-bug`; `/wiki-ingest`.
- **Produces:** a provenance git-bug (design brainstorm + rejected `process-kzb` alternative); a
  recorded decision on label-filter vs `jq` fallback; a ledger note that this plan's gate is
  `/script-review` + `/markdown-review`.

### Prerequisites

Plan 3.8 Commit & Tag complete `[x]`; current max tag `0.3.8`.

### Steps

1. Run `git status` — confirm the working tree is clean except this plan file.
2. Run `git tag --list '0.3.*'` — confirm `0.3.8` is present. **Hard dependency:** if absent, **HALT**
   and coordinate rather than tagging `0.3.9` against a missing base.
3. Spike git-bug label handling on a throwaway bug (deleted after): create a bug, add a label
   `kind:plan-spike`, then verify which of `git bug bug --label kind:plan-spike` and
   `git bug bug --format json | jq 'select(.labels[]?...)'` correctly isolates it. Record the working
   query as the canonical filter for the projector (Risk-1 resolution). Delete the throwaway bug.
4. Confirm `refs/bugs/*` push/pull works through the installed lefthook sync (a dry inspection; no
   force).
5. Ingest the design provenance via `/wiki-ingest` (this brainstorm's conclusions and the rejected
   Dolt/beads/`process-kzb` alternatives) and file a `/log-bug` issue recording it as
   accepted-and-deferred provenance.
6. Note in the phase ledger that all phases use `/script-review` + `/markdown-review` (no Swift).

### Checklist

- [x] Working tree clean (except this plan file)
- [x] `0.3.8` tag confirmed present (hard dependency); HALT-and-coordinate if absent
- [x] Canonical plan/bug filter query determined (`git bug bug --label` **or** `jq` fallback) and recorded
- [x] `refs/bugs/*` sync confirmed; throwaway spike bug deleted
- [x] Design provenance ingested to wiki + `/log-bug` filed (accepted-and-deferred)
- [x] Ledger notes the bash/markdown gate for this plan
- [x] `markdown-review` run on this plan file; findings fixed

---

## Phase 1 — Label grammar & entity discriminators

### Goal

Lock the reserved git-bug label vocabulary and the phase-node/dependency comment-header grammar, and
prove — with a fixture — that plans and real bugs never cross-contaminate (Emphasis A).

### Interfaces

- **Consumes:** the Phase 0 filter decision; `/log-bug` label vocabulary; Plan 3.8 slug scheme.
- **Produces:** `.claude/scripts/plan-labels.sh` (a single source that emits/validates the reserved
  labels and parses/validates the comment-header grammar) + its bats suite; a grammar reference doc
  (`.claude/skills/plan-archive/references/gitbug-plan-grammar.md` — the single canonical target the
  Phase 6 documentation step writes to); a discriminator fixture.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Define and document the reserved label vocabulary in one place:
   - `kind:plan` (plan-bug) vs `kind:bug` (real bug) — the discriminator (D3).
   - `type:swift-macro` / `type:tooling` — plan class; default `swift-macro` (D8).
   - `slug:<YYYY-MM-DD-kebab>` — the human plan label (Plan 3.8 slug).
   - `release:<major|minor|patch>` — declared release kind (land input).
   - `landed:<X.Y.Z>` — stamped at land.
   - `phase/<slug>:<not-started|in-progress|complete|blocked>` — per-node status (D4).
2. Define the phase-comment header grammar: a write-once leading block
   `<!-- node: <phase-slug> --><!-- deps: <phase-slug>,<phase-slug> -->` followed by the phase's
   markdown (goal/steps/acceptance). Document that `node`/`deps` are write-once and status lives only
   in labels.
3. Implement `plan-labels.sh` to emit each label form, validate a label string, and parse/validate a
   comment header — the deterministic grammar mechanism every later script reuses.
4. Add a **discriminator fixture** (bats / `route-verify`-style): given a fixture repo with one
   `kind:plan` bug and one `kind:bug` bug, assert the canonical plan filter returns exactly the plan
   and the canonical bug filter returns exactly the bug.

### Checklist

- [x] Reserved label vocabulary documented in one grammar reference
- [x] Comment-header grammar (`node`/`deps` write-once; status in labels) documented
- [x] `plan-labels.sh` emits/validates every label form and parses the comment header
- [x] Verified by — `plan-labels.bats` (grammar) + the discriminator fixture (plan never in bug view, bug never in plan view)
- [x] `shellcheck` clean; `shfmt` applied; bats suite passes
- [x] `script-review` on the script; `markdown-review` on the grammar doc; findings fixed

---

## Phase 2 — Plan/phase CRUD scripts

### Goal

Provide the write path over `git bug` — create a plan-bug, add phase nodes, flip phase status, and land
— each mutating call wrapped in a bounded lock-retry.

### Interfaces

- **Consumes:** `plan-labels.sh`; `git bug bug new/comment/label/status`; `next-version.sh`,
  `tag-release.sh` (land-time versioning, reused).
- **Produces:** `.claude/scripts/plan-bug.sh` with subcommands `new`, `phase-add`, `phase-status`,
  `land` (plus a shared `with-gitbug-lock` retry wrapper) + bats.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. `plan-bug.sh new --slug <slug> --title <t> [--type swift-macro|tooling] --release <kind>`: create a
   bug, stamp `kind:plan`, `slug:`, `type:` (default `swift-macro`), `release:`; write the plan
   overview as the create-message.
2. `plan-bug.sh phase-add --plan <id> --node <phase-slug> [--deps a,b] --body-file <md>`: add a comment
   whose header encodes `node`/`deps` (validated via `plan-labels.sh`) and stamp
   `phase/<phase-slug>:not-started`.
3. `plan-bug.sh phase-status --plan <id> --node <phase-slug> --state <state>`: remove the old
   `phase/<slug>:*` label and add the new one (pure label op; conflict-free per phase).
4. `plan-bug.sh land --plan <id>`: read the `release:` label, compute the version via `next-version.sh`
   (reusing the collision-retry), create the annotated tag with a `plan:<bug-id>` trailer, stamp
   `landed:<X.Y.Z>`, and `close` the bug. The tag step is invoked from the master-merge path
   (`tag-release.sh` via `gh-pr-merge`), never on the worktree branch (Phase 5 Step 3 wires this) — the
   "tags land on master merge commits, not worktree branches" rule holds.
5. Implement `with-gitbug-lock` — a bounded retry around any mutating `git bug` call (mirrors
   `tag-release.sh`), so concurrent same-bug writes succeed after retry.

### Checklist

- [x] `new` / `phase-add` / `phase-status` / `land` implemented over `git bug`, labels/comments/status only
- [x] `land` reuses `next-version.sh`; tag carries `plan:<bug-id>` trailer; `landed:` stamped; bug closed
- [x] `with-gitbug-lock` retry wrapper wraps all mutating calls
- [x] Verified by — `plan-bug.bats` (create→phase-add→status→land round trip on a fixture repo asserts the resulting label/comment/tag set)
- [x] `shellcheck` clean; `shfmt` applied; bats suite passes
- [x] `script-review` on the scripts; findings fixed

---

## Phase 3 — Projector (read path)

### Goal

Generate every human/tool-facing view from the git-bug graph: the per-plan phase-list markdown, the
index, and a ready/blocked report — idempotently.

### Interfaces

- **Consumes:** the Phase 0 filter query; `plan-labels.sh`; `git bug show <id> --format json`;
  `git tag` (for `landed:`/version columns).
- **Produces:** `.claude/scripts/plan-project.sh` with subcommands `plan <id>` (→ `plans/<slug>.md`),
  `index` (→ `plans/INDEX.md`), `ready <id>` (ready/blocked report) + bats (idempotency + ready-set).

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. `plan-project.sh plan <id>`: read the bug JSON (filtered to `kind:plan`), reconstruct nodes (from
   comment headers), edges (from `deps`), and status (from `phase/<slug>:*` labels); **topologically
   sort** the nodes; render `plans/<slug>.md` with a Phases-at-a-glance table and per-phase sections,
   deriving `[ ]/[x]/[~]/[!]` from status. Byte-stable output.
2. `plan-project.sh index`: over all `kind:plan` bugs, render `plans/INDEX.md` (slug, title, release,
   status, version/tag from `landed:` + tag) — replacing the hand-maintained table.
3. `plan-project.sh ready <id>`: compute and print the **ready set** ("a node is ready iff all its
   `deps` are `complete`") and the blocked set (with the blocking dep).
4. Add bats fixtures: **idempotency** (running `plan <id>` twice yields identical bytes) and
   **ready-set correctness** (a fixture DAG asserts exactly the expected ready/blocked partition).

### Checklist

- [x] `plan-project.sh plan/index/ready` implemented; reads only `kind:plan` bugs
- [x] Phase-list `.md` and `INDEX.md` render from the graph; version/tag columns derived (D7)
- [x] Verified by — `plan-project.bats`: idempotent projection (byte-stable) + ready-set partition fixture (`route-verify`-style)
- [x] `shellcheck` clean; `shfmt` applied; bats suite passes
- [x] `script-review` on the script; `markdown-review` on any generated-doc conventions; findings fixed

---

## Phase 4 — Migration importer & dual-run

### Goal

Import existing `plans/*.md` into plan-bugs, retro-label existing real bugs `kind:bug`, and prove the
round-trip before any cutover — additively (Emphasis B).

### Interfaces

- **Consumes:** `plans/*.md` (date-slug + retrofitted); `parse-plan-id.sh`; `plan-bug.sh`;
  `plan-project.sh`; `git bug bug` list; `/log-bug`.
- **Produces:** `.claude/scripts/plan-import.sh` (one-time, idempotent, `--dry-run`); a bug
  retro-labeler; a round-trip validation report + bats.

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. `plan-import.sh` walks each `plans/*.md`: parse the H1 title, the `> **Release:**` and `Landed:`
   headers, and each `## Phase N` section (goal/steps/checklist) into a plan-bug via `plan-bug.sh`
   (`kind:plan`, `slug:`, `release:`, `type:` inferred — `tooling` for 3.2–3.8, else `swift-macro`),
   one phase-comment per phase, and `phase/<slug>:<state>` from the checklist markers. Idempotent and
   `--dry-run`-able; **leaves the files in place**.
2. Retro-label every existing `kind`-less bug `kind:bug` (idempotent, `--dry-run` with a count); update
   `/log-bug` to stamp `kind:bug` on new issues (D3).
3. **Round-trip validation:** for each imported plan, run `plan-project.sh plan <id>` and semantically
   diff the projection against the original `plans/*.md` (structure, phases, statuses, release/landed);
   emit a report. This is the pre-cutover gate feeding Phase 5.
4. Add bats: importer on a fixture plan produces the expected bug; retro-labeler leaves every non-plan
   bug `kind:bug` and no plan-bug; round-trip diff is empty on a fixture.

### Checklist

- [x] `plan-import.sh` imports a plan file → plan-bug (idempotent, `--dry-run`, files untouched)
- [x] All existing real bugs retro-labelled `kind:bug`; `/log-bug` stamps `kind:bug` on new issues
- [x] Round-trip validation report produced for every imported plan (feeds the Phase 5 gate)
- [x] Verified by — `plan-import.bats`: importer fixture + retro-label invariant + empty round-trip diff
- [x] `shellcheck` clean; `shfmt` applied; bats suite passes
- [x] `script-review` on the scripts; `markdown-review` on the report format; findings fixed

---

## Phase 5 — Rewire tooling & cutover gate

### Goal

Behind an explicit, reversible cutover gate, switch the plan/phase tooling to read/write git-bug and
retire the file-based ledger — keeping the file projection as the rollback path (Emphasis B).

### Interfaces

- **Consumes:** Phase 2–4 scripts; the Phase 4 round-trip report; `parse-plan-id.sh`,
  `plan-index.sh`, `plan-log.sh`, `next-version.sh`/`tag-release.sh`/`plan-final-tag.sh`; the
  `phase-implement`/`phase-ledger`/`plan-implement`/`phase-review`/`plan-lifecycle`/`plan-archive`
  skills.
- **Produces:** rewired scripts + skills that source plan/phase state from git-bug; a retired
  `.claude/progress/*` convention; an explicit cutover gate documented in `plan-archive`.

### Prerequisites

Phase 4 checklist all `[x]` **and** the round-trip report clean for every plan (the cutover gate).

### Steps

1. **Cutover gate:** confirm the Phase 4 round-trip report is clean for every plan; if any plan fails,
   **HALT** — do not rewire. Record the gate decision in the ledger/`plan-archive`.
2. Rewire the read side: `plan-index.sh` and `plan-log.sh` delegate to `plan-project.sh` (INDEX and
   history become generated); `parse-plan-id.sh` resolves a slug to its plan-bug (keeping date-slug +
   deprecated-Dewey resolution).
3. Rewire the land side: `plan-final-tag.sh`/`tag-release.sh` read the `release:` **label** (falling
   back to the `> **Release:**` header only for not-yet-imported plans) and stamp `landed:` + the
   `plan:<bug-id>` trailer via `plan-bug.sh land`.
4. Rewire the phase/plan skills: `phase-implement` flips `phase/<slug>:<state>` labels (and reads
   ready-set) instead of editing checklist markers + the ledger; `phase-ledger`/`plan-implement` read
   completion from labels; `phase-review` verifies against the projected view; `plan-lifecycle` detects
   state from the bug. **Retire `.claude/progress/*`** (the bug is the durable cross-session record).
5. Keep the commit-subject grammar `Plan <label> · Phase <n> —` unchanged.
6. Reversibility: document how to fall back to the file path (files remain; flip the skills back) if a
   defect surfaces post-cutover.

### Checklist

- [x] Cutover gate passed (clean round-trip for every plan) or HALTed
- [x] `plan-index.sh`/`plan-log.sh`/`parse-plan-id.sh` delegate to the projector / resolve to bugs
- [x] Land-time versioning reads the `release:` label (header fallback for un-imported plans); `landed:` + tag trailer stamped
- [x] `phase-implement`/`phase-ledger`/`plan-implement`/`phase-review`/`plan-lifecycle` read/write git-bug; `.claude/progress/*` retired
- [x] Commit-subject grammar unchanged; reversibility path documented
- [x] Verified by — rewired-script bats + a `route-verify` fixture asserting the resolver/land routes select the git-bug path post-cutover and the header-fallback path for an un-imported plan
- [x] `shellcheck` clean; `shfmt` applied; all bats suites pass
- [x] `script-review` on changed scripts; `markdown-review` on changed skills; findings fixed

---

## Phase 6 — Concurrency acceptance

### Goal

Demonstrate the headline win: two AI sessions attached to one worktree each advance a different _ready_
phase with no lost update and no working-tree conflict — and document the refs-global rollback trade.

### Interfaces

- **Consumes:** `plan-bug.sh phase-status`, `plan-project.sh ready`, `with-gitbug-lock`.
- **Produces:** a concurrency acceptance harness (bats simulating two concurrent writers against a
  fixture plan-bug) + a documented note on the storage trade (D5).

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. Build a fixture plan-bug with two independent ready phases (no shared dependency).
2. Simulate two concurrent writers each flipping a _different_ phase to `complete` (parallel invocation
   through `with-gitbug-lock`); assert both status labels land, neither overwrites the other, and no
   working-tree file was touched by either writer.
3. Add a negative check: two writers flipping the _same_ phase resolve deterministically (last state is
   a valid lattice value; no corruption).
4. Document the refs-global rollback trade (D5) in the Phase 1 grammar reference
   (`gitbug-plan-grammar.md`) so the concurrency model is not mistaken for a branch-atomic-rollback
   model.

### Checklist

- [x] Fixture plan-bug with two independent ready phases
- [x] Verified by — concurrency bats: two writers on different ready phases → both land, no lost update, no working-tree write; same-phase contention resolves to a valid lattice value (no corruption)
- [x] Refs-global rollback trade documented (D5)
- [x] `shellcheck` clean; `shfmt` applied; bats suite passes
- [x] `script-review` + `markdown-review` on changes; findings fixed

---

## Phase 7 — Exports, Docs, CHANGELOG

### Goal

Finalise documentation, refresh the skill graph, dogfood `/context-review`, and record the CHANGELOG.

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. Update `CLAUDE.md`'s plan/phase model section: plans/phases are tracked in git-bug (`kind:plan`),
   `plans/*.md` + `INDEX.md` are generated projections, the `.claude/progress/*` ledger is retired.
   Keep the map lean (net minimal growth; a pointer to the grammar reference). Sweep `CLAUDE.md` (and
   `PROJECT.md`) for stale references to the retired `.claude/progress/*` ledger and to any rewired
   skill's old file-based behavior; remove or rewire each so nothing points at the retired convention.
2. Update `.claude/PROJECT.md` skill-configuration table for every rewired skill
   (`phase-implement`/`phase-ledger`/`plan-implement`/`phase-review`/`plan-lifecycle`/`plan-archive`/
   `log-bug`) and the new scripts.
3. Regenerate the skill dependency graph via `/skill-graph`.
4. Run `/context-review`; resolve all Must-fix items (CLAUDE.md stays a lean map; skill `description:`
   fields WHEN-only, third person, ≤ 500 chars).
5. Update the memory pointer ([[plan-tracking-git-bug-dag-evaluation]]) to "implemented".
6. Add a CHANGELOG entry per phase; update the Evolution progress table.

### Checklist

- [x] `CLAUDE.md` plan/phase model updated; map stays lean
- [x] Stale skill/ledger references removed from `CLAUDE.md` (and `PROJECT.md`) — no pointer left to the retired `.claude/progress/*` convention or a rewired skill's old file-based behavior
- [x] `.claude/PROJECT.md` reflects rewired skill roles + new scripts
- [x] `/skill-graph` regenerated; new nodes/edges present
- [x] `/context-review` run; all Must-fix items resolved
- [x] All new public symbols have doc comments — **N/A** (no Swift)
- [x] CLAUDE.md reference-document overview table needs no new row — **N/A** (the grammar reference lives under a skill's `references/`, not the root reference-doc set); confirm no root reference doc changed
- [x] New skills created (`skill-creator`) — **N/A** (rewires existing skills; adds scripts, not skills)
- [x] CHANGELOG entries verified for all prior phases and any missing entries backfilled; the CHANGELOG.md Evolution-series overall-progress table updated for this plan
- [x] `markdown-review` run on all changed markdown; findings fixed

---

## Phase 8 — Commit & Tag

### Goal

Create the release commit; the concrete `0.3.9` tag is computed at land from the declared release kind
(`patch`) on top of the current max tag `0.3.8` (Plan 3.2/3.8 land-time versioning).

### Prerequisites

Phase 7 checklist all `[x]`.

### Steps

1. `git status` — confirm the working tree is clean.
2. Stage any files not yet committed.
3. Commit with message:

   ```text
   Plan (git-bug CRDT DAG) · Phase 8 — Commit & Tag

   Track plans/phases as a git-bug-backed CRDT DAG of work-units: plan = a kind:plan
   bug, phase = a comment node with deps, status = a phase/<slug>:<state> label; human
   plans/*.md and INDEX.md become generated projections. Real bugs are retro-labelled
   kind:bug; migration is additive with a reversible cutover gate; multiple sessions on
   one worktree advance ready phases conflict-free. Reserves a type:swift-macro|tooling
   label (templating deferred). No Swift changes.

   Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>
   ```

4. The land-time tagger assigns the concrete version from the declared release kind (`patch`),
   producing `0.3.9` on top of `0.3.8`, tagged on the master merge commit (per `gh-pr-merge`).

### Checklist

- [x] Working tree clean
- [x] Commit created with correct message format
- [x] Release kind (`patch`) recorded; land-time tag computes to `0.3.9`
- [ ] `git describe --tags HEAD` == `0.3.9` after land — verified post-merge when the land-time tag is created on the master merge commit (Step 14, deferred to the orchestrating workflow)

---

## Open Questions

- **OQ1 — git-bug label-filter capability.** **Resolved (Phase 0 spike, git-bug v0.10.1).** Native
  filtering works: `git bug bug --label <label>` isolates exactly the labelled bugs (the spike bug was
  returned alone; a no-match label returned empty). The query-qualifier form `git bug bug label:<x>`
  does **not** work (`Error: unknown qualifier`). **Canonical filters:** (a) for list-style isolation,
  `git bug bug --label kind:plan` (native flag); (b) for the projector, which needs full comment/node
  bodies anyway, `git bug bug --format json | jq 'select(any(.labels[]?; . == "kind:plan"))'` over the
  flat `.labels` string array. Both key on the exact label string; use everywhere.
- **OQ2 — Plan-type templating (deferred, D8).** This plan reserves and stamps the
  `type:swift-macro|tooling` label but does **not** build the template machinery. A follow-up plan
  should add `references/plan-template-tooling.md` (formalising the Plan 3.3/3.4 tooling structure —
  script-review/markdown-review gates, provenance-as-git-bug, hard-dep Phase-0 gate) alongside the
  Swift `plan-template.md`, and rework `plan-create` to take an explicit **`--type swift-macro|tooling`
  (default `swift-macro`)** flag that stamps the `type:` label and selects the template. File as its
  own plan once this one lands.
- **OQ3 — Nested / cross-plan DAG (deferred, D2).** Edges are ID references, so a later plan can let a
  `dep` target a node in another plan-bug (program-wide graph) or let a phase contain sub-phase
  comments (nesting) without a rewrite. Out of scope here; revisit when two-level proves out.
- **OQ4 — CI / fresh-clone visibility.** `refs/bugs/*` ride the existing remote via lefthook, but a
  headless CI checkout may not fetch them by default. If plan views are needed in CI, add an explicit
  `refs/bugs/*` fetch refspec; deferred until a CI consumer exists.
