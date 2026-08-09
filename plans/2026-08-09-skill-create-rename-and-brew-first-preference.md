# Skill-Create Rename and Brew-First Preference

> **Release:** patch
> **Landed:** 0.4.12
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

Renames `skill-creator` to `skill-create`, aligning it with the verb-form convention every other action skill follows (`plan-create`, `issue-fix`, `skill-review`, etc.), and introduces a brew-first preference into the skill creation and review process. All 14 live reference locations are updated. No Swift source, `Package.swift`, or public API changes — this is a `.claude/`-only patch.

### Deliverables

| Artifact | Change |
|---|---|
| `.claude/skills/skill-create/` | Directory renamed from `skill-creator/` |
| `skill-create/SKILL.md` | Frontmatter `name:` + body self-reference |
| `skill-review/SKILL.md` | 3 prose references |
| `skill-review/references/criteria.md` | 3 references (2 file paths, 1 prose) |
| `skill-review/scripts/skill-signals.sh` | 1 comment line |
| `skill-graph/SKILL.md` | 1 prose reference |
| `skill-graph/references/skill-graph.md` | Node label + edge |
| `skill-graph/references/categories.md` | 1 table row |
| `session-refine/SKILL.md` | 1 invocation reference |
| `session-audit/SKILL.md` | 1 invocation reference |
| `plan-create/references/plan-template.md` | 2 references |
| `.claude/workflows/skill-review.js` | 3 path string literals |
| `.claude/workflows/session-refine.js` | 1 path string literal |
| `AGENTS.md` | 1 skill registry table row |
| `skill-create/SKILL.md` Step 2 | Brew-first audit callout + CLI lookup table added |
| `skill-review/references/rules/complexity.md` | Advisory brew-tool preference section appended |

### Unchanged behaviors

All skill-* skills continue to function identically after the rename — the harness resolves skills by directory name. `CHANGELOG.md`, `plans/*.md`, and `docs/specs/*.md` are intentionally not modified (historical records that correctly name what was done under the old name).

---

## Non-Goals

- No new signal key in `skill-signals.sh`
- No new rule family added to `criteria.md`, `skill-review.js`, or `RULE_FAMILIES`
- No retroactive brew-compliance audit of existing skills
- No changes to `CHANGELOG.md`, `plans/*.md`, or `docs/specs/*.md`
- No Swift source, `Package.swift`, or public API changes

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| A live reference in an obscure file is missed | Low | Phase 7 `grep -r "skill-creator" .claude/ AGENTS.md` confirms zero hits before final commit |
| skill-graph Mermaid node ID change breaks edge resolution | Low | `skill-signals.sh skill-create` in Phase 7 verifies `NAME_MATCHES_DIR=yes` |

---

## Global Constraints

- Bash-5 only — all scripts use `#!/opt/homebrew/bin/bash`; invoke with `/opt/homebrew/bin/bash`
- Scripting-language policy — no Python/Perl; JS harness-only
- No Swift source, `Package.swift`, or public API changes in any phase
- No pushing to `master`; no merging — maintainer merges; bot tags at land
- Historical files (`CHANGELOG.md`, `plans/*.md`, `docs/specs/*.md`) must not be modified

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Rename `skill-creator` → `skill-create` | `-or` suffix implies an actor; every other action skill uses a verb form | Keep `skill-creator`; rename to `skill-create` | `skill-create` — verb form, consistent with `plan-create`, `issue-fix`, `skill-review` |
| D2 | Brew-first as advisory in `complexity.md` | User preference for brew tools over custom scripts; wants light implementation | New enforceable rule family; advisory in existing rule; guidance-only in skill-create | Advisory section in `complexity.md` + authoring callout in `skill-create` — no new signal, no new rule family |

### D1 — Rename skill-creator → skill-create

Every other action skill uses a verb form: `plan-create`, `plan-review`, `issue-fix`, `skill-review`, `code-review`, etc. The name `skill-creator` uses the `-or` suffix, which denotes an actor rather than an action, and creates mild confusion in invocation prompts. The rename is purely mechanical: the harness resolves skill names from directory names, so renaming the directory is the authoritative change. All live reference locations (prose, path strings, Mermaid node labels) are updated across Phases 1–4.

### D2 — Brew-first as advisory in complexity.md

The skill creation process had no step asking "does a brew CLI already do this?" before scripting, and the review rules had no check for custom scripts that duplicate mature brew tools. Three options:

1. **New enforceable rule family** — adds `brew-preference` to `criteria.md` and `skill-review.js`; agents actively check each skill's `scripts/` during review. Maximum enforcement but adds harness complexity and a new signal.
2. **Advisory in `complexity.md`** — append to the existing complexity rule family (which already owns scriptability); report as Should-fix when duplication is clear; pure LLM judgment, no new signal.
3. **Authoring guidance only** — guidance in `skill-create/SKILL.md`, no review enforcement.

Option 2 was chosen: advisory in `complexity.md` plus authoring callout in `skill-create/SKILL.md` Step 2. This captures the preference at both the authoring gate and the review gate, without adding a new rule family or signal key.

---

## Architectural Notes

This plan introduces no new architectural constraints. All changes are string replacements and additive text in `.claude/` files. The skill harness, workflow runtime, and signal computation in `skill-signals.sh` are unaffected.

---

## Traceability

| Goal | Phase(s) | Key tasks | Verification |
|---|---|---|---|
| Rename `skill-creator` → `skill-create` | 1–4 | `git mv`; update frontmatter, prose, path strings | Phase 7: `grep -r "skill-creator" .claude/ AGENTS.md` → zero hits |
| Brew-first audit in `skill-create` | 5 | Step 2 callout + CLI table | Phase 7: callout and table present in SKILL.md Step 2 |
| Brew-first advisory in review | 6 | New section in `complexity.md` | Phase 7: section present; `check-rule-families-sync.sh` exits 0 |

---

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-0 | [x] complete |
| phase-1 | [x] complete |
| phase-2 | [x] complete |
| phase-3 | [x] complete |
| phase-4 | [x] complete |
| phase-5 | [x] complete |
| phase-6 | [x] complete |
| phase-7 | [x] complete |
| phase-8 | [x] complete |

---

## Phase `phase-0` — [x]

> **Depends on:** _none (root)_



---

## Phase `phase-1` — [x]

> **Depends on:** phase-0



---

## Phase `phase-2` — [x]

> **Depends on:** phase-1



---

## Phase `phase-3` — [x]

> **Depends on:** phase-2



---

## Phase `phase-4` — [x]

> **Depends on:** phase-3



---

## Phase `phase-5` — [x]

> **Depends on:** phase-4



---

## Phase `phase-6` — [x]

> **Depends on:** phase-5



---

## Phase `phase-7` — [x]

> **Depends on:** phase-6



---

## Phase `phase-8` — [x]

> **Depends on:** phase-7
