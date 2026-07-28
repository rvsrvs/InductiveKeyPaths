# Plan 2.15 — Knowledge-Preserving `wiki-*` Skill Suite (Obsidian + GitHub Wiki)

> **Landed:** 0.2.15
> **Version target:** `0.2.15`
> **Depends on:** `0.2.14`

---

## Overview

This plan ports the Karpathy LLM-Wiki engine — currently trapped in a single ~500-line
`.claude/commands/wiki.md` command — into a suite of SDO-compliant, script-backed skills plus
one periodic audit workflow. The engine's job is unchanged from Karpathy's design: the wiki is a
*persistent, compounding* knowledge artifact where cross-references and contradiction-flags are
built in as content accretes, not rediscovered per question like RAG. What changes is the
*packaging*: six operations fused into one prose manual become five single-concern skills over a
shared schema/format substrate, each with a distinct WHEN-trigger and each backed by scripts for
its deterministic mechanics. The suite targets exactly two surfaces — an Obsidian vault (authoring)
and a GitHub project wiki (publishing) — and drops the upstream's Logseq branching entirely. The
overriding invariant, stated by the user and inherited from Karpathy, is that **the wiki preserves
every piece of knowledge it gathers: nothing is ever deleted.**

### Suite state — delivered vs. deferred

| Component | Plan 2.14 state | Plan 2.15 end state |
|---|---|---|
| Ingest / query / prune / lint / status / import | fused in `.claude/commands/wiki.md` (monolith) | redistributed into `wiki-ingest`, `wiki-query`, `wiki-lint` |
| Schema + format specs (page types, hub-index-routing, access-log) | inline in the `wiki.md` monolith | extracted to `wiki-standards/references/` (single source of truth) |
| GitHub publishing (slug-sync, push) | `wiki-maintenance` skill (broad description) | `wiki-maintenance` retightened to publishing-only triggers |
| Page-convention linting | `wiki-standards` skill (missing `name:`, non-SDO description) | `wiki-standards` = the substrate, SDO-clean |
| Whole-wiki structural audit | none | `.claude/workflows/wiki-audit.js` (fan-out + synthesize) |
| Logseq format support | branched throughout the monolith | removed (Obsidian + GitHub only) |
| L1 memory layer | conceptual "L1 = Claude memory" in the monolith | mapped to the existing `MEMORY.md` system (not reinvented) |

### Unchanged behaviors

Regression contract — these must be byte-for-byte / behavior identical after this plan:

- `wiki-maintenance/scripts/sync-github-wiki-slugs.sh` and `push-wiki.sh` — logic unchanged; only
  the skill's `description:` and body scope are edited.
- `obsidian-markdown`, `obsidian-defuddle`, `obsidian-cli`, `git-commit`, `git-push` skills — untouched.
- No Swift source, `Package.swift`, or public API is touched; the library builds and tags identically.
- Existing wiki vault *content* (pages in `InductiveKeyPath_wiki`) is not modified by this tooling plan.

---

## Non-Goals

- **No Logseq support.** Obsidian vault + GitHub wiki only. The upstream's per-tool format branching is dropped.
- **No new memory system.** L1 reuses the existing `MEMORY.md` file-memory; this plan does not build a parallel store.
- **No deletion of any wiki page, ever.** `prune` demotes from the routing index; it never removes a file.
- **No scheduler/cron.** `wiki-audit` is kicked off manually/periodically by the user; the plan does not self-schedule it.
- **No wiki *content* authoring.** This plan builds tooling, not knowledge pages.
- **No Swift or `Package.swift` / dependency changes.**
- **No migration of the wiki vault's existing pages** to any new format beyond what `wiki-lint --fix` already offers on demand.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Trigger overlap — the model can't tell `wiki-ingest`/`wiki-query`/`wiki-lint`/`wiki-maintenance`/`wiki-standards` apart | Med | Distinct WHEN-only SDO triggers (verbs: ingest/query/lint/publish/review); gate every skill with `skill-review` for trigger distinctness before marking its phase done |
| Map-not-a-manual bloat — porting the 500-line monolith produces >2,000-word bodies | High | Format specs → `wiki-standards/references/`; deterministic logic → `scripts/`; `skill-review` word-budget gate blocks each phase |
| `prune` accidentally deletes knowledge | Low | `prune-lru.sh` only moves routing lines + sets `archived::`; it never calls `rm`. Phase 4 adds an explicit preservation assertion + a fixture test that demoted files still exist and stay greppable |
| Cross-repo drift — skills here vs. the wiki vault clone | Med | This repo is the single source of truth; `wiki-standards` documents the publish path; no skill logic is edited in the vault clone |
| Worktree-map inversion (bug `f0af019`) sends wiki work to the wrong tree | Med | Phase 6 reconciles the CLAUDE.md worktree map before any vault-targeting guidance is finalized; closes/annotates `f0af019` |
| Access-Log / hub-index format in `references/` diverges from what existing vault pages use | Med | `schema.md` fixes the canonical format; `wiki-audit` detects drift; `wiki-lint --fix` backfills |

---

## Global Constraints

Project-wide invariants every phase must respect:

- **SDO:** every skill `description:` is WHEN-only, third person ("This skill should be used when…"), ≤ 500 chars — no workflow summary, no capability list, no nuance clause.
- **Map-not-a-manual:** every skill body < 2,000 words; detail lives in `references/`, deterministic logic in `scripts/`.
- **Repeatable-process → tooling:** any step that must run identically each invocation is a script or an existing CLI call (`gh`, `git`, `rg`, `jq`, `yq`), never prose.
- **Knowledge preservation:** nothing in the wiki is ever deleted; `prune` demotes-from-index only.
- **Two surfaces only:** Obsidian vault (authoring) + GitHub wiki (publishing). No Logseq.
- **Skills are project-local** under `.claude/skills/`, never `~/.claude/skills/`; this repo is the source of truth.
- **No Swift / `Package.swift` / dependency changes** — Swift build gates (`BuildProject`, `swiftformat`, `swiftlint`, `XcodeRefreshCodeIssuesInFile`) are **N/A** for every phase of this plan; the operative gates are `skill-review`, `script-review`, `markdown-review`, `workflow-review`, and `context-review`.

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 0 | Housekeeping | Clean tree on `wt/claude`, `0.2.14` tag verified |
| 1 | Substrate — `wiki-standards` | SDO-clean standards skill + `schema.md`, `hub-index-routing.md`, `access-log.md`, `github-wiki.md` |
| 2 | `wiki-ingest` | New skill: ingest a URL/file/note + batch import; L1/L2 routing to `MEMORY.md` |
| 3 | `wiki-query` | New skill: two-stage hub-index routing → targeted read → cited synthesis + access-log append |
| 4 | `wiki-lint` | New skill + `lint-scan.sh`, `prune-lru.sh`, `status-metrics.sh`; prune = demote-only |
| 5 | `wiki-maintenance` retighten | Publishing-only SDO description; body scoped to slug-sync/publish/diagnose |
| 6 | Retire `wiki` command | Remove `.claude/commands/wiki.md`; reclassify in AGENTS.md (closes `ee9a3b6`); reconcile CLAUDE.md worktree map (closes `f0af019`) |
| 7 | `wiki-audit` workflow | `.claude/workflows/wiki-audit.js` — fan-out per page → verify vs. standards → synthesize structure report |
| 8 | Exports, Docs, CHANGELOG | Skill graph, CLAUDE.md/AGENTS.md, INDEX, CHANGELOG, `context-review` |
| 9 | Commit & Tag | `0.2.15` annotated tag |

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Five single-concern skills + substrate + workflow | The monolith violates SDO and map-not-a-manual | (a) one umbrella `wiki` skill; (b) six op-skills; (c) 5 + substrate + workflow | (c) — distinct triggers, one concern each, shared references |
| D2 | Drop Logseq; Obsidian + GitHub only | Actual surfaces are an Obsidian vault + a GitHub wiki | (a) keep dual-format; (b) Obsidian+GitHub only | (b) — removes the biggest bloat source, no lost capability |
| D3 | `prune` = demote-only, never delete | Karpathy "compounding artifact" + explicit user constraint | (a) delete cold pages; (b) archive+delete after N; (c) demote-from-index only | (c) — file stays, `[[links]]` intact, greppable as L3 |
| D4 | L1 = existing `MEMORY.md` system | A memory layer already exists in this project | (a) reinvent L1 store; (b) reuse `MEMORY.md` | (b) — `wiki-ingest` routes quick rules there, deep knowledge to the wiki |
| D5 | Whole-wiki audit is a workflow, not a skill | It fans out one agent per page then synthesizes | (a) skill with a prose loop; (b) `.claude/workflows/*.js` | (b) — multi-agent fan-out + find→verify→synthesize belongs in a workflow |
| D6 | Skills live in this repo; vault is downstream | Skills exist in two clones today | (a) author in the vault clone; (b) this repo = source of truth, publish downstream | (b) — versioned, auditable, matches `.claude/skills/` convention |

### D1 — Five single-concern skills + substrate + workflow

The `wiki.md` monolith fuses six operations, two format specs, and a role/context/constraints prose
frame into one file the harness injects wholesale. That is the exact anti-pattern the SDO rule and
the map-not-a-manual rule exist to prevent. The suite decomposes on two axes — **content vs. upkeep**
(`wiki-ingest`/`wiki-query` are judgment-heavy content ops; `wiki-lint`/`wiki-maintenance` are
script-heavy upkeep) and **operation vs. substrate** (all operation skills navigate *to*
`wiki-standards` for schema and format rather than restating them). `import` folds into `wiki-ingest`
as a batch mode; `prune` and `status` fold into `wiki-lint` as scripted modes. This keeps every body
under budget and every trigger distinct.

### D2 — Drop Logseq; Obsidian + GitHub only

The upstream (`MehmetGoekce/llm-wiki`) is Logseq-first and branches every page-format rule two ways.
Our vault is Obsidian and our publish target is a GitHub wiki, so the Logseq branch is dead weight
that roughly doubles each body. Removing it costs no capability we use and is the single largest
simplification available. Karpathy's knowledge-accretion model is orthogonal to the storage tool and
is fully preserved.

### D3 — `prune` = demote-only, never delete

The user's hard constraint — "the wiki preserving all knowledge we gather" — and Karpathy's
"compounding artifact" both forbid destructive eviction. `prune` therefore only evicts a page's
*routing line* from the live hub `### Index` into `### Archive`, sets an `archived::` marker, and
leaves the file in place with every incoming `[[link]]` intact. A demoted page is still findable via
the L3 grep fallback and re-promotes automatically on the next query hit. `prune-lru.sh` contains no
`rm`; Phase 4 adds a fixture asserting demoted files persist and stay greppable.

### D4 — L1 = existing `MEMORY.md` system

Karpathy's L1/L2 split (auto-loaded rules vs. on-demand deep knowledge) maps cleanly onto assets this
project already has: L1 is the `MEMORY.md` file-memory loaded each session; L2 is the wiki. `wiki-ingest`
phase-1 classification routes a "dangerous-if-wrong" quick rule to `MEMORY.md` and "inconvenient-if-wrong"
deep knowledge to the wiki. No second memory store is built.

### D5 — Whole-wiki audit is a workflow

Auditing "does the whole wiki meet standards and does its structure make sense" is inherently
fan-out: one independent verifier per page, then a synthesis pass over all verdicts for namespace
coverage, hub completeness, orphan/drift maps, and cross-page contradictions. That is
find→verify→synthesize multi-agent orchestration, which belongs in `.claude/workflows/*.js`, not a
prose loop inside a skill.

### D6 — Skills live in this repo; vault is downstream

The wiki skills operate *on* the `InductiveKeyPath_wiki` vault but are authored, versioned, and
reviewed here in `.claude/skills/`. This repo is the source of truth; the vault clone receives copies
as a publish step. The plan file and INDEX entry live here as usual.

---

## Phase 0 — Housekeeping

### Goal

Ensure the `wt/claude` tree is clean and correctly based before suite work begins, and confirm the
prior release tag.

### Prerequisites

Plan 2.14 Phase 5 (Commit & Tag) complete `[x]`.

### Steps

1. Run the mandatory worktree gate: `bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase`. It must exit 0.
2. Run `git status` — confirm the tree is clean (the SKILL.md-rename housekeeping and the two copied wiki skills are already committed).
3. Verify `git describe --tags` reflects the `0.2.14` baseline on the shared history.

### Checklist

- [x] Worktree gate exits 0 (`wt/claude` rebased onto `origin/master`)
- [x] Working tree clean
- [x] `0.2.14` baseline confirmed on shared history

---

## Phase 1 — Substrate: `wiki-standards`

### Goal

Turn `wiki-standards` into Karpathy's "Schema" layer — the single home for the wiki's page schema and
shared format specs — and make it SDO-clean.

### Interfaces

- **Consumes:** the existing `wiki-standards/SKILL.md`; format specs currently inline in `.claude/commands/wiki.md`.
- **Produces:** `wiki-standards` with `references/schema.md`, `references/hub-index-routing.md`, `references/access-log.md`, `references/github-wiki.md` — the substrate every operation skill (Phases 2–4) navigates to.

### Prerequisites

Phase 0 checklist all `[x]`.

### Steps

1. Fix the two known `skill-review` Must-fixes: add `name: wiki-standards` to frontmatter; rewrite `description:` to SDO third-person WHEN-only form (e.g. *"This skill should be used when creating or reviewing a wiki page, or when checking a wiki page's naming, frontmatter, links, tags, page type, or namespace placement."*).
2. Add `references/schema.md` — the 5 page types (entity, project, knowledge, feedback, hub) × required properties, and the 8 namespaces. Obsidian-only (drop Logseq property syntax).
3. Add `references/hub-index-routing.md` — the `[[link]] -- description #tags` routing-line format and the two-stage query contract, moved verbatim-in-substance out of `wiki.md`.
4. Add `references/access-log.md` — the LRU access-log line format and parsing rules, moved out of `wiki.md`.
5. Add `references/github-wiki.md` — the GitHub-nuance doc: folder→hyphen-slug flattening, the separate `.wiki.git` repo, `[[wikilink]]` rendering differences (Obsidian vs GitHub-wiki vs plain-repo markdown), `_Sidebar.md` / `_Footer.md` / `Home.md` conventions, and slug-collision handling.
6. Keep the SKILL.md body a lean map that points to each reference; state the knowledge-preservation invariant (D3) once here as the canonical statement.
7. Invoke `skill-creator` conventions throughout; ensure every new reference is referenced from the body (no orphans).

### Checklist

- [x] `name: wiki-standards` present; `description:` SDO-clean (third person, WHEN-only, ≤ 500 chars)
- [x] Four `references/*.md` added, each single-concern, each referenced from SKILL.md
- [x] Logseq-specific format text removed
- [x] Knowledge-preservation invariant stated once, canonically, in `wiki-standards`
- [x] `markdown-review` passes on SKILL.md + all references
- [x] `skill-review` verdict **Ready** on `wiki-standards`
- [x] Local skill graph regenerated if invocation edges changed (`skill-graph`)

---

## Phase 2 — `wiki-ingest`

### Goal

Create the `wiki-ingest` skill: ingest a single URL/file/note into the wiki and batch-import existing
notes, routing quick rules to `MEMORY.md` and deep knowledge to the wiki.

### Interfaces

- **Consumes:** `wiki-standards` references (schema, hub-index-routing, github-wiki); `obsidian-defuddle` (URL fetch); `obsidian-markdown` (syntax); `wiki-maintenance/scripts/sync-github-wiki-slugs.sh` (post-ingest slug sync).
- **Produces:** `wiki-ingest` skill — the content-in operation.

### Prerequisites

Phase 1 checklist all `[x]`.

### Steps

1. Author `SKILL.md` with an SDO description (e.g. *"This skill should be used when asked to ingest, add, capture, or file a source — a URL, file, or note — into the project wiki, or to import existing notes into it."*).
2. Body: the five-phase ingest at map altitude (analyze → scan → page ops → quality gate → report), each phase pointing to `wiki-standards` references rather than restating format.
3. Encode the L1/L2 routing rule (D4): dangerous-if-wrong → `MEMORY.md`; inconvenient-if-wrong → wiki. Point at the existing memory system; do not describe a new store.
4. Fold the old `import` operation in as a **batch mode** (inventory → classify → convert → verify), documented as one section, not a second workflow.
5. Delegate URL fetching to `obsidian-defuddle` and syntax to `obsidian-markdown`; end the flow by invoking the slug-sync script (append-then-sync), never a bespoke publish.
6. State the append-only rule (never overwrite existing blocks) and the preservation invariant by reference to `wiki-standards`.

### Checklist

- [x] `SKILL.md` SDO-clean; body < 2,000 words; imperative throughout
- [x] Ingest + batch-import both covered without restating `wiki-standards` format specs
- [x] L1/L2 routing points at `MEMORY.md` (no reinvented memory)
- [x] Delegates to `obsidian-defuddle` / `obsidian-markdown` / slug-sync (no duplicated logic)
- [x] `markdown-review` passes
- [x] `skill-review` verdict **Ready**
- [x] Local skill graph regenerated (`skill-graph`)

---

## Phase 3 — `wiki-query`

### Goal

Create the `wiki-query` skill: answer questions from wiki knowledge via two-stage hub-index routing
with cited synthesis, logging each access for the LRU signal.

### Interfaces

- **Consumes:** `wiki-standards` references (hub-index-routing, access-log); `MEMORY.md` (L1 completeness read).
- **Produces:** `wiki-query` skill — the content-out operation; the access-log append that `wiki-lint prune` consumes.

### Prerequisites

Phase 2 checklist all `[x]` (query and ingest share the substrate; ingest first so the format references are proven).

### Steps

1. Author `SKILL.md` with an SDO description (e.g. *"This skill should be used when asked what the wiki says about a topic, to search or look something up in the wiki, or to answer a question from wiki knowledge."*).
2. Body: Phase 0 routing (read only hub `### Index` lines → pick ≤ 5 pages), Phase 1 targeted read (≤ 3 loaded at once), Phase 1b access-log append, Phase 2 cited synthesis, optional write-back — all at map altitude, citing `hub-index-routing.md` and `access-log.md`.
3. Specify the L3 grep fallback and the auto-re-promote behavior when a demoted page is re-hit (consistent with D3).
4. Keep the access-log append rules by reference to `access-log.md`; do not restate the format.

### Checklist

- [x] `SKILL.md` SDO-clean; body < 2,000 words; imperative
- [x] Two-stage routing + L3 fallback + re-promote-on-hit described by reference to substrate
- [x] Access-log append matches `access-log.md` (no divergent format)
- [x] `markdown-review` passes
- [x] `skill-review` verdict **Ready**
- [x] Local skill graph regenerated (`skill-graph`)

---

## Phase 4 — `wiki-lint`

### Goal

Create the `wiki-lint` skill with `lint`, `prune`, and `status` modes, each backed by a script that
emits candidates while the skill applies judgment — and enforce the preservation guarantee in `prune`.

### Interfaces

- **Consumes:** `wiki-standards` references (schema, hub-index-routing, access-log); the access-log produced by `wiki-query`.
- **Produces:** `wiki-lint` skill + `scripts/lint-scan.sh`, `scripts/prune-lru.sh`, `scripts/status-metrics.sh`.

### Prerequisites

Phase 3 checklist all `[x]` (prune consumes the access-log that query writes).

### Steps

1. Author `SKILL.md` with an SDO description (e.g. *"This skill should be used when asked to lint, prune, health-check, or report status of the wiki, or to find orphan or stale pages, broken references, or index drift."*).
2. `scripts/lint-scan.sh` — emit structured findings (orphans, broken refs, stale, index drift, credential-pattern leaks, empty pages, weak cross-refs) as machine-readable lines; the skill interprets and, on `--fix`, applies judgment-backed backfills.
3. `scripts/prune-lru.sh` — parse the access-log, compute cold pages (no access in N months, default 6), and emit **demote candidates only**. It must contain no `rm`; demotion moves the routing line to `### Archive` and sets `archived::`.
4. `scripts/status-metrics.sh` — emit counts, per-namespace breakdown, hot/cold profile, live-vs-archive index sizes, and git activity.
5. Body: a thin mode-dispatch map (lint/prune/status) over the three scripts; the judgment steps (confirm demotions, `--fix` backfills) stay in prose, the scans stay in scripts.
6. Add a preservation fixture: a small vault fixture + a test asserting that after `prune-lru.sh`, demoted files still exist on disk and are still greppable, and their `[[links]]` are intact.
7. Shellcheck/shfmt-clean all three scripts.

### Checklist

- [x] `SKILL.md` SDO-clean; body < 2,000 words; thin dispatch over scripts (no reimplemented scans in prose)
- [x] Three scripts added, each single-job, each referenced from SKILL.md
- [x] `prune-lru.sh` contains no `rm`; demotion is index-move + `archived::` only
- [x] Preservation fixture/test passes (demoted files persist, greppable, links intact)
- [x] `script-review` passes (shellcheck + shfmt clean) on all three scripts
- [x] `markdown-review` passes
- [x] `skill-review` verdict **Ready**
- [x] Local skill graph regenerated (`skill-graph`)

---

## Phase 5 — Retighten `wiki-maintenance`

### Goal

Scope `wiki-maintenance` strictly to GitHub publishing and fix its known SDO Must-fix, without
changing its scripts.

### Interfaces

- **Consumes:** existing `wiki-maintenance` skill and its two scripts.
- **Produces:** `wiki-maintenance` with a publishing-only SDO description and a body that defers page-convention and content questions to the Phase 1–4 skills.

### Prerequisites

Phase 4 checklist all `[x]`.

### Steps

1. Rewrite `description:` to publishing-only WHEN-triggers (e.g. *"This skill should be used when asked to publish or push the project wiki to GitHub, sync or check the GitHub root hyphen slugs for nested pages, or diagnose a missing or empty /wiki/Namespace-Page URL."*) — third person, ≤ 500 chars, no capability list.
2. Trim the body's "related skills" table to point page-convention questions at `wiki-standards` and ingest/query/lint at their new skills; remove any restated ingest/lint prose.
3. Leave `sync-github-wiki-slugs.sh` and `push-wiki.sh` byte-for-byte unchanged (regression contract).
4. Fix the earlier-noted Publish-step numbering readability issue (steps 1→2→3 split by the script's internal list).

### Checklist

- [x] `description:` SDO-clean, publishing-scoped, ≤ 500 chars
- [x] Body defers conventions/ingest/query/lint to the correct skills; no duplicated procedures
- [x] Both scripts unchanged (verified by `git diff` showing no script edits)
- [x] `markdown-review` passes
- [x] `skill-review` verdict **Ready**
- [x] Local skill graph regenerated (`skill-graph`)

---

## Phase 6 — Retire the `wiki` command; reclassify

### Goal

Remove the redistributed monolith and reconcile the classification/worktree metadata it leaves behind.

### Interfaces

- **Consumes:** `.claude/commands/wiki.md`; AGENTS.md skill-map; CLAUDE.md worktree map; bugs `ee9a3b6`, `f0af019`.
- **Produces:** deletion of the command; corrected skill-map; a resolved-or-annotated worktree map.

### Prerequisites

Phases 1–5 checklists all `[x]` — every operation of `wiki.md` must exist in a skill before the command is removed.

### Steps

1. Verify coverage: confirm each `wiki.md` operation (ingest, query, prune, lint, status, import) now lives in a Phase 1–5 skill. Record the mapping in the phase notes.
2. Delete `.claude/commands/wiki.md`. If `.claude/commands/` is then empty, remove the directory.
3. Update AGENTS.md skill-map: remove the `wiki` command entry, add `wiki-ingest`/`wiki-query`/`wiki-lint`, and fix the "wiki mislabeled as skill" drift — closing bug `ee9a3b6`.
4. Reconcile the CLAUDE.md worktree map inversion (bug `f0af019`): confirm which of `.worktrees/wiki` / `.worktrees/docc` maps to which branch, correct the table, and close or annotate `f0af019`.
5. Grep the repo for stale references to `/wiki` the command (e.g. in `wiki-maintenance`'s related-skills table) and repoint them at the new skills.

### Checklist

- [x] Every `wiki.md` operation confirmed present in a skill (coverage mapping recorded)
- [x] `.claude/commands/wiki.md` deleted; empty dir removed
- [x] AGENTS.md skill-map corrected; bug `ee9a3b6` closed with reference to this phase
- [x] CLAUDE.md worktree map reconciled; bug `f0af019` closed or annotated
- [x] No stale `/wiki`-command references remain (grep clean)
- [x] `markdown-review` passes on edited docs

### Notes — coverage mapping

Every `wiki.md` operation now lives in a Phase 1–5 skill:

| `wiki.md` operation | Covering skill |
|---|---|
| `ingest` | `wiki-ingest` |
| `import` | `wiki-ingest` (batch mode) |
| `query` | `wiki-query` |
| `prune` | `wiki-lint` |
| `lint` | `wiki-lint` |
| `status` | `wiki-lint` |

Worktree-map reconciliation (`f0af019`): live `git worktree list` shows
`.worktrees/docc` → `wt/docc` — the map is not inverted, so the CLAUDE.md /
AGENTS.md tables were left unchanged and the bug was annotated and closed.

---

## Phase 7 — `wiki-audit` workflow

### Goal

Create the periodic whole-wiki audit as a workflow: walk every page, verify each against
`wiki-standards` in parallel, then synthesize an overall-structure assessment.

### Interfaces

- **Consumes:** `wiki-standards` (the verification rubric); the whole vault page set.
- **Produces:** `.claude/workflows/wiki-audit.js`.

### Prerequisites

Phase 6 checklist all `[x]` (audit verifies against the finalized `wiki-standards` substrate).

### Steps

1. Invoke `workflow-create` to scaffold `.claude/workflows/wiki-audit.js` with a pure-literal `meta` block (phases: Discover, Verify, Synthesize).
2. Discover: enumerate all vault pages (respecting the nested-source-of-truth rule; exclude generated hyphen-slug aliases).
3. Verify: `pipeline`/`parallel` one agent per page, each returning a structured verdict against `wiki-standards` (naming, frontmatter, links, tags, type, namespace, routing-line presence) — via a JSON schema.
4. Synthesize: one pass over all verdicts producing the structural assessment — namespace coverage, hub completeness, orphan/index-drift map, and cross-page contradictions — plus a preservation check (no page missing, no `archived::` page dropped from disk).
5. Emit a report; make explicit that the workflow **never deletes or rewrites** pages — it reports only (preservation invariant, D3).
6. Gate with `workflow-review`.

### Checklist

- [x] `.claude/workflows/wiki-audit.js` created via `workflow-create`; `meta` is a pure literal
- [x] Per-page verification fans out (parallel/pipeline) with a structured schema
- [x] Synthesis covers coverage, hub completeness, orphan/drift, contradictions, preservation check
- [x] Workflow is report-only — no page writes/deletes
- [x] `workflow-review` passes
- [x] `script-review`/`markdown-review` as applicable on any helper files

---

## Phase 8 — Exports, Docs, CHANGELOG

### Goal

Finalize documentation, skill metadata, the skill graph, and the CHANGELOG for the suite.

### Interfaces

- **Consumes:** all five `wiki-*` skills (Phases 1–5), the `wiki-audit` workflow (Phase 7), and the Phase 6 AGENTS.md/command edits; `CHANGELOG.md`, `CLAUDE.md`, `AGENTS.md`, `plans/INDEX.md`.
- **Produces:** regenerated skill graph; final AGENTS.md skill-map; suite CHANGELOG entry + updated progress table; staged INDEX entry.

### Prerequisites

Phase 7 checklist all `[x]`.

### Steps

1. Regenerate the global skill graph (`skill-graph`) so the new `wiki-*` invocation edges are current.
2. Update CLAUDE.md only if a genuinely new hard rule emerged (keep it a map ≤ its size budget; no duplicated skill procedures). The "Key reference documents" overview table (`Vision.md`, `VisionSupplement.md`, `GeneralizedAlgebraicDataTypes.md`) needs no edit — this plan changes no Swift API, so those entries stay current (N/A).
3. Confirm AGENTS.md skill-map lists all five `wiki-*` skills and the `wiki-audit` workflow, and no longer lists the retired command.
4. Register nothing new in `Package.swift`/DocC (no Swift).
5. Run `/context-review`; resolve all Must-fix items — every `wiki-*` `description:` WHEN-only/third-person/≤ 500 chars; confirm CLAUDE.md carries no stale skill references (the retired `wiki` command and any `/wiki`-command mentions are gone).
6. Verify each of Phases 1–7 has a CHANGELOG entry; backfill any that are missing. Then add a CHANGELOG entry summarizing the suite (added skills, retired command, new workflow, preservation guarantee) and update the Evolution/plan progress table in `CHANGELOG.md`.
7. Update `plans/INDEX.md` status for Plan 2.15 (done in Phase 9's landing, but stage the entry here).

### Checklist

- [x] Skill graph regenerated; `wiki-*` edges current
- [x] CLAUDE.md "Key reference documents" overview table verified current (N/A — no Swift API change)
- [x] AGENTS.md skill-map final; no retired-command reference
- [x] `/context-review` run; all Must-fix items resolved
- [x] No stale skill references in CLAUDE.md (retired `wiki` command and `/wiki`-command mentions removed)
- [x] Every `wiki-*` description SDO-clean (WHEN-only, third person, ≤ 500 chars)
- [x] CHANGELOG entries verified present for all of Phases 1–7; missing entries backfilled
- [x] CHANGELOG suite-summary entry added; overall-progress table in `CHANGELOG.md` updated
- [x] `markdown-review` passes on CHANGELOG/CLAUDE.md/AGENTS.md edits

---

## Phase 9 — Commit & Tag

### Goal

Create the `0.2.15` release commit and annotated tag on the landed master commit.

### Prerequisites

Phase 8 checklist all `[x]`.

### Steps

1. `git status` — confirm the working tree is clean.
2. Land the branch per project flow (`gh-pr-create` → `gh-pr-review` → `gh-pr-merge`); the tag lands on the master merge commit, not the worktree branch.
3. Commit message:

   ```text
   Plan 2.15 · Phase 9 — Commit & Tag

   Ports the Karpathy LLM-Wiki engine from the wiki.md command into the SDO'd
   wiki-* skill suite (wiki-standards substrate; wiki-ingest, wiki-query,
   wiki-lint; retightened wiki-maintenance) plus the wiki-audit workflow.
   Obsidian + GitHub only; knowledge is never deleted (prune demotes-only).

   Co-Authored-By: Claude Opus 4.8 <noreply@anthropic.com>
   ```

4. Tag on the master merge commit:

   ```bash
   git tag -a 0.2.15 -m "Plan 2.15 complete — knowledge-preserving wiki-* skill suite"
   git log --oneline -1
   ```

### Checklist

- [x] Working tree clean
- [ ] Branch landed on master via `gh-pr-merge`
- [ ] Commit created with correct message format
- [ ] Tag `0.2.15` on the master merge commit
- [ ] `git describe --tags` == `0.2.15`

---

## Open Questions

- **Worktree home for vault-targeting runs.** Phase 6 reconciles bug `f0af019`; until then, whether
  `wiki-*` skills that touch the vault should run from `.worktrees/wiki` (`wt/wiki`) or the peer
  `InductiveKeyPath_wiki` clone is unresolved. Resolve during Phase 6 before finalizing any
  vault-path guidance in the skills.
- **Publish path for skills → vault clone.** D6 sets this repo as the source of truth; the exact
  mechanism for copying finalized `wiki-*` skills into the `InductiveKeyPath_wiki` clone (manual copy
  vs. a small sync script) is deferred to a follow-up and is out of scope for 2.15.

---

## Implementation History

- `8f826a1` Add Plan 2.15 (wiki-* skill suite) and register in INDEX
- `eae859b` Plan 2.15 · Phase 0 — Housekeeping
- `2b3210f` Plan 2.15 · Phase 1 — Substrate: wiki-standards
- `63810fd` Plan 2.15 · Phase 2 — wiki-ingest
- `4b05c9d` Plan 2.15 · Phase 3 — wiki-query
- `5fa347e` Plan 2.15 · Phase 4 — wiki-lint
- `56e05b2` Plan 2.15 · Phase 5 — Retighten wiki-maintenance
- `b67fa59` Plan 2.15 · Phase 6 — Retire the wiki command; reclassify
- `e249b9d` Plan 2.15 · Phase 7 — wiki-audit workflow
- `7d61dd6` Plan 2.15 · Phase 8 — Exports, Docs, CHANGELOG
- `d8b375e` Plan 2.15 · Phase 9 — Commit & Tag
