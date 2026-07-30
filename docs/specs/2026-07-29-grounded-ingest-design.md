# Design — Quality-Gated, Grounded Ingestion (wiki Plan #2)

> **Status:** design (brainstorm output) — pending review, then `plan-create`
> **Date:** 2026-07-29
> **Author:** Van Simmons (brainstormed with Claude)
> **Release (anticipated):** minor — new tooling, no library change
> **Depends on:** `2026-07-29-wiki-federation-split-design.md` (the forest, registry, and resolver must exist first)

---

## 1. Background & motivation

The wiki-federation plan (Plan #1) splits the wiki into a Brain hub plus TypeTheory and
Tooling topic wikis, and adds the cross-wiki link resolver. This follow-on plan makes
**`wiki-ingest`** do more than "drop a source in": ingestion becomes the point where new
knowledge is **quality-controlled** and **grounded into the forest**.

Two motivations, kept deliberately separate because they are different concerns:

1. **Quality control (intrinsic).** As the "Karpathy brain" accumulates, not everything should
   get in. We want an *admission* check on the quality of incoming content itself — independent
   of what the forest already holds.
2. **Grounding (relational).** New content should be wired into the existing knowledge — cited,
   linked, deduped, and checked for contradictions — at write-time, once, rather than re-derived
   on every query. (This is the honest re-home of an earlier "grounded retrieve → verify" idea
   that did *not* fit query-time answering; see §6.)

This embodies the project's verification-loop ethos as a **gate at knowledge-entry**.

---

## 2. The ingest pipeline

```text
Source ──▶ Gate 1: Quality (admit at all?) ──▶ Gate 2: Grounding-verify (fit the forest) ──▶ write + combined report
```

Quality runs **first** so low-value sources are rejected before effort is spent grounding them.

---

## 3. Gate 1 — Quality (intrinsic: *admit at all?*)

**Scores four dimensions** (D8 — all selected):

| Dimension | What it judges |
|---|---|
| Source credibility / provenance | Reputability and type of source (peer-reviewed paper vs blog vs tweet) |
| Relevance to scope | Does it genuinely fit the target wiki's scope (TypeTheory / Tooling)? Distinct from routing/placement — decides *admit-at-all* |
| Substance / signal | Real, non-trivial content vs thin, promotional, or redundant filler |
| Rigor / support | Are the source's *own* claims well-argued and evidenced (internal quality) — separate from grounding against our corpus |

**Tiered authority** (the chosen gate model):

- **Below a low bar → auto-reject**, with a **logged reason**.
- **Middle band → advisory** — the tool recommends admit/revise/reject; **the human decides**.
- **Above a high bar → auto-admit**.
- Both bars are **configurable**; an **override path** lets a human force-admit an auto-rejected
  item (logged), guarding against false rejects.

**Provenance is always recorded** — source, type, date, credibility as frontmatter on every
admitted note, regardless of band — so quality is auditable later and `wiki-lint` can re-check it.

---

## 4. Gate 2 — Grounding-verify (relational: *how does it fit the forest?*)

Runs only on admitted content:

1. **Retrieve** the related forest neighborhood via a shared forest-retrieval helper (the same
   retrieval the federation resolver / `wiki-query` use).
2. **Link-grounding** — propose/create cross-wiki `[[…]]` citations & links for the new note
   (feeds the resolver; this is where cross-wiki links are discovered).
3. **Dedup** — detect near-duplicate existing pages; merge or skip rather than accrete redundancy.
4. **Contradiction-flagging** — classify each claim in the new note against the retrieved
   neighborhood as **supported / novel / contradicts**; surface contradictions for human
   resolution.

---

## 5. Output & human-in-the-loop

The admitted note is written with **provenance frontmatter + wired cross-wiki links**, plus a
**combined report**: quality score/band, links created, dupes flagged, and contradictions to
resolve.

Automation is bounded to the safe extremes — auto-reject (below low bar) and auto-admit (above
high bar). The **middle quality band, contradictions, and dedup merges go to the human**, matching
ingestion as curated judgment ("research I judge is applicable").

---

## 6. Decisions log

| # | Decision | Choice | Rationale |
|---|---|---|---|
| D1 | Grounding home | **Ingest-time, not query-time** | Verify once at entry; also where cross-wiki links are created. The query-time evolve-loop idea was dropped (see §7) |
| D2 | Ingest scope | **Full grounding-verify** (link + dedup + contradiction-flagging) | Strongest integrity for the brain |
| D3 | Placement | **Wiki Plan #2**, after federation Plan #1 | Needs the forest/registry/resolver to retrieve and link across |
| D4 | Quality-gate authority | **Tiered** (auto-reject / advisory / auto-admit) | Balances curation with friction; safe automation only at the extremes |
| D5 | Quality dimensions | **All four** (credibility, relevance, substance, rigor) | Full admission rubric |
| D6 | Provenance | **Always recorded as frontmatter** | Auditable; re-checkable by `wiki-lint` |

---

## 7. Provenance of this design (why *not* an evolve-loop)

This plan began as an evaluation of "Squeeze Evolve" (arXiv 2604.07725) for enhancing
`wiki-query` with an evolutionary, cost-routed answer loop. On reading the full paper, its
verifier-free evolution is validated only on tasks with **extractable, comparable answers**
(math, code, MCQ, ARC-AGI, circle-packing), where diversity/consensus are meaningful fitness
signals — and its own limitations note there is no theory for when those proxies separate correct
from incorrect. **Open-ended, cited wiki prose lacks that structure**, so the evolutionary loop
was judged the wrong tool for `wiki-query`. The load-bearing signal for our domain is
**citation-grounding**, which this plan applies at ingestion. (Squeeze Evolve's one portable
idea — cost-routing by marginal utility — is tracked separately as a possible enhancement to
existing fan-out workflows, not here.)

---

## 8. Relationship to existing skills

- **Extends `wiki-ingest`** (adds the two gates).
- **Distinct from `wiki-standards`** (page format/structure) — though the quality gate may reuse
  it for the structural sub-check.
- **Distinct from `wiki-lint`** (forest health/integrity) — but writes the provenance frontmatter
  that `wiki-lint` can later audit.

---

## 9. Risks & open items

- **LLM-judgment scoring is calibration-sensitive** — the four dimensions and the two bars are
  tunable; scores + reject reasons are logged for audit; the tiered bands + override path bound
  the false-reject risk.
- **Fan-out flavor** — scoring four dimensions and verifying N claims against a neighborhood has a
  fan-out shape that `skill-review` may flag as workflow-shaped; `workflow-promote` is the escape
  hatch if the in-skill version grows. Bounded per-ingest for now.
- **Retrieval quality** gates grounding quality — the shared forest-retrieval helper's recall
  determines whether links/dedup/contradictions are found; worth a retrieval smoke check.
- **Threshold defaults** — the low/high bars need sensible starting values and a way to tune them
  from observed admit/reject outcomes.

---

## 10. Acceptance criteria

- Ingesting a source runs the **quality gate**: scores the four dimensions, applies the tiered
  bands (auto-reject with logged reason / advisory / auto-admit), and supports human override.
- Every admitted note carries **provenance frontmatter** (source, type, date, credibility).
- Admitted content runs **grounding-verify**: retrieves the neighborhood, proposes/creates
  cross-wiki links, flags near-duplicates, and classifies each claim supported/novel/contradicts.
- A **combined report** is emitted; the middle quality band, contradictions, and dedup merges
  require human confirmation before write.
- The plan is sequenced after, and depends on, the federation plan.
