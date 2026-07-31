# Forest-ingest contracts — pure classifier + write path

> **Status:** contracts (this land)
> **Date:** 2026-07-31
> **Plan:** `2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills` Phase 2
> **Classifier:** `.claude/skills/wiki-maintenance/scripts/wiki-forest-classify.sh`
> **Matrix source:** `docs/specs/wiki-federation-page-map.md` → **Routing rules applied**

---

## 1. Purpose

Lock a **pure, fixture-testable** destination classifier and a **write-path table** so
`wiki-ingest` does not re-encode the forest matrix only in skill prose, and so non-IKP
destinations have a concrete on-disk target (staging) without live multi-wiki publish.

---

## 2. Registry vocabulary (runtime)

| Name | Path | Role |
|---|---|---|
| **Canonical** | `.claude/wiki-forest/canonical/wiki-forest.json` | In-repo artifact |
| **Cache (runtime)** | `.claude/wiki-forest/wiki-forest.json` | Gitignored; install via `wiki-forest-sync.sh --cache-only` |
| **Absent cache** | — | Skill uses **single-wiki fallback with warning** (not hard fail). Canonical-only presence is **not** enough for the skill gate. |

Classifier itself does **not** read the cache (pure). Cache presence is a **skill-level** gate.

---

## 3. Classifier interface

```bash
/opt/homebrew/bin/bash .claude/skills/wiki-maintenance/scripts/wiki-forest-classify.sh \
  [--text TEXT] [--namespace NS] [--tags TAGS]
```

| | |
|---|---|
| **Stdout** | Exactly one of `TypeTheory` · `Tooling` · `Brain` · `IKP` · `REVIEW` |
| **Exit** | `0` success · `2` usage error |
| **I/O** | No network, no wiki reads/writes |
| **Fixtures** | `.claude/skills/wiki-maintenance/tests/wiki-forest-classify.bats` |

### 3.1 Inputs

| Flag | Meaning |
|---|---|
| `--text` | Free-text summary of the source (title + abstract-level concern) |
| `--namespace` | Optional vault namespace or path hint (`TypeTheory/…`, `People/…`, `Optics/…`) |
| `--tags` | Optional tag string (space/comma separated) |

### 3.2 Namespace hard rules (from page-map)

| Namespace top segment | Destination |
|---|---|
| `TypeTheory/` | TypeTheory |
| `Tooling/` | Tooling |
| `People/` | Brain |
| `Optics/` | TypeTheory unless IKP design/impl keywords → IKP (conflict → REVIEW) |
| `Content/`, `Reference/`, `Learning/` | Keyword split (below); default TypeTheory if no hit |
| `Brain/` / `IKP/` | Brain / IKP |

### 3.3 Keyword extras (new-source free text)

Implemented as case-insensitive substrings in the classifier (not the 199-row migration
inventory). Illustrative sets:

| Class | Example signals |
|---|---|
| **IKP** | InductiveKeyPath, `#inductive`, `@GADT`, `@Prism`, IKP design/impl, `Sources/Inductive` |
| **Tooling** | Claude Code, DSPy, LangGraph, skill-self-play, verification loop, agent harness, `.claude/skills` |
| **Brain** | `People/`, forest hub, wiki-forest registry, biography |
| **TypeTheory** | type theory, Yoneda, profunctor optics, HoTT, ownership manifesto, existential types |

**Conflict:** two or more of {IKP, Tooling, Brain} → **REVIEW**.  
**Empty inputs:** **REVIEW**.  
**Explicit review markers:** `⚠ review`, `needs review`, `#review` → **REVIEW**.  
**No signals (free text only):** **REVIEW** (do not guess).

---

## 4. Write path (locked — plan D6)

| Destination | Write target |
|---|---|
| `IKP` | Local vault `$ROOT/wiki` (project wiki) |
| `TypeTheory` / `Tooling` / `Brain` | Package staging `.claude/wiki-forest/staging/<Destination>/` (same layout as migrate); maintainer publish still via runbook |
| `REVIEW` | **No write**; report for human |

Provenance on staging pages follows federation migrate conventions when the skill creates
files (`migrated-from` / ingest notes as needed).

---

## 5. Skill gate (missing cache)

When `.claude/wiki-forest/wiki-forest.json` is **absent**:

1. Emit a **warning** that forest routing is unavailable.
2. Fall back to **single-wiki** path: write only to `$ROOT/wiki` (legacy behavior).
3. Do **not** hard-fail the ingest.

When cache is **present**, invoke `wiki-forest-classify.sh` and honor the write path table.

---

## 6. Non-Goals

- Grounded / quality-gate ingest (`docs/specs/2026-07-29-grounded-ingest-design.md`).
- Live maintainer publish of staging trees.
- Replacing page-map migration inventory rows (classifier is for **new** sources).

---

## 7. Verified by

```bash
bats .claude/skills/wiki-maintenance/tests/wiki-forest-classify.bats
```

Covers TypeTheory / Tooling / Brain / IKP / REVIEW.
