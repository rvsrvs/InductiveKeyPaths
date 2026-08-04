# skill-review: Split criteria.md into per-rule-family files

**Date:** 2026-08-04
**Status:** Approved — ready for plan-create

---

## Background

`skill-review` currently has one monolithic reference file (`references/criteria.md`) that
contains all nine enforceable rule families. The deep-mode workflow runs nine parallel agents,
and each agent reads the full ~800-line criteria file before focusing on its one assigned
family (~90 lines). This is a 9x context overload per agent, compounded across all nine
concurrent agents.

The structure also violates the bundled-resource focus rule: criteria.md fuses ≥3 concerns
into a single file (Group C caught this in the self-review on 2026-08-04). The `fast-briefs/`
directory already demonstrates that per-family separation is workable — those five files prove
the pattern — but they are a derived layer duplicating criteria.md content rather than the
source.

---

## Goals

- Each deep-mode agent loads only its own rule family (~90 lines) instead of all nine (~800).
- `criteria.md` satisfies the bundled-resource focus rule (one concern, navigates to details).
- Rule content lives in exactly one place per family; editing a rule touches one file.
- The commit gate stays fast and zero-LLM-cost.
- Fast mode (five-group parallel agents) is retired; a single workflow-backed mode replaces it.

---

## Design Decisions

| Decision | Choice | Rationale |
|---|---|---|
| Fast mode retirement | Yes — delete it | Fast mode was the only consumer of the five briefs; the `--deep` workflow is the right shape; fast mode's value came from the commit gate, which moves to signals-only |
| Commit gate | `skill-signals.sh` only | Zero LLM cost; catches all mechanical violations (structure, SDO format, word count, step numbering); LLM review happens at PR time via the workflow |
| criteria.md fate | Thin index | Retains the two-vocabulary table and a navigation row per rule family; rule content moves entirely to rule files |
| Rule file layout | `references/rules/<key>.md` | Keys match `RULE_FAMILIES` entries in the workflow; filenames are the sync surface; no numbering |
| fast-briefs fate | Delete all five | No consumers after fast mode retires; keeping them would trigger an unreferenced-resource Must-fix |

---

## New File Layout

```text
.claude/skills/skill-review/
  SKILL.md                          ← simplified (no fast/deep mode section)
  references/
    criteria.md                     ← thin index: two-vocab table + 9 link rows
    rules/
      structure.md                  ← §Structure content from current criteria.md
      sdo.md                        ← §Description (SDO)
      body-style.md                 ← §Body style
      body-content.md               ← §Body content
      interface.md                  ← §Interface over examples
      resources.md                  ← §Bundled-resource focus and altitude
      graphy-ness.md                ← §Workflow shape (graphy-ness)
      complexity.md                 ← §Complexity (scriptability + decomposition)
      verification-trigger.md       ← §Verification-trigger reliability
    fast-briefs/                    ← DELETED (group-a through group-e)
  scripts/
    skill-signals.sh                ← unchanged
    check-rule-families-sync.sh     ← updated (see below)
    decision-signals.sh             ← unchanged
    refresh-graph.sh                ← unchanged
    vale-signals.sh                 ← unchanged
  workflows/
    skill-review.js                 ← updated (see below)
    skill-review.rhai               ← updated (see below)
```

---

## Component Changes

### `references/criteria.md` — thin index

Rewritten to contain only:

1. The two-vocabulary table (quality dimensions vs. enforceable rules).
2. The "Assume nothing…" and "Standard references to load first" preamble (kept as-is —
   this context still matters for agents reading the index before deciding which rule file
   to load).
3. A navigation table:

   | Rule family | File |
   |---|---|
   | Structure | `references/rules/structure.md` |
   | Description (SDO) | `references/rules/sdo.md` |
   | Body style | `references/rules/body-style.md` |
   | Body content | `references/rules/body-content.md` |
   | Interface over examples | `references/rules/interface.md` |
   | Bundled-resource focus and altitude | `references/rules/resources.md` |
   | Workflow shape (graphy-ness) | `references/rules/graphy-ness.md` |
   | Complexity (scriptability + decomposition) | `references/rules/complexity.md` |
   | Verification-trigger reliability | `references/rules/verification-trigger.md` |

4. A footer note: "To change any rule threshold, edit the relevant `references/rules/*.md`
   file. Keep `RULE_FAMILIES` in `.claude/workflows/skill-review.js` and
   `.grok/workflows/skill-review.rhai` in lockstep with the filenames here (verified by
   `scripts/check-rule-families-sync.sh`)."

The signals-key reference table stays in `criteria.md` — agents load it once and it
applies to all families equally.

### `references/rules/*.md` — rule files

Each file contains exactly one rule family extracted verbatim from the current `criteria.md`:

- The `##` section heading (e.g., `# Structure` — no `##` since it is now the root heading).
- All body content: tables, prose, subsections, severity thresholds.
- The signals relevant to the family (cross-referenced from the criteria.md signals table).

No agent dispatch instructions are embedded. These are pure rule reference documents.

The "Semantic matching precision" sub-rule added in PR #149 lives in `sdo.md` as a `##`
subsection.

### `references/fast-briefs/` — deleted

All five files (`group-a-structure-sdo.md` through `group-e-verification.md`) are removed.
`SKILL.md` no longer references them.

### `SKILL.md` — simplified

The "Fast mode (default)" and "Deep mode (--deep)" sections are replaced by a single
invocation section:

```markdown
## Invocation

Run the signals script, then invoke the skill-review workflow:

1. Capture signals:
   SIGNALS=$(/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/skills/skill-review/scripts/skill-signals.sh" <name-or-path>)

2. Invoke the workflow:
   Workflow({ name: 'skill-review', args: { target: '<name-or-path>' } })
```

The `--deep` flag is retired. There is one mode.

The harness-detection block (`detect-agent-harness.sh` → dispatch to `.claude/workflows/` vs
`.grok/workflows/`) is preserved verbatim inside the Invocation section — it selects the right
workflow file based on the active host, unchanged.

The "Review criteria" section at the bottom is updated to point to `references/criteria.md`
(thin index) and `references/rules/` (per-family files) rather than to the monolithic
`criteria.md`.

### `skill-review.js` (and `.rhai`) — per-rule file loading

The review agent prompt changes from:

```js
`Read <ROOT>/.claude/skills/skill-review/references/criteria.md — the full criteria.\n`
```

to:

```js
`Read <ROOT>/.claude/skills/skill-review/references/rules/${d.key}.md — the rule for "${d.title}".\n`
```

Each agent reads only its rule file. Before fanning out, the workflow reads the preamble
sections from `criteria.md` (the two-vocabulary table and signals-key reference table) and
injects their text at the top of each agent's prompt string directly, so agents retain the
vocabulary guard without re-reading the full file.

The `RULE_FAMILIES` list is unchanged — keys become the filenames.

### `scripts/check-rule-families-sync.sh` — file-existence sync check

The current check compares `##` headings in `criteria.md` against `RULE_FAMILIES` titles in
the workflow. After the split, there are no `##` headings to grep. New check:

1. Extract `RULE_FAMILIES` keys from `skill-review.js` (the `key:` fields).
2. For each key, assert `references/rules/<key>.md` exists.
3. Assert no extra files exist in `references/rules/` beyond the expected set.
4. Report: `OK: 9 rule files in lockstep` or list mismatches.

The `.rhai` workflow's `rules` list is checked with the same file-existence approach: extract
keys from `.grok/workflows/skill-review.rhai` and assert the corresponding
`references/rules/<key>.md` files exist.

### `tests/check-rule-families-sync.bats` — test rewrite

The existing bats tests assert the `##`-heading contract (grep headings from `criteria.md`,
compare to RULE_FAMILIES titles). After the split there are no `##` headings to grep, so all
current tests will fail. The test file is rewritten to cover the new file-existence contract:

1. All nine expected rule files exist under `references/rules/`.
2. No extra `.md` files exist in `references/rules/`.
3. The `check-rule-families-sync.sh` script exits 0 on a well-formed state and non-zero when a
   rule file is missing.

The test fixture (if any) is updated to use a temporary `references/rules/` tree rather than a
temporary `criteria.md` with `##` headings.

### Commit gate — signals-only

The `git-commit` skill Step 9 currently invokes the `skill-review` skill (fast mode). After
this refactor, Step 9 is changed to invoke `skill-signals.sh` directly instead. It exits
non-zero if any of these signal values indicate a violation:

- `FRONTMATTER_PRESENT=no`
- `NAME_MATCHES_DIR=no`
- `DESCRIPTION_PRESENT=no`
- `DESC_THIRD_PERSON=no`
- `DESC_NUANCE_HITS > 0`
- `DESC_CHARS > 500`
- `BODY_WORDS > 3000`
- `STEP_SEQUENCE_OK=no`
- `UNREFERENCED_RESOURCES` non-empty
- `VALE_ERRORS > 0`

This replaces the LLM-based gate with an instant deterministic check. LLM review happens at
PR time via the workflow.

---

## What Does Not Change

- `skill-signals.sh` signal contract — all KEY=VALUE outputs, all thresholds.
- `RULE_FAMILIES` list in the workflow (keys and titles).
- Verdict format (`Ready / Needs fixes / Needs redesign`).
- Finding schema (`{priority, item, location}`).
- Synthesis step logic.
- `decision-signals.sh`, `refresh-graph.sh`, `vale-signals.sh`.
- The new checks added in PR #149 (the Semantic matching precision sub-rule in SDO and the
  Informational `version:`/`date:` row in Structure) — they live in `sdo.md` and
  `structure.md` respectively.

---

## Success Criteria

- [ ] `check-rule-families-sync.sh` reports `OK: 9 rule files in lockstep`.
- [ ] `/skill-review code-review` completes and returns a verdict (smoke test).
- [ ] `references/criteria.md` word count < 200 words (thin index verified).
- [ ] No file in `references/fast-briefs/` exists.
- [ ] The commit gate (signals-only) exits non-zero on a skill with a known violation
      (e.g., description not starting with "This skill should be used when").
- [ ] Group C no longer fires on `criteria.md` itself (single-concern index passes the rule).
- [ ] `tests/check-rule-families-sync.bats` passes against the new file-existence check.

---

## Out of Scope

- Changes to `skill-creator` (four quality dimensions vocabulary stays there).
- Changes to `skill-signals.sh` thresholds or signal keys.
- The `.grok/` workflow `.rhai` file — updated in lockstep with `.js` but no Grok-specific
  behaviour changes.
- The two Informational bugs filed during the PR #149 verify pass (76268ed, f64a157) — those
  address vocabulary wording in the new sub-rules and are independent of this refactor.
