# Root-document inventory & disposition

> Canonical, checked-in disposition for every root-level `.md` document, plus the
> redirect-stub format (Plan 3.6, Decision D1). This is the single source of truth
> the later Plan 3.6 phases execute against: every migration, keep, or reclassify
> below is authoritative. Locked in Phase 1.

## Disposition table

Each root document is classified as **Keep** (repo canon — stays put), **→ Wiki**
(expository knowledge — migrates into the project wiki), or **Reclassify** (a
roadmap-in-disguise — moves into the plan series). "Inbound refs" is the count of
tracked files that reference the document.

| Document | Inbound refs | Disposition | Target / stub |
|---|---|---|---|
| `CLAUDE.md` | — | **Keep** | Project law, canonical |
| `AGENTS.md` | 7 | **Keep** | Reconciled to `CLAUDE.md` via a drift guard (Phase 3) |
| `README.md` | 10 | **Keep** | — |
| `CHANGELOG.md` | 37 | **Keep** | — |
| `Vision.md` | 39 | **Keep** | De-stale roadmap → point at `plans/INDEX.md` (Phase 2) |
| `VisionSupplement.md` | 26 | **Keep** | — |
| `GeneralizedAlgebraicDataTypes.md` | 23 | **Keep** | — |
| `Evolution.md` | 42 | **Keep** | — |
| `HistoryOfProtocols.md` | 2 (both examples) | **→ Wiki** | `TypeTheory/HistoryOfProtocols.md` (`knowledge`); no stub (no real deps) |
| `WhenToUseAGADT.md` | 0 | **→ Wiki** | `TypeTheory/WhenToUseAGADT.md` (`knowledge`); no stub |
| `GADTImplementationNotes.md` | 8 (plans + learnings) | **→ Wiki** | `Optics/GADTImplementationNotes.md` (`knowledge`, `confidence: stale`) + **redirect stub** at old path |
| `BorrowedWitnessFeatures.md` | 3 (CHANGELOG, Plan2.10, Plan3.1) | **Reclassify** | Plan series (future plan draft) + **redirect stub** (Phase 4) |
| `BUILDING-DOCS.md` | 2 (README) | **Keep** | Contributor how-to; out of scope beyond a link check |

## Migrated-doc wiki targets

For the documents that move to the wiki, the namespace, page type, and `confidence`
frontmatter are fixed here (resolved against the live vault, Plan 3.6 OQ4):

| Document | Wiki page | Namespace | Page type | `confidence` | Stub? |
|---|---|---|---|---|---|
| `HistoryOfProtocols.md` | `TypeTheory/HistoryOfProtocols.md` | `TypeTheory` | `knowledge` | `high` | no |
| `WhenToUseAGADT.md` | `TypeTheory/WhenToUseAGADT.md` | `TypeTheory` | `knowledge` | `high` | no |
| `GADTImplementationNotes.md` | `Optics/GADTImplementationNotes.md` | `Optics` | `knowledge` | `stale` | yes |

A stub is left **only** where real inbound references must keep resolving
(Decision D5): `GADTImplementationNotes.md` (8 refs) and, in Phase 4,
`BorrowedWitnessFeatures.md` (3 refs). The two zero-dependency essays migrate
without a stub.

## Redirect-stub format (Decision D1)

A document that moves to the wiki is replaced at its old repo path by a 3–5 line
stub in exactly this form:

```markdown
# <Title> — moved to the wiki

This document now lives in the project wiki as a `knowledge` page:
**<published GitHub wiki URL>** (vault: `<Namespace>/<Page>.md`).

Kept as a redirect so existing references resolve. See also [[<Page>]].
```

This satisfies three constraints at once: inbound relative-path links still
resolve; the wiki's knowledge-preservation invariant is honoured (nothing is
deleted); and the root is decluttered (a stub is self-evidently a pointer, not
content to maintain).

## Link-check invariant

`.claude/scripts/check-doc-links.sh` proves no reference dangles. It scans tracked
`*.md` for relative `*.md` links and exits non-zero if any target is missing. It is
advisory in most phases but **blocking** in Phases 4–5, run immediately after each
stub is placed, to guarantee every inbound reference resolves to the stub before the
old document is removed.
