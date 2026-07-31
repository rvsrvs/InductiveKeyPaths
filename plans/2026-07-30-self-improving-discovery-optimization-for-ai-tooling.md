# Self-Improving Discovery Optimization for AI Tooling

> **Release:** patch
> **Landed:** _assigned at land_
> **Design:** `docs/specs/2026-07-29-session-script-mining-design.md`
> **Kind:** tooling/meta — Discovery Optimization (DO) bootstrap; no library API

---

## Overview

Agents repeatedly author **ad-hoc terminal one-liners** and short scripts (and occasionally
one-off workflows) even when a **stable, already-approved executable** already exists — because
scripts and workflows lack the discovery surface skills already have (WHEN-only descriptions
auto-surfaced each session). Permission prompts also churn: near-identical commands re-prompt
because nothing indexes approved paths.

This plan bootstraps **Discovery Optimization (DO)** for executables:

1. **Demand side (DO surface)** — a header convention, a generated unified
   `.claude/scripts/INDEX.md`, session surfacing of an **approved slice** plus a pointer to the
   full INDEX, and a CLAUDE/AGENTS **consult-before-authoring, prefer-approved** rule.
2. **Supply side (detect + queue only)** — at each plan land, a **landing sweep** mines session
   transcripts (and orphaned `.sh` files) and files git-bug candidates under the composable
   `do/*` label family; a **DO re-audit** scores only the **plan's landed diff** and files
   `do/review` bugs for below-bar discoverability. **Neither path mutates product code.**
3. **SDO dimensions** — `script-review` gains a header discoverability check; `workflow-review`
   requires crisp `meta.description` and **`meta.whenToUse`**.

**DO** means **Discovery Optimization** throughout this plan (not domain object / DevOps).

This is a **tooling/meta plan**: `.claude/` scripts, skills, hooks, workflows' `meta`, markdown
law (`CLAUDE.md` / `AGENTS.md`), and tests. **No Swift library sources, no `Package.swift`.**

Per interview scope, this bootstrap **does not** promote candidates, run periodic promotion
plans, ship a promotion-plan template, dogfood a promote pass, or add `script-extract`
session-mode. Those remain follow-on work after the DO surface and queue exist.

### Delivered vs. deferred

| | Current state | This plan's end state |
|---|---|---|
| Executable discovery | Skills only (WHEN `description:`); scripts/workflows unindexed | Generated `.claude/scripts/INDEX.md` (scripts + workflows), approved-first |
| Session surfacing | Skill descriptions only | Approved-slice INDEX + path to full INDEX; prefer-approved rule |
| Land path | Push → PR → review → STOP / post-merge tag | **+** landing sweep (file `do/candidate` bugs) **+** DO re-audit (file `do/review` bugs); no code promote |
| git-bug DO backlog | No `do/*` namespace | Composable `do/*` labels + flocked filing helpers |
| `script-review` | Shell quality, no header SDO | + discoverability dimension on `# when:` / `# usage:` / `# approved:` |
| `workflow-review` | `meta` presence only | + WHEN quality; **require `meta.whenToUse`** |
| Promotion / session-mode extract / periodic plans | Absent | **Deferred** (explicit non-goals) |

### Unchanged behaviors

- Public Swift API and `Package.swift` dependencies.
- Prose-mode `script-extract` behavior.
- Core land spine (push, PR, review, STOP, post-merge tag/index-fill) — sweep and re-audit are
  **additive** steps that only write git-bug (and DO sidecars), never promote scripts.
- Feature branches never stage `plans/INDEX.md` (master-only land fill).
- Scripting-language policy (brew bash 5; JS harness-only; no Python/Perl).
- Existing flocked git-bug store access (`with_store_lock` / `lib/gitbug-store-lock.sh`).

---

## Non-Goals

- **Autopromote** or any inline promotion of candidates at land.
- **Periodic promotion plans**, a recurring promotion-plan template, or a dogfood promote pass.
- **`script-extract` session-mode** (promotion front-end).
- Continuous / `PostToolUse` mining; `Stop`/`SessionEnd` auto-sweep (land + manual only).
- Automatic creation of future promotion plans.
- A `find-script` CLI (INDEX + prefer-approved rule only).
- Auto-promoting a workflow candidate into `.claude/workflows/*.js`.
- Changes to prose-mode `script-extract`.
- Auto-rewriting historical skills to reference promoted paths.
- Any Swift library or `Package.swift` change.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Landing sweep files noisy / false `do/candidate` bugs | Med | Shared classify helper + `route-verify` fixtures; exact-dup clustering only; near-dup left for a future promote plan; candidates are bugs only (no code mutation) |
| git-bug read-path deadlock under multi-worktree | Med | All candidate/review writes under the existing store flock; bats assert single-flock usage |
| Existing workflows lack `meta.whenToUse` → generator or review thrash | Med | Phase 5 adds minimal WHEN text to every in-tree workflow in the same change that requires the field; generator harvests `whenToUse` with a clear fail message |
| INDEX token bloat at session start | Low | SessionStart surfaces **approved slice** only + path to full INDEX (D5) |
| Phase stalls mid-plan | Low | Each phase is independently useful; Phase 1 alone ships the DO surface MVP |

---

## Global Constraints

- **No Swift or `Package.swift` changes.**
- All scripts: `#!/opt/homebrew/bin/bash`; no raw-tool `mapfile`/`readarray`; guard non-empty lists before mutating expansions.
- Mechanism in scripts; judgment in agents; decision functions get `route-verify` fixtures.
- New/changed scripts: `shellcheck` + `shfmt -d -i 4 -ci` + `bats` + `script-review`.
- Changed skills: `skill-review`; changed workflows: `node --check` + `workflow-review`.
- `CLAUDE.md` / `AGENTS.md` stay in sync (`check-agents-claude-sync.sh`).
- Never push `master`; never merge; land ends at merge-ready PR.
- Feature branches never stage `plans/INDEX.md`.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 1 | DO surface | Header convention, `build-executable-index.sh`, `.claude/scripts/INDEX.md`, CLAUDE/AGENTS approved-slice + prefer-approved rule (SessionStart optional) |
| 2 | `do/*` labels | Composable label family + flocked filing helpers |
| 3 | Landing sweep | Detect + queue only; classify helper; bats + route-verify; wire into land skills |
| 4 | Landing DO re-audit | Plan-diff SDO audit; termination markers; wire into land skills |
| 5 | SDO dimensions | `script-review` headers; `workflow-review` + required `meta.whenToUse` on all workflows |
| 6 | Exports, Docs, CHANGELOG | Design status, skill map, CHANGELOG tooling note |
| 7 | Commit & Tag | Land-time **patch** tag |

---

## Decision Log

> **Architectural notes:** the Decision Log (D1–D7) and the design spec
> (`docs/specs/2026-07-29-session-script-mining-design.md`) stand in for a separate
> “Architectural Notes” section — demand-side INDEX/surface + supply-side land-only queue,
> with promotion deliberately deferred.

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Landing-time sole detector | Continuous hooks cost overhead and dual queues | PostToolUse; SessionEnd; land-only | **Land + manual** only |
| D2 | Unified generated INDEX | Scripts and workflows both need discovery | Separate indexes; hand-maintained catalog | **One** `.claude/scripts/INDEX.md` from headers + workflow `meta` |
| D3 | Composable `do/*` labels | Need greppable backlog orthogonal to plan bugs | Flat `script-candidate` names only | Signal × element × optional `do/discovery-miss` |
| D4 | Land files bugs only | Interview: no autopromote / no periodic plans | Promote at land; ship promote template now | **Queue only** in this plan |
| D5 | SessionStart approved slice | Token budget vs completeness | Full INDEX always; approved only | **Approved slice + path** to full INDEX |
| D6 | Sidecars + shared classify + repo allow-list | Open design questions | git-bug markers only; inline classify; local-only allow | Sidecars under `.claude/scripts/`; shared helper + fixtures; shared paths in `.claude/settings.json` |
| D7 | Require workflow `meta.whenToUse` | Workflow SDO needs WHEN triggers | description-only harvest | **Require `whenToUse`** (interview B3) |

### D1 — Landing-time sole detector

Mining runs only at plan-land (and on manual invoke). No per-Bash-call overhead, one queue
tier, natural batch boundary where the git-bug store is already in play.

### D2 — Unified generated INDEX

`build-executable-index.sh` harvests script headers and workflow `meta` into one approved-first
table with a `kind` column. Hand-editing INDEX is forbidden; headerless scripts fail the
generator.

### D3 — Composable `do/*` labels

| Axis | Labels |
|---|---|
| Signal | `do/candidate` · `do/review` |
| Element | `do/script` · `do/workflow` · `do/skill` |
| Flag (optional) | `do/discovery-miss` |

Backlog intake for a future promote plan is the single query `do/*`. Exact strings must align
with any existing `master` label conventions when wiring `plan-labels` / filing helpers.

### D4 — Land files bugs only

This bootstrap never promotes, allow-lists a new path as a “promoted executable,” or closes the
self-improving loop via a periodic plan. It only makes discovery work and accumulates a reviewed
backlog.

### D5 — SessionStart approved slice

Surface approved rows (small) plus an explicit path to the full INDEX for completeness when
needed — mirrors MEMORY.md-style loading without dumping the whole catalog every session.

### D6 — Sidecars, shared classify, repo allow-list

- **Last-sweep marker:** `.claude/scripts/.last-executable-sweep` (timestamp + git rev).
- **Last DO-audited map:** sidecar or INDEX footer path → version (implementation chooses one;
  re-audit must be termination-safe).
- **Classify helper:** e.g. `.claude/scripts/lib/executable-mine-classify.sh` shared by sweep and
  `route-verify` fixtures.
- **Allow-list:** document that **shared** approved invocations belong in repo
  `.claude/settings.json`; `settings.local.json` stays personal. This plan does not run a
  promote pass; the rule is recorded for future promote plans.

### D7 — Require `meta.whenToUse`

Every `.claude/workflows/*.js` must declare `whenToUse` (WHEN-only, crisp triggers). Phase 5
adds the field to existing workflows with minimal correct WHEN text in the same change that
starts enforcing it.

---

## Phase 1 — DO surface

### Goal

Ship the demand-side Discovery Optimization surface: headers, generator, INDEX, session
surfacing, prefer-approved rule.

### Interfaces

- **Consumes:** existing `.claude/scripts/*.sh`, `.claude/workflows/*.js` `meta` fields.
- **Produces:** header convention doc; `build-executable-index.sh`; `.claude/scripts/INDEX.md`
  (generated); SessionStart hook **or** CLAUDE/AGENTS pointer loading the approved slice;
  prefer-approved rule text.

### Prerequisites

Working tree ready for tooling work on the assigned worktree branch; design doc present.

### Steps

1. Document the script header block (required keys):

   ```bash
   # when: <WHEN-only trigger summary>
   # usage: <invocation sketch>
   # approved: true|false
   ```

2. Implement `build-executable-index.sh` that:
   - Scans `.claude/scripts/**/*.sh` (define include roots: top-level shared scripts; skill-owned
     scripts under `.claude/skills/*/scripts/` if the design's "unified executable index" requires
     them — prefer **all** bash mechanism scripts the agent is expected to rediscover) and
     `.claude/workflows/*.js`.
   - Emits `.claude/scripts/INDEX.md` with columns at least: `kind`, WHEN summary, path,
     approval; **approved-first** sort.
   - **Fails non-zero** if a scanned script lacks required headers (after a short bootstrap
     grace path: either backfill headers for existing shared scripts in this phase, or list an
     explicit allow-fail set that shrinks to empty by phase end — prefer **backfill headers** for
     all scanned scripts so the generator is fail-closed).

3. Wire SessionStart (hook if available) **or** a mandatory CLAUDE.md / AGENTS.md pointer so each
   session loads the **approved slice** of INDEX and the path to the full file.

4. Add the prefer-approved rule: consult INDEX before authoring a new one-liner/script; prefer an
   approved match; author new only if nothing fits; invoke via shebang or
   `/opt/homebrew/bin/bash` (never bare `bash script.sh`).

5. Add bats for the generator: happy path; headerless fail; approved-first ordering; workflow
   rows present.
6. Prefer **CLAUDE.md / AGENTS.md pointer** for approved-slice surfacing in v1 (no
   `SessionStart` hook is registered today). A SessionStart hook may be added only if the
   harness supports it and the pointer alone proves insufficient — do not block Phase 1 on a
   hook.

### Checklist

- [ ] Header convention documented and applied to scanned scripts
- [ ] `build-executable-index.sh` generates `.claude/scripts/INDEX.md` (approved-first)
- [ ] Headerless script makes the generator fail
- [ ] CLAUDE/AGENTS (or SessionStart if added) loads approved slice + full INDEX path
- [ ] Prefer-approved rule present in CLAUDE.md and AGENTS.md (synced)
- [ ] Verified by — bats for generator cases above
- [ ] `shellcheck` + `shfmt -d -i 4 -ci` clean on new/changed scripts
- [ ] `script-review` run on new scripts; findings fixed
- [ ] `markdown-review` on CLAUDE.md / AGENTS.md / header-convention docs; findings fixed
- [ ] `check-agents-claude-sync.sh` green if both law files changed

---

## Phase 2 — `do/*` label family + filing helpers

### Goal

Introduce the composable `do/*` git-bug label vocabulary and flocked helpers to file/query
candidates and review bugs without deadlocking the store.

### Interfaces

- **Consumes:** existing `with_store_lock` / `lib/gitbug-store-lock.sh`, `log-bug` / git-bug
  label conventions.
- **Produces:** reserved `do/*` labels; a small filing helper (script) that creates a bug with
  signal + element (+ optional discovery-miss) under one flock.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Define and document labels (D3); align strings with live store conventions.
2. Implement a flocked helper, e.g. `.claude/scripts/do-bug-file.sh`, that accepts signal,
   element, title/body, optional discovery-miss flag, and files exactly one bug.
3. Document query shape: open backlog = all open bugs labeled `do/*`.
4. Bats: helper runs under flock; labels applied; missing axis rejected.

### Checklist

- [ ] `do/candidate`, `do/review`, `do/script`, `do/workflow`, `do/skill`, `do/discovery-miss` defined
- [ ] Flocked filing helper shipped
- [ ] Verified by — bats for label application and flock usage
- [ ] `shellcheck` + `shfmt` clean; `script-review` green

---

## Phase 3 — Landing sweep (detect + queue only)

### Goal

At land (and on manual invoke), mine session transcripts since last sweep plus orphaned `.sh`
files; classify; file `do/candidate` bugs; never mutate the code tree.

### Interfaces

- **Consumes:** Phase 1 INDEX; Phase 2 filing helper; Claude Code session transcripts under
  `~/.claude/projects/<encoded-project-path>/*.jsonl` (project path with non-alphanumerics
  replaced by `-`; honor `CLAUDE_CONFIG_DIR` if set).
- **Produces:** shared classify helper; sweep driver script; last-sweep sidecar; wiring in
  `land-branch` and/or `gh-pr-merge` (and manual entrypoint); documented supported transcript
  roots and a clear fail when none exist.

### Prerequisites

Phase 2 checklist all `[x]`.

### Steps

1. Implement `.claude/scripts/lib/executable-mine-classify.sh` (or equivalent) decision function:
   - exact-duplicate command streams → **one** candidate cluster;
   - flag-only variants → **separate** candidates (near-dup clustering is **out of scope**);
   - match against INDEX → set **discovery-miss**;
   - named workflow invoke → not a candidate; one-off inline Workflow → `do/workflow` candidate.
2. Implement the sweep driver: read last-sweep sidecar; scan transcripts + fs; call classify;
   file bugs via Phase 2 helper under **one** flock batch; update `.last-executable-sweep`;
   assert working tree clean of promoted scripts / allow-list edits (git-bug refs only).
3. **Transcript roots (v1):** mine Claude Code JSONL at
   `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects/<encoded-repo-path>/*.jsonl` since the last-sweep
   timestamp/rev. Other harnesses (e.g. Grok) are **out of v1** — do not invent parsers. When the
   Claude root is missing or has no JSONL in range: **log clearly and file zero candidates**
   (exit 0 for land-path safety; exit non-zero only for real errors such as flock/classify
   failure). Manual invoke may use a `--strict` flag if empty source should fail the job.
4. Wire into `land-branch` / `gh-pr-merge` as a non-mutating step; document manual invoke.
5. Fixtures + bats + `route-verify` for classify/miss/dup decisions; bats that sweep does not
   write under `.claude/skills/` or allow-list files; bats for missing-transcript-root → empty
   success (and optional `--strict` fail).

### Checklist

- [ ] Classify helper + route-verify fixtures for exact-dup, flag-variant, discovery-miss, workflow
- [ ] Sweep files only `do/candidate` (+ element / discovery-miss) under flock
- [ ] Last-sweep sidecar updated
- [ ] Claude Code transcript root documented; missing/empty source is explicit (no silent skip of
      the step) and does not fail land unless `--strict`
- [ ] Land skills invoke sweep; sweep never promotes code
- [ ] Verified by — bats + route-verify cases above
- [ ] `shellcheck` + `shfmt` clean; `script-review` + `skill-review` on changed land skills

---

## Phase 4 — Landing DO re-audit (delta-scoped)

### Goal

For skills/scripts/workflows **in the plan's diff only**, run the matching reviewer's SDO
dimension and file `do/review` + element bugs for below-bar elements, with termination guards.

### Interfaces

- **Consumes:** Phase 2 filing helper; plan diff (git range for the plan branch / phase commits).
- **Produces:** re-audit driver; last-audited marker; land wiring; **provisional DO bar** used
  until Phase 5 tightens it: below-bar means missing WHEN header (`# when:` / skill
  `description:`) **or** missing workflow `meta.whenToUse` **or** empty `meta.description` /
  empty WHEN text. Phase 5 replaces this provisional bar with the full SDO dimensions without
  changing the re-audit driver contract (bar is a plug-in predicate).

### Prerequisites

Phase 3 checklist all `[x]`.

### Steps

1. Compute the set of landed skills/scripts/workflows from the plan's diff (git range for the
   plan branch / phase commits).
2. For each element, apply the **provisional DO bar** (Interfaces); skip if an open `do/review`
   already exists for that path or last-audited marker is current for this version.
3. File at most one `do/review` + element bug per below-bar path; update last-audited markers.
4. Fixtures: weak element in diff → one bug; strong element → none; unchanged weak element
   outside diff → none; second run → no duplicate.

### Checklist

- [ ] Re-audit is plan-diff scoped only
- [ ] Termination: open-bug dedup + last-audited marker
- [ ] Files bugs only (no code mutation)
- [ ] Wired into land path alongside sweep
- [ ] Verified by — fixtures/bats for 8a–8c class cases from the design
- [ ] `shellcheck` + `shfmt` clean; `script-review` / `skill-review` green

---

## Phase 5 — SDO dimensions (`script-review` + `workflow-review`)

### Goal

Make discoverability enforceable: script headers and workflow `meta.whenToUse` are first-class
review dimensions with a concrete DO bar.

### Interfaces

- **Consumes:** Phase 1 header convention; Phase 4 re-audit driver + provisional DO bar;
  existing `skill-review` SDO as the model.
- **Produces:** updated `script-review` and `workflow-review` with the **full DO bar** (WHEN
  quality, not only field presence); all in-tree workflows gain `meta.whenToUse`; generator
  harvests `whenToUse`; re-audit bar plug-in upgraded from provisional to full dimensions.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Extend `script-review` with a discoverability dimension: required `# when:` / `# usage:` /
   `# approved:`; WHEN-only discipline (no HOW in `when`).
2. Extend `workflow-review` to require `meta.whenToUse` and assess WHEN quality of
   `description` + `whenToUse`.
3. Add `whenToUse` to every existing `.claude/workflows/*.js` with minimal correct WHEN text;
   regenerate INDEX; ensure generator fails if `whenToUse` missing.
4. Point the Phase 4 re-audit bar plug-in at these dimensions (replace provisional field-presence
   checks; keep the same driver, markers, and filing contract).
5. `skill-review` / `workflow-review` / `script-review` on the changed skills; `node --check` on
   workflows.

### Checklist

- [ ] `script-review` fails a headerless or HOW-laden `when` header
- [ ] `workflow-review` fails missing/weak `whenToUse`
- [ ] All in-tree workflows declare `whenToUse`
- [ ] INDEX harvests `whenToUse`
- [ ] Verified by — review skill fixtures or documented checklist cases
- [ ] `skill-review` / `workflow-review` / `script-review` green on touched skills

---

## Phase 6 — Exports, Docs, CHANGELOG

### Goal

Finalize documentation and bookkeeping for the DO bootstrap. Exports N/A (tooling/meta — no
Swift public API).

### Interfaces

- **Consumes:** all prior phases.
- **Produces:** updated design status; CLAUDE/AGENTS/skill map consistency; CHANGELOG tooling
  entry; no `plans/INDEX.md` staging on the feature branch.

### Prerequisites

Phase 5 checklist all `[x]`.

### Steps

1. **Exports (all N/A — tooling/meta, recorded explicitly):** no public Swift symbols (no
   DocC requirement); no Vision.md API corrections; no new skills requiring `skill-creator`
   (existing review/land skills only gain prose); CLAUDE.md reference-document overview table
   unchanged for library docs (tooling map rows only).
2. Update `docs/specs/2026-07-29-session-script-mining-design.md` status to note this plan
   formalizes the **bootstrap minus promotion** slice; leave promotion / session-mode /
   dogfood as deferred follow-on (design bootstrap list items 4/6/7 remain out of this plan).
3. Ensure AGENTS skill map / CLAUDE tools sections mention INDEX, prefer-approved, and land
   sweep/re-audit at map altitude (no duplicated procedures).
4. Run `check-agents-claude-sync.sh`, `check-doc-links.sh` as applicable, and `/context-review`;
   resolve all Must-fix items.
5. Add CHANGELOG tooling/meta notes for the phases completed (no library API section); update
   Evolution progress table if the series row is maintained for tooling plans.
6. Confirm feature branch does **not** stage `plans/INDEX.md`.

### Checklist

- [ ] Exports N/A recorded: no public Swift symbols; no Vision.md API edits; no new skills via
      `skill-creator`; CLAUDE.md library reference table N/A
- [ ] Design spec status updated (bootstrap minus promotion)
- [ ] CLAUDE.md / AGENTS.md prefer-approved + INDEX pointer present and synced
- [ ] Stale skill references removed or confirmed absent
- [ ] `/context-review` run; all Must-fix items resolved
- [ ] CHANGELOG tooling entries added (Evolution table if applicable)
- [ ] No `plans/INDEX.md` in the feature branch diff
- [ ] `check-agents-claude-sync.sh` green
- [ ] `markdown-review` skill run; findings fixed

---

## Phase 7 — Commit & Tag

### Goal

Land the plan via the master-safe path; concrete **patch** version assigned at land.

### Interfaces

- **Consumes:** Phase 6 complete tree.
- **Produces:** merge-ready PR; after maintainer merge, annotated patch tag with `plan:` trailer
  and `> **Landed:** X.Y.Z` stamp (land workflow — bot never merges or pushes `master`).

### Prerequisites

Phase 6 checklist all `[x]`.

### Steps

1. Confirm working tree clean of unintended files; all phase commits present.
2. Run the land spine (`land-branch` → merge-ready PR) when implementation is complete — **not**
   at plan-create time.
3. After maintainer merge: land workflow stamps `Landed:`, pushes annotated tag only, and
   post-merge INDEX fill owns `plans/INDEX.md`.

### Checklist

- [ ] Working tree clean at land prep
- [ ] Merge-ready PR opened (implementation phase — not at create)
- [ ] Maintainer merge + bot tag ref with `plan: 2026-07-30-self-improving-discovery-optimization-for-ai-tooling`
- [ ] `> **Landed:** X.Y.Z` stamped; INDEX row filled post-merge only

---

## Open Questions

1. Exact DO-bar **quality** wording inside `script-review` / `workflow-review` beyond field
   presence and WHEN-only discipline (e.g. how crisp a WHEN must be) — tighten during Phase 5
   with skill-review fixtures. Phase 4 ships with the provisional field-presence bar only.
2. Precise include roots for the generator (shared `.claude/scripts/*.sh` only vs also every
   skill `scripts/`) — default: **all agent-facing mechanism scripts** under `.claude/scripts/`
   and `.claude/skills/*/scripts/`; exclude `tests/` and pure libraries under `lib/` if they are
   not meant to be rediscovered as entrypoints (document the chosen roots in Phase 1).
3. ~~Transcript location~~ **Resolved in Phase 3:** Claude Code JSONL under
   `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects/<encoded-path>/*.jsonl`; other harnesses out of
   v1. Remaining edge case: multi-worktree encoding of `<encoded-path>` (primary clone vs
   `.worktrees/slotN`) — implementer must encode the worktree root in use at land and document
   the choice.

---

## Canonical examples (acceptance narrative)

1. Session loads approved INDEX slice; agent runs an approved shared script via
   `/opt/homebrew/bin/bash path/to/script.sh` instead of inventing a near-duplicate one-liner.
2. At land, sweep files a `do/candidate`+`do/script` bug for a novel ad-hoc command under flock;
   the working tree has **no** new promoted script or allow-list edit from the sweep.

## Edge cases

1. Exact-duplicate commands in a transcript → one candidate; flag-only variant → separate
   candidate.
2. Command matching INDEX → `do/discovery-miss`; re-audit ignores unchanged below-bar elements
   outside the plan diff; second re-audit does not duplicate open `do/review` bugs.
