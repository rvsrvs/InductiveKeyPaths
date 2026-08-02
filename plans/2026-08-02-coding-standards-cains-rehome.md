# Coding Standards CAINS Rehome and Review Fixes

> **Release:** patch
> **Landed:** 0.3.29
> **Depends on:** 2026-08-02-skill-quality-dimensions-and-review-tooling (0.3.28)
> **Kind:** tooling — coding-standards skill only; no public API or `Package.swift` changes

---

## Overview

skill-review of `coding-standards` found foreign **CAINS / Compositional AI** residue,
Vale AmbiguousRefs/Imperative debt, collapsed tables, and an extractable capability probe.
This plan lands the remediation.

### Delivered vs. deferred

| | Prior | End state |
|---|---|---|
| Product names in standards | CAINS, CainsMacros/Syntax, Compositional AI | InductiveKeyPath / OpticsMacros / InductiveKeyPathSyntax / InductiveCasePathSyntax |
| Hub Step 1 | Inline grep/head Package.swift | `scripts/detect-project-capabilities.sh` |
| Vale on coding-standards tree | 11 errors / 4 imperative | Zero errors, zero imperative |
| Appendices | Stale foreign violation lists | IKP-oriented appendices |
| Hub leaf UNREFERENCED signal | Basename false positive | Unchanged (informational; progressive disclosure) |

### Unchanged behaviors

- Swift sources and Package.swift
- coding-standards progressive-disclosure hub model

---

## Non-Goals

- Fixing skill-signals basename matching for hub skills
- Full prose rightsizing of every long reference chapter

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Missed CAINS string | Low | `rg -i CAINS` over skill tree at land |

---

## Global Constraints

- Brew bash 5 for scripts
- Never push `master`; never merge as Claude

---

## Phases at a Glance

| # | Title | Delivers |
|---|---|---|
| 1 | Rehome + review fixes | CAINS removal, detect script, tables, Vale clean |
| 2 | Commit & Tag | Land-prep; PR; version at land |

---

## Decision Log

| ID | Decision | Context | Options | Outcome |
|---|---|---|---|---|
| D1 | Map CainsMacros → OpticsMacros | Package reality | Keep generic names | Live Package.swift target names |

### D1 — Live target names

Standards prose must name `OpticsMacros`, `InductiveKeyPathSyntax`, and
`InductiveCasePathSyntax` so agents do not invent foreign modules.

---

## Phase 1 — Rehome and review fixes

### Goal

Remove all CAINS residue and apply coding-standards skill-review Should-fixes.

### Checklist

- [x] CAINS / Compositional / Cains* purged under coding-standards
- [x] `detect-project-capabilities.sh` + SKILL Step 1
- [x] Exception process, QuickReference, RevisionHistory, Appendices
- [x] Macro overview / syntax org / Embedded prose Vale-clean
- [x] skill-signals: `VALE_ERRORS=0`, `VALE_IMPERATIVE=0`
- [x] Commit on `wt/slot4` (`22e22fa1`)

---

## Phase 2 — Commit & Tag

### Goal

Patch land: land-prep prospective version, merge-ready PR. Tag at land.

### Checklist

- [ ] Working tree clean after land-prep squash
- [ ] Plan-final PR open
- [ ] No release tag on feature branch
