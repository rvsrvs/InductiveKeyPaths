# skill-review criteria split: design

> **Release:** patch
> **Landed:** 0.3.36
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

## Overview

`skill-review` currently reads a monolithic `references/criteria.md` (~800 lines, nine
rule families) in every deep-mode agent, even though each agent only needs its ~90-line
family. This plan splits `references/criteria.md` into nine per-family reference documents, retires fast
mode (and its `fast-briefs/` directory), replaces the LLM-backed commit gate with a
deterministic signals-only check, and extracts the Vale integration from
`skill-signals.sh` into a dedicated `vale-signals.sh`. Along the way it resolves five
open skill-review bugs (vocabulary definitions, a missing anti-pattern, and accumulated
fast-mode signals debt) and closes seven plan-implement STOP bugs as Phase 0 housekeeping.

### Delivered vs. deferred

| | Prior plan end state | This plan end state |
|---|---|---|
| skill-review modes | Fast mode (5 parallel agents, default) + deep mode (`--deep`) | Single workflow mode; fast mode retired |
| `criteria.md` | Monolithic ~800-line file, 9 families | Thin index (<200 words) + navigation table; rule content in `references/rules/` |
| Commit gate (Step 9) | LLM-backed: full skill invocation | Deterministic: `skill-signals.sh` exit codes only |
| Vale integration | Embedded in `skill-signals.sh` | Extracted to `vale-signals.sh`; `skill-signals.sh` delegates |
| `fast-briefs/` | 5 group files (group-a through group-e) | Deleted |

### Unchanged behaviors

- `skill-signals.sh` signal keys, exit semantics, and all thresholds.
- `RULE_FAMILIES` list (keys and titles) in `skill-review.js` and `skill-review.rhai`.
- Verdict format (`Ready / Needs fixes / Needs redesign`) and finding schema.
- `decision-signals.sh`, `refresh-graph.sh` outputs, synthesis step logic.
- All downstream consumers of `skill-signals.sh` outputs (key=value contract unchanged).

---

## Non-Goals

- No changes to `skill-creator` quality dimensions vocabulary.
- No changes to `skill-signals.sh` signal keys or numeric thresholds.
- No changes to verdict format, finding schema, or synthesis step logic.
- No Swift source changes; no `Package.swift` changes.
- No Grok-specific behaviour changes to the `.rhai` workflow (updated in lockstep only).
- Vocabulary bugs 76268ed and f64a157 are fixed within the rule files themselves; no `skill-creator` changes.

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Preamble injection (two-vocabulary table + signals table extracted from `criteria.md` and prepended to each agent prompt) produces malformed prompts or breaks the verdict format | Med | Phase 4 gate includes a live smoke test: `/skill-review git-commit` must return a valid verdict before the phase is marked done |
| `check-rule-families-sync.sh` rewrite scope creep: extracting key-field patterns from both `.js` and `.rhai` may be harder than expected | Low | Phase 4 gate asserts `check-rule-families-sync.sh` exits 0 before marking done; fallback: file-list approach if regex extraction is intractable |
| `vale-signals.sh` extraction breaks callers that invoke Vale via `skill-signals.sh` indirectly | Low | Phase 3 Step 1 audits all scripts for direct Vale calls before extraction; output contract is preserved verbatim |

---

## Global Constraints

- Brew bash-5 only (`#!/opt/homebrew/bin/bash`) on all shell scripts — no stock `/bin/bash`, no zsh, no Python/Perl.
- Scripting-language policy enforced by `check-scripting-language-policy.sh` at commit time.
- `plans/INDEX.md` never staged on feature branches — master-only post-merge fill.
- No leftover `<!-- -->` template placeholders in this plan file at commit time.

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Fast mode retired | Fast mode was the sole consumer of the five briefs; context overload 9× per agent | Keep fast mode; retire it | Retired: `--deep` workflow is the canonical invocation; one mode removes split maintenance burden |
| D2 | Commit gate: signals-only | LLM gate adds latency and cost at every commit touching a skill | Keep LLM gate; use signals-only; hybrid | Signals-only: zero LLM cost; catches all mechanical violations; deep review stays at PR time |
| D3 | criteria.md as thin index | Monolithic file violates bundled-resource focus rule; 9× context overload per agent | Keep monolithic; split into rule files + thin index | Thin index: navigation-only; rule content lives once per family in `references/rules/` |
| D4 | Rule file layout | Keys must be a stable sync surface between the filesystem and workflow | Numbered files; slug files; kebab keys matching `RULE_FAMILIES` | Kebab keys: filenames ARE the sync surface; `check-rule-families-sync.sh` verifies lockstep |
| D5 | Preamble injection site | Agents need the two-vocabulary table to avoid false positives | Embed in each rule file (duplication); inject at workflow level | Workflow level: preamble extracted once, prepended to each agent prompt string in `.js`/`.rhai` |
| D6 | Vale extraction | `skill-signals.sh` mixes 6 signal families; Vale is a separable concern | Leave mixed; extract to `vale-signals.sh` | Extracted: `skill-signals.sh` delegates; callers unaffected; test surface clearer |
| D7 | .js/.rhai update coupling | Drift between the two workflow files causes silent inconsistency | Update separately; update in lockstep | Lockstep: same phase, `check-rule-families-sync.sh` gates both before phase is done |
| D8 | Bats test rewrite timing | Old tests grep `##` headings that disappear when `criteria.md` is thinned | Rewrite first; rewrite last; rewrite in same phase as rule-file creation | Same phase: tests pass at the phase-gate boundary; no window where all tests fail |

### D1 — Fast mode retired

Fast mode dispatched five parallel agents, each reading one of five "brief" files
(`fast-briefs/group-a-structure-sdo.md` through `group-e-verification.md`). These briefs
duplicated content from `criteria.md` rather than replacing it, and they did not cover all
nine rule families. Retiring fast mode and introducing per-family rule files gives a single
invocation path: one agent per rule family, reading exactly its own rule file. The brief files
are deleted; the commit gate moves to `skill-signals.sh`, which provides zero-latency
mechanical checks without any LLM call.

### D2 — Commit gate: signals-only

The LLM-backed gate (Step 9 in `git-commit`) invoked the full `skill-review` skill on any
staged `SKILL.md`. With fast mode gone, this gate was the last consumer of that fast path.
Replacing it with `skill-signals.sh` exit codes retains all structural checks (frontmatter,
name match, description format, word budget, step sequence, unreferenced resources, vale
errors) at zero cost per commit. Deep review — threshold violations, interface quality,
complexity — remains at PR time via the workflow, amortised over the full diff.

### D3 — criteria.md as thin index

The Group C bundled-resource focus rule (which `criteria.md` itself encodes) requires each
reference file to have a single clear concern. The monolithic `criteria.md` fused nine
distinct rule families, the two-vocabulary table, and the signals key reference into one
file. As a thin index, `criteria.md` retains only the vocabulary table, the signals key, and
a navigation row per rule family. Rule content lives once in `references/rules/`. Editing a
rule touches one file. No agent reads content it does not need.

### D4 — Rule file layout: `references/rules/<key>.md`

The key for each rule file is taken directly from the `RULE_FAMILIES` array in
`skill-review.js` (e.g. `structure`, `sdo`, `body-style`). The filename IS the sync surface.
`check-rule-families-sync.sh` asserts: (a) every key has a corresponding `.md` file, and
(b) no extra `.md` files exist in `references/rules/`. No numbering: keys are stable
identifiers, not ordinals.

### D5 — Preamble injection at workflow level

Each rule file contains only its rule content. The two-vocabulary table and signals key
reference — shared context all nine agents need — are NOT duplicated into nine rule files.
Instead, the workflow reads the preamble sections from `criteria.md` once and prepends their
text to each agent's prompt string before dispatching. This avoids duplication and ensures
that updating the vocabulary table propagates automatically. The top risk is malformed prompt
injection; the Phase 4 smoke test guards against it.

### D6 — Vale extracted to `vale-signals.sh`

`skill-signals.sh` currently mixes six signal families (frontmatter, name-match, description
format, step sequence, resource inventory, Vale prose). Vale is a distinct concern with its
own config (`.vale.ini`, `styles/`), invocation pattern, and error categorisation. Extracting
it to `vale-signals.sh` follows the same pattern as `decision-signals.sh`. `skill-signals.sh`
delegates via a subprocess call, keeping its output contract unchanged.

### D7 — `.js` and `.rhai` updated in lockstep

The JavaScript workflow (`.claude/workflows/skill-review.js`) and the Rhai workflow
(`.grok/workflows/skill-review.rhai`) implement the same logic for two different harnesses.
Updating them in separate phases creates a drift window that `check-rule-families-sync.sh`
will catch as an error. Updating both in Phase 4 and running the sync check before closing
the phase eliminates that window entirely.

### D8 — Bats tests rewritten in the same phase as rule-file creation

The current bats suite asserts the `##`-heading contract (grep headings from `criteria.md`,
compare to `RULE_FAMILIES` titles). After extraction, `criteria.md` has no `##` headings. If
the rewrite were deferred, Phase 1's gate would fail its own test suite. Rewriting in Phase 1
(file-existence contract: assert 9 expected files exist, no extras) means the suite is green
the moment the rule files are created.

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
