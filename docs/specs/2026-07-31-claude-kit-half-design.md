# Design — Claude kit half (layout + promote spec; install deferred)

> **Status:** design scaffold (this land) — **not** an install plan
> **Date:** 2026-07-31
> **Plan:** `2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills`
> **Parent design:** `docs/specs/2026-07-29-wiki-federation-split-design.md` §2a / §2c step 3
> **Release:** patch (tooling/meta only; no Swift API)

---

## 1. Purpose

Freeze the **kit half** vocabulary and handoff inventory in-repo so a later plan can
implement machine-wide install, `skill promote`, and full skill-set coalescing without
re-litigating layout. This land **does not** install a kit at `~/.claude`, implement
promote, or collapse the skill collection.

Federation (Brain hub + TypeTheory + Tooling + IKP) is already shipped (**0.3.21**).
The shippable product of the sibling phases of this plan is **forest-aware ingest
hardening** (`wiki-forest-classify.sh` + staging write path). The kit half here is
**design only**.

---

## 2. Distribution layout (spec)

| Layer | Path | Role |
|---|---|---|
| **Global kit** | `~/.claude` (git checkout of a future kit repo) | Shared skills, workflows, scripts — one machine-wide tip; updated by `git pull` |
| **Project overlay** | `<project>/.claude` | Project-local law (`PROJECT.md`, Evolution, plan skills), package-specific scripts |
| **Native merge** | Claude Code skill roots | Both roots are searched; **no** submodule / subtree / vendoring required for discovery |

**Trade-off (accepted in parent design §2a):** one global kit version for all projects on the
machine (no per-project pin of kit code). Acceptable because the kit is *authoring* tooling,
not the Swift product build graph.

**Standing law until a later install plan lands:** this repository's **project-local**
`.claude/` skills remain authoritative for IKP work. Prep language only — CLAUDE/AGENTS
do not force a move to `~/.claude` in this land.

### 2.1 Config surface (`PROJECT.md`)

Generic kit skills should eventually read project vocabulary from a **`PROJECT.md`-driven
config** (namespaces, reference docs, acceptance-criteria preference, numbering specifics).
Today `.claude/PROJECT.md` already holds package-local process vocabulary; a later install
plan will formalize which keys kit skills may read and which stay project-only.

### 2.2 Pairing with Tooling wiki

Parent design D8: **Tooling** is the knowledge companion to the kit (*knowledge-flows*
mirror of *code-pins*). When the kit becomes its own repo, a later plan may make
`Tooling` that repo's wiki. Convergence is designed-for and **still deferred**.

---

## 3. Skill-set coalescing (DEFERRED)

Parent §2a sketches ~51 skills → ~22 skill sets (one skill, subcommands via explicit arg +
deterministic route script; one WHEN description per set).

**This land:** mark deferred only. Full coalescing is judgment-heavy graph surgery and is
explicitly out of scope for plan
`2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills` (Non-Goals + D2).

---

## 4. Promotion pipeline (SPEC ONLY — not implemented)

Third transform axis after skill-review / workflow-promote:

```text
skill-review (detect general-enough)
    → skill promote  (project → ~/.claude; generalize project vocabulary into config)
    → kit review
```

| Step | Owner today | This land |
|---|---|---|
| Detect general-enough | `skill-review` signals | Unchanged |
| **`skill promote`** | — | **Docs/spec only** — implement in a later plan |
| Kit review | — | Later plan (kit-local review rubric) |

Vocabulary extraction is **incremental at promotion time**, not a big-bang rewrite of the
collection.

---

## 5. Non-Goals (this design / this land)

- Machine-wide **install** of a kit at `~/.claude`.
- Implementing **`skill promote`** end-to-end.
- **Full** skill-set coalescing (~51→~22).
- Migrating the skill collection to **user-based** skills.
- Making **Tooling** the kit repo's own wiki.
- Changing product Swift sources or `Package.swift`.

---

## 6. Handoff inventory (next kit plan(s))

Exact deliverables left for follow-on plan(s) — **OQ3** boundary:

1. **Install plan** — kit repo layout, bootstrap to `~/.claude`, update/pull runbook,
   reconciliation with standing "project-local authoritative" law (revise CLAUDE/AGENTS only
   when install is real).
2. **`skill promote` implement** — skill + scripts; project → kit lift; config-key extraction;
   dry-run and rollback.
3. **Full skill-set coalescing** — route scripts, WHEN collapse, dual-form command map,
   skill-graph update, phased migration of high-traffic sets first.
4. **User-based skill migration** — move collection ownership off pure project-local when
   install + promote + coalesce are proven.
5. **Tooling ↔ kit wiki convergence** (optional sibling) — make Tooling the kit repo wiki
   if/when topology warrants it.
6. **PROJECT.md kit config schema** — locked keys kit skills may read; validation gate.

Forest ingest product gaps are **not** in this inventory (they are this plan's Phases 2–4).

---

## 7. Relation to forest ingest (same plan, different product)

| Artifact | Role |
|---|---|
| This doc | Kit half **design scaffold** |
| `docs/specs/2026-07-31-forest-ingest-contracts.md` | Pure classifier + write path |
| `wiki-forest-classify.sh` | Deterministic destination for new sources |
| `wiki-ingest` | Invokes classifier; writes IKP → vault, non-IKP → staging |

---

## 8. Status

| Item | State |
|---|---|
| Layout + trade-offs documented | **Done (this land)** |
| Promote pipeline documented | **Done (spec only)** |
| Coalescing deferred marker | **Done** |
| Handoff inventory | **Done** |
| Install / promote implement / full coalesce | **Deferred** |
