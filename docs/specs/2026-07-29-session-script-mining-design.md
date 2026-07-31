# Design — Self-Improving Discovery Optimization for AI Tooling

> **Status:** design (brainstorm output; partial delivery)
> **Date:** 2026-07-29
> **Author:** brainstorm session (slot3)
> **Release kind (proposed):** minor — new tooling surface, additive
>
> **Supersession (2026-07-31):** The **demand side** (executable INDEX, headers,
> prefer-approved, SDO) **shipped** as plan
> `2026-07-30-executable-discovery-optimization-index-and-surfacing` (`0.3.18`) and
> remains authoritative. The **supply side** (land-time mining, `do/*` backlog,
> session-mode `script-extract`, promotion plans) is **superseded** by
> [`2026-07-31-skill-improvement-design.md`](2026-07-31-skill-improvement-design.md)
> (product name **skill-improvement**, labels `skill-improvement/*`). Do not implement
> new `do/*` writers; map legacy terms via that spec’s supersession table.

---

## Problem

During ordinary work I repeatedly author **small ad-hoc terminal scripts** — inline
Bash-tool one-liners and short `.sh` files — and occasionally **one-off inline `Workflow`
scripts**. Many are the *same operation with trivial variation*, and because the harness
permits by exact command text, each variation triggers a **fresh permission prompt** even
though a near-identical command was already approved. Worse, I re-author things even when a
**stable, already-approved script or a named workflow already exists** — because I have no
regularized way to *discover* it.

### Motivating evidence (this very session)

| # | Command | Problem |
|---|---|---|
| 1 | `bash …/enforce-worktree-branch.sh --preflight --rebase` | invoked with stock `bash` (3.2) instead of `/opt/homebrew/bin/bash`; a *documented mandatory* command, yet re-prompted |
| 2 | `root=…; grep -n "…" enforce-worktree-branch.sh \| head -60` | throwaway diagnostic grep; unstable text → fresh prompt |
| 3 | `bash …/enforce-worktree-branch.sh --preflight --rebase` | identical to #1, re-run |
| 4 | `bash …/enforce-worktree-branch.sh --preflight` | same command, **one flag removed** → counted as new → fresh prompt |

Three defects: (a) **duplication + permission churn** (#1/#3/#4 are one command with flag
variation); (b) a **correctness bug** — `bash script.sh` forces stock Bash 3.2, violating
the repo's `#!/opt/homebrew/bin/bash` rule (invoke via shebang or `/opt/homebrew/bin/bash`);
and (c) a **discovery miss** — `enforce-worktree-branch.sh` is already a stable, approved
script, yet it re-prompted because nothing makes me prefer an approved, indexed invocation.

### Goal — a two-sided optimization

1. **Demand side — Discovery Optimization (DO):** a regularized way to *find and prefer
   already-approved scripts and workflows* before authoring anything new — the direct
   analog of **Skill Discovery Optimization**.
2. **Supply side — landing-time executable mining:** at each landing, mine the session log
   for ad-hoc scripts (and one-off workflows) I authored and collapse near-duplicates into
   **stable, parameterized, indexed, approved** executables.
3. **Self-improvement — element-level DO re-audit:** at each landing, DO-audit the
   skills/scripts/workflows *that landed in that plan* and file `*-do-review` bugs for any
   below the DO bar, so the tooling files discovery-optimization work against **itself** and
   drives toward a fixpoint. Generalizes DO across all three element kinds — **Skill /
   Script / Workflow DO** — reusing `skill-review` / `script-review` / `workflow-review`.

These close a self-improving loop: better discovery → fewer new ad-hocs; the ones that
still appear get mined → promoted + indexed + approved → improving discovery; and every
landed element is DO-audited so weak descriptions file work against themselves. **A mined
command that duplicates an already-indexed executable is a discovery miss** — the
highest-value usage signal, because it means DO failed rather than that a new executable is
needed. The `*-do-review` bugs are the corresponding element-quality signal.

### A self-improving loop across four cadences

The work is split so no code is promoted outside the normal gated, tested plan flow, and so
the tooling continuously files discovery-optimization work **against itself** until it
reaches a fixpoint:

| Cadence | What runs | Mutates code? |
|---|---|---|
| **Continuous** | DO surfacing — the generated `INDEX.md` + the prefer-approved rule are loaded every session. | no |
| **Per landing (any plan)** | Review the session log → file git-bug `script-candidate` / `workflow-candidate` bugs, tagging discovery misses. **Detect + queue only.** | no |
| **Per landing — DO re-audit of the landed delta** | For the skills/scripts/workflows **that landed in this plan** (the plan's diff — *all the things that landed*, not the whole corpus), fan the matching reviewer's SDO dimension (`skill-review` / `script-review` / `workflow-review`) and file a `do/review` + `do/{skill,script,workflow}` bug for each landed element whose discoverability is below bar. **Files bugs only.** | no |
| **Periodic (backlog-driven)** | **One unified engine:** a tested plan (`plan-create → plan-implement`, from a recurring template) drains the *whole* `do/*` backlog — both `do/candidate` and `do/review` bugs — promoting new ad-hocs **and** improving the DO of existing elements. Full testing + coverage. | yes, via a plan |

The loop closes: a periodic plan lands improved/new tooling → its landed delta is DO-audited
→ any weak element files a `*-do-review` bug → the next periodic plan drains it → lands →
re-audits its own delta → … until nothing lands below bar.

**Termination / idempotency (mandatory).** Because the re-audit scans only the *landed
delta*, already-settled elements are never re-scanned. On top of that: (a) file only when an
element is genuinely below the DO bar; (b) never file if an open `*-do-review` bug already
exists for that element; (c) stamp a per-element "last DO-audited at <version>" marker so a
just-improved element isn't re-flagged. Delta-scoping does most of this for free; (b)/(c)
guard the residual.

The landing sweeps never mutate code; they accumulate a reviewed backlog. All transforms
happen only inside a tested plan.

---

## Why this doesn't exist for free today

**Skill Discovery Optimization works** because every skill carries a WHEN-only
`description:`, the harness **auto-surfaces all skill descriptions** each session, and
`skill-creator`/`skill-review` optimize them. Scripts and workflows have **no indexed
description convention, no catalog, and nothing that surfaces them** — I cannot prefer what
I cannot see. DO must supply all three: a header convention, a generated index, and session
surfacing.

### Relationship to existing machinery

- **`script-extract`** — pulls deterministic step-flows out of **skill prose** into
  `scripts/`. → gains a second *session-mode* front-end fed by the landing-time review.
- **`script-review`** — audits bash scripts under `.claude/skills/*/scripts/`. → gains an
  **SDO/discoverability dimension** (mirror of `skill-review`'s SDO check).
- **`fewer-permission-prompts`** (built-in) — adds allow-list entries from transcripts but
  does not abstract, dedupe, or index.
- **`land-branch` / `gh-pr-merge`** — the landing skills that will host the sweep step.

---

## Locked decisions (from brainstorm Q&A)

### git-bug tag family

All bugs this system files share a dedicated `do/` namespace — one greppable family,
distinct from ordinary defect bugs and the `plan`-tracking labels — so the periodic plan's
intake is exactly "all open bugs labeled `do/*`". Labels are **composable across two
orthogonal axes** (each bug carries one **signal** + one **element**), plus an optional
orthogonal flag:

| Axis | Labels |
|---|---|
| **Signal** | `do/candidate` (new executable to promote) · `do/review` (existing element below the DO bar) |
| **Element** | `do/script` · `do/workflow` · `do/skill` |
| **Flag (optional)** | `do/discovery-miss` (co-applied to a `do/candidate` that duplicates an existing INDEX entry) |

So a mined ad-hoc script → `do/candidate` + `do/script` (+ `do/discovery-miss` if it
duplicated an indexed one); a below-bar landed skill → `do/review` + `do/skill`. Filtering
by either axis is a single-label query (`do/review` = every element-quality bug;
`do/script` = everything script-related). *(Exact strings pending alignment with `master`'s
existing git-bug label convention, confirmed in the plan.)*

Elsewhere this spec uses readable shorthand — "candidate" bugs (`do/candidate` + an
element) and "do-review" bugs (`do/review` + an element); all map to the composable labels
above. Backlog intake is always the single query `do/*`.

### Demand side — Discovery Optimization

| Dimension | Decision |
|---|---|
| **Discovery surface** | A generator **auto-builds `.claude/scripts/INDEX.md`** from per-executable headers; a **SessionStart hook (or CLAUDE.md pointer) surfaces it**; a **CLAUDE.md "consult-before-authoring, prefer-approved" rule** makes it habit. Judgment stays with me — mirrors how skills / `MEMORY.md` load. |
| **Scope** | **Unified executable index** covering both `.claude/scripts/*.sh` and `.claude/workflows/*.js`, with a `kind` column. Workflows already carry `meta.name`/`meta.description`/`meta.whenToUse`; the index harvests those. |
| **Header convention** | Each script carries a standard block (`# when:` / `# usage:` / `# approved:`), the script analog of a skill `description:`; workflows reuse their `meta`. The index is *generated from* these — never hand-maintained. |
| **Ranking** | Index marks/orders **approved-first**, so the prefer-approved discipline has something to sort on. |
| **SDO audit** | `script-review` gains a discoverability dimension: does each executable have crisp WHEN triggers in its header? (mirror of `skill-review` SDO.) |

### Supply side — landing-time mining

| Dimension | Decision |
|---|---|
| **Detector** | **Landing-time session-log review is the sole detector.** No `PostToolUse` hook, no `.ndjson`. At each landing the sweep reviews every session transcript touched since the last sweep. Zero per-Bash-call overhead; one queue tier. |
| **Source** | Both — the session **transcript** command stream **and** a filesystem sweep for orphaned `.sh` files, merged. Workflows: one-off inline `Workflow` scripts in the transcript. |
| **Candidate kinds** | Bugs are labeled from the composable `do/` family (see *git-bug tag family* above): a mined ad-hoc script → `do/candidate` + `do/script` (+ `do/discovery-miss` if it duplicates an indexed one); a one-off/undiscovered workflow → `do/candidate` + `do/workflow`; a below-bar landed element → `do/review` + `do/{skill,script,workflow}`. |
| **DO re-audit (self-improvement)** | At each landing, for the skills/scripts/workflows **in that plan's diff**, fan the matching reviewer's SDO dimension and file a `do/review` + `do/{element}` bug per below-bar element. Delta-scoped (never the whole corpus) + open-bug dedup + a per-element "last DO-audited at `<version>`" marker guarantee termination. Files bugs only. |
| **Discovery-miss tagging** | During the review, each mined command/workflow is diffed against `INDEX.md`; a match is tagged a **discovery miss** on the bug (DO-failure signal, not a new-executable request). |
| **Queue** | git-bug bugs, written only by the landing sweep under a single `flock` (repo-wide, ref-synced). Avoids git-bug's known read-path deadlock under multi-worktree contention. |
| **Landing sweep cadence** | **Plan-land + manual** — runs inside `land-branch`/`gh-pr-merge` (a natural low-frequency batch boundary where the queue is already synced) and can be invoked on demand. **Files candidates only — never mutates code.** |
| **Promotion cadence** | **Periodic, backlog-driven, one unified engine** — a **plan** (authored via `plan-create` from a recurring template) drains the *whole* `do/*` backlog (`do/candidate` + `do/review`). It both promotes new ad-hocs **and** improves the DO of existing elements. Each instance runs the full `plan-create → plan-implement` gates with **full testing and coverage**. This is the only place code is written/promoted/improved. |
| **Destination** | **Route by ownership** — cross-cutting → shared `.claude/scripts/`; clearly skill-owned → that skill's `scripts/`. The promotion plan decides per-cluster and justifies it. |
| **Transform shape** | **Extend `script-extract`** with a *session-mode* front-end (invoked from within the promotion plan). Prose-mode vs session-mode stay separate front-ends converging only on the shared tail: *write parameterized script → route → hand to `script-review`*. Prose-mode untouched. |
| **Closing actions (in the promotion plan)** | (1) add stable path to the allow-list; (2) enforce bash5 shebang/invocation; (3) emit callsite notes (replaced session callsites → new path); (4) **regenerate `INDEX.md`**; (5) close resolved candidate bugs with a link to the promoted executable. |
| **Recurring plan template** | The promotion plan has a reusable template (like the tooling-meta-plan template) so every instance shares the same tested phase structure: intake backlog → cluster → session-mode extract → test (bats + `route-verify` fixtures) → allow-list + INDEX regen → close bugs. |

---

## Architecture

### Demand side (DO) — makes approved executables discoverable

```text
┌ HEADERS ─────────────────┐   ┌ GENERATE ────────────────┐   ┌ SURFACE ─────────────┐   ┌ PREFER ────────────────────┐
│ each .sh: # when/usage/   │ → │ build-executable-index.sh │ → │ SessionStart hook /   │ → │ CLAUDE.md rule: consult     │
│ approved                  │   │ harvests headers + wf meta│   │ CLAUDE.md pointer     │   │ INDEX before authoring;     │
│ each .js: meta{...}       │   │ → .claude/scripts/INDEX.md│   │ loads INDEX (like       │   │ prefer an approved match;   │
│                           │   │ (kind, approved-first)    │   │ MEMORY.md)              │   │ author new only if none fit │
└───────────────────────────┘   └───────────────────────────┘   └───────────────────────┘   └─────────────────────────────┘
```

### Supply side (mining) — landing files candidates; a periodic plan promotes them

```text
┌ PER LANDING (land-branch / gh-pr-merge) — DETECT + QUEUE ONLY, no code change ──────────────────┐
│  1. REVIEW    ── scan session transcripts since last sweep + fs sweep for stray .sh              │
│                 → mine ad-hoc scripts, one-liners, one-off inline workflows                      │
│  2. TAG       ── diff each against INDEX.md → mark discovery misses                              │
│  3. FILE      ── under one flock, write `script-candidate` / `workflow-candidate` bugs           │
│  4. DO-AUDIT  ── for skills/scripts/workflows IN THIS PLAN'S DIFF (all the things that landed):  │
│                 fan skill-review / script-review / workflow-review SDO dimension →               │
│                 file `*-do-review` bug per below-bar element (delta-scoped, dedup, marker)       │
└──────────────────────────────────────────────┬──────────────────────────────────────────────────┘
                                                │  unified backlog accumulates (repo-wide)
                                                ▼
┌ PERIODIC PLAN — ONE UNIFIED ENGINE (plan-create → plan-implement, recurring template) ──────────┐
│  P1 INTAKE   ── read ALL open do/* bugs (do/candidate + do/review)                               │
│  P2 CLUSTER  ── group near-dups (#1/#3/#4 → one), cross-ref transcripts/fs                       │
│  P3 WORK     ── script-extract session-mode (promote ad-hocs) AND improve below-bar element DO   │
│  P4 TEST     ── bats (generator + sweep) + route-verify fixtures (decision fns) + coverage       │
│  P5 CLOSE    ── allow-list · bash5 enforce · callsite notes · regenerate INDEX · close bugs      │
│                                                                                                   │
│  gated by skill/script/workflow-review (SDO), code-review, and the standard land flow            │
└──────────────────────────────────────────────┬──────────────────────────────────────────────────┘
                                                │  this plan's own landed delta is DO-audited (step 4)
                                                └──────────────────► loops back until nothing lands below bar
```

### Components

1. **Executable header convention + `build-executable-index.sh`** — generates the unified
   `INDEX.md` from `.sh` headers and workflow `meta`; marks approval; approved-first.
   Idempotent; re-run on add/approve. Fails on a headerless script (forces a header).
2. **SessionStart surfacing** — hook (or CLAUDE.md pointer) loads `INDEX.md` so approved
   executables are visible before I author anything.
3. **CLAUDE.md prefer-approved rule** — consult INDEX before authoring; prefer an approved
   match; author new only if nothing fits.
4. **Landing-time review (in `land-branch`/`gh-pr-merge`)** — scan transcripts since the
   last sweep + fs sweep; mine script + workflow candidates; tag discovery misses vs INDEX;
   file git-bug candidates under one `flock`. **No code mutation.**
5. **Landing-time DO re-audit (in `land-branch`/`gh-pr-merge`)** — for the
   skills/scripts/workflows in the plan's diff, fan the matching reviewer's SDO dimension and
   file `*-do-review` bugs for below-bar elements; delta-scoped + dedup + per-element
   "last DO-audited at `<version>`" marker for termination. **No code mutation.**
6. **Recurring promotion-plan template** — a `plan-create` template whose phases are
   intake (whole backlog) → cluster → work (promote + DO-improve) → test → close; every
   periodic plan is instantiated from it so coverage and gates are uniform.
7. **`script-extract` session-mode** (invoked inside the periodic plan) — cluster
   candidates + cross-ref, collapse near-dups into one parameterized bash-5 script **with a
   compliant header**, route by ownership, hand to `script-review`.
8. **`script-review` SDO dimension** — audit each executable header for crisp WHEN triggers.
   (Mirrors `skill-review`'s existing SDO check; `workflow-review` gains the same if it does
   not already assess `meta`/`whenToUse` quality.)
9. **Close the loop (periodic-plan final phase)** — allow-list add, bash5 enforcement,
   callsite notes, **regenerate INDEX**, close resolved candidate + `*-do-review` bugs with a
   link.

---

## Plan scope

This design yields a **bootstrap plan** now; the **periodic promotion plans** recur
afterward, instantiated from the template the bootstrap ships.

**Bootstrap plan (create next) delivers, all with tests + coverage:**

1. **DO surface** — executable header convention; `build-executable-index.sh` (generates
   the unified `INDEX.md`, approved-first, fails on a headerless script); SessionStart
   surfacing; CLAUDE.md prefer-approved rule.
2. **Landing sweep** — the detect+queue step wired into `land-branch`/`gh-pr-merge`
   (transcript+fs review → tag misses → file git-bug candidates under one `flock`; no code
   mutation).
3. **Landing DO re-audit** — the delta-scoped element-level audit wired into the same land
   flow (fan the reviewers' SDO dimension over the plan's diff → file `*-do-review` bugs;
   termination guard).
4. **`script-extract` session-mode** — the second front-end onto the shared
   write/route/`script-review` tail.
5. **SDO audit dimensions** — add the `script-review` header dimension; add the
   `workflow-review` `meta`/`whenToUse` dimension if absent (`skill-review` already has SDO).
6. **Recurring promotion-plan template** — intake (whole backlog) → cluster → work
   (promote + DO-improve) → test → close.
7. **Dogfood pass** — run one real promotion over candidates mined from recent sessions,
   including this session's `enforce-worktree-branch.sh` re-prompts (#1/#3/#4), and seed the
   INDEX with the results. Proves the loop end-to-end.

Testing expectations: bats for the generator and the sweep; `route-verify`-style fixtures
for every decision function (sweep candidate/miss classification, session-mode clustering,
ownership routing); zero-warnings; `script-review` green.

---

## Out of scope

- Any continuous / `PostToolUse` detection (rejected — landing-time review is the sole
  detector).
- Automated `Stop`/`SessionEnd` sweeping (deferred; plan-land + manual only).
- **Inline promotion at landing** (rejected — promotion happens only inside a tested,
  periodically-created plan; the landing sweep files candidates and stops).
- Automatic creation of the periodic promotion plan (v1: the backlog is surfaced and a
  human/`plan-create` starts the plan; auto-authoring the plan is a later refinement).
- Changes to prose-mode `script-extract` behavior.
- Auto-rewriting historical skills to reference promoted executables (callsite notes are
  advisory).
- A `find-script` CLI (rejected in favor of a surfaced INDEX + prose rule; revisit if the
  habit doesn't take).
- Auto-promoting a `workflow-candidate` into a named workflow — v1 files the bug and
  surfaces the miss; turning it into a `.claude/workflows/*.js` is a human/`workflow-create`
  step (workflow authoring is higher-judgment than script extraction).

---

## Acceptance criteria (draft — to be sharpened in the plan)

### DO (demand side)

1. `build-executable-index.sh` emits `INDEX.md` listing every `.claude/scripts/*.sh` and
   `.claude/workflows/*.js` with `kind`, WHEN summary, path, and approval status,
   approved-first. A headerless script makes the generator fail. *(bats.)*
2. A script missing its `# when:`/`# usage:` header fails the `script-review` SDO dimension.
3. `INDEX.md` is surfaced at session start (hook fires, or the CLAUDE.md pointer resolves).

### Landing sweep (detect + queue)

1. Given a transcript with exact-duplicate commands (#1/#3), the sweep dedups them to one
   `script-candidate` bug; a flag-variant (#4) files a *separate* bug (near-dup clustering
   is the promotion plan's job, not the sweep's). *(fixture over the sweep's decision
   function.)*
2. A command matching an existing `INDEX.md` entry is tagged a **discovery miss** on its
   bug. *(fixture.)*
3. A one-off inline `Workflow` script in the transcript files a `workflow-candidate` bug; an
   invocation of an already-named workflow does not. *(fixture.)*
4. All git-bug candidate writes occur under a single `flock`. *(bats over the sweep.)*
5. The sweep never writes outside git-bug (no `.claude/scripts/`, `.claude/skills/`, or
   allow-list changes at landing). *(bats asserts a clean tree apart from git-bug refs.)*

### Landing DO re-audit (self-improvement)

8a. Given a plan diff that adds a skill/script/workflow with a weak (below-bar) description/
    header/meta, the re-audit files exactly one matching `*-do-review` bug; a diff adding a
    well-described element files none. *(fixture over the audit's decision function.)*
8b. The re-audit only inspects elements in the plan's diff — an unchanged below-bar element
    elsewhere in the corpus is **not** filed. *(fixture.)*
8c. A second run over the same landing files nothing new when an open `*-do-review` bug or a
    current "last DO-audited" marker already exists for the element (termination). *(bats.)*

### Promotion plan (transform + test + close)

1. Given ≥2 near-duplicate candidate bugs differing only by flags, session-mode emits
   **one** parameterized bash-5 script with a compliant header, routed to the correct home,
   and `script-review` (incl. SDO dimension) passes it.
2. The promoted script's path appears in the allow-list; a subsequent invocation does not
    re-prompt; `INDEX.md` now lists it approved; the source candidate bugs are closed with a
    link.
3. No promoted script or generated caller uses `bash script.sh`; all use the shebang or
    `/opt/homebrew/bin/bash`.

---

## Open questions for the plan phase

- Exact allow-list file (`settings.json` vs `settings.local.json`) and cross-worktree merge
  discipline.
- How the sweep determines "session transcripts since the last sweep" (timestamp marker vs
  a `last-swept` ref) and where that marker lives.
- Whether the mining decision function is a shared `.claude/scripts/` helper so both the
  sweep and `route-verify` fixtures use it.
- git-bug candidate schema (one bug per cluster vs one per command).
- Whether SessionStart surfacing loads the full INDEX or only the approved slice (token
  budget vs completeness).
- The concrete **DO bar** each reviewer's SDO dimension applies (what counts as
  "below bar" — so the re-audit files real gaps, not stylistic nits).
- Where the per-element "last DO-audited at `<version>`" marker lives (a git-bug
  field, an index column, or a sidecar) and how the re-audit reads the plan's diff to scope
  itself.
- Whether `workflow-review` already has an SDO dimension or one must be added.
