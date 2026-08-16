---
name: markdown-review
description: This skill should be used when markdown files (plans, skills, wiki pages, docs, CLAUDE.md) have been written or modified, before creating a PR, when an existing plan or spec needs a prose-quality audit for its decision prose (architectural notes, decision log, open questions) without a recent modification, or when a deeper documentation review than the git-commit lint gate is wanted.
metadata:
  tier: pack
  pack: knowledge
  invocation: explicit
---

# Markdown Review

Reviews markdown files for style, terminology, link integrity, and prose quality.
Analogous to `/swift:code-review` for Swift and `/core:script-review` for bash — two
deterministic linters (structure, then prose), then a focused LLM pass.

The structural linter (`markdownlint-cli2`) also runs automatically in the
`vcs:git-commit` pre-flight, so nothing commits with style violations. The prose
linter (`vale`) is not yet in the commit gate — run it here. Invoke this skill
for the deeper terminology/link/prose pass: after writing docs, and before a PR.

## Invocation

```text
/knowledge:markdown-review [<path> ...]
```

With no paths, the deterministic linters (Step 1) default to the staged `.md`
set; the link and prose passes (Steps 3–4) apply to the same files.

---

## Step 1 — Deterministic linters

Run both deterministic linters — markdownlint (structure) and vale (prose) —
through the runner. With no arguments it lints the staged `.md` set; otherwise
it lints the files passed:

```bash
.claude/skills/markdown-review/scripts/run-linters.sh [<file.md> ...]
```

The runner applies `markdownlint-cli2 --fix` in place, re-verifies, then runs
vale. It exits non-zero on remaining markdownlint violations or any vale
error-level finding; vale warnings and suggestions print but do not fail the
run. Config: markdownlint in `.markdownlint.json` / `.markdownlint-cli2.jsonc`;
vale in `.vale.ini` with styles under `.vale/styles/InductiveKeyPath/`.

Re-stage any files the `--fix` pass rewrote. Non-fixable markdownlint violations
(a missing heading, a broken structure) must be fixed by hand.

If a linter is not installed, the runner notes it and continues; report the gap
as **Should fix** (`brew install markdownlint-cli2 vale`). The runner's contract
is covered by `tests/run-linters.bats`; run `tests/run-tests.sh` after changing it.

---

## Step 2 — Interpreting vale output

vale scope is tiered by path: canonical terminology is enforced on every `.md`;
plans add ambiguity/density checks; skill docs get the full strict set (also
imperative mood and lead-ins).

**Severity mapping:**

| vale level | Report as | Rationale |
|---|---|---|
| `error` (Terminology, AmbiguousRefs) | **Must fix** | Wrong optic/tool name or a reference an AI cannot resolve |
| `warning` (Filler, LeadIns, Wordiness) | **Should fix** | Low-density prose; correct but wasteful of context |
| `suggestion` (Imperative) | **Info** | Style preference for direct commands |

`Terminology` and `Wordiness` are substitution rules — the message names the
exact replacement. Apply substitutions directly; there is no `--fix`.

---

## Step 3 — Link and reference integrity

Always run the cycle pass on the reviewed set (D5 — review-only unless the live
graph is clean enough to promote to `vcs:git-commit`):

```bash
harness exec check-doc-links.sh --cycles [<file.md> ...]
```

A `CYCLE:` line is **Must fix** for the reviewed files.

Then run the section/file size gate (review-only; not a `vcs:git-commit` gate):

```bash
harness exec check-md-structure.sh [<file.md> ...]
```

A `SECTION:` or `FILE:` line is **Must fix** for the reviewed files (defaults 200 / 800,
overridable via `MAX_MD_SECTION_LINES` / `MAX_MD_FILE_LINES`). Then, for each file, verify
(the LLM pass — not covered by markdownlint):

| Check | Requirement | Blocking? |
|---|---|---|
| Relative links resolve | Every `[text](path)` and `[text](path#anchor)` points to a file that exists relative to the document | Must fix |
| Anchor targets exist | Every `#anchor` matches a heading in the target file (slugified) | Must fix |
| Table of contents accurate | If the file has a TOC, its entries match the actual headings | Should fix |
| No orphaned cross-references | `[[wiki-links]]` and `see PlanN.md` references name real targets | Should fix |

Resolve link paths against the document's own directory, not the repo root.

---

## Step 4 — LLM prose pass

Read each file and evaluate. Report findings as **Must fix**, **Should fix**, or **Info**.

### Accuracy

- Do statements about the code (file paths, symbol names, flags, commands) match
  reality? Verify anything the doc asserts about the codebase before trusting it.
- Are code fences labelled with the correct language for the content?

### Clarity and structure

- Is the heading hierarchy sensible (no skipped levels, single H1 intent)?
- Are sections focused, or is one section doing the job of three?
- Is there duplicated content that should be a single source of truth linked from
  both places?

### Consistency

- Does terminology match the rest of the project (e.g. "phase", "plan", optic
  names from `Vision.md`)?
- Do new docs follow the conventions of neighbouring docs (frontmatter, TOC
  presence, tone)?

---

## Reporting format

```text
File: plans/2026-07-09-prism-protocol-layer.md
markdownlint-cli2: PASS (0 violations)
vale: 1 error, 1 warning
Links: PASS
Prose: 1 Should fix

Must fix:
  - [vale] line 40: Ambiguous reference "this script" — name the exact script.

Should fix:
  - [vale] line 62: Remove lead-in "the following" — start with the action.
  - [links] line 88: TOC lists "## Rationale" but the section is titled
    "## Design rationale" — anchor #rationale will not resolve.

Info:
  - Consider splitting the 210-line "## Phases" section into per-phase subsections.
```

If no findings: "No findings."

---

## Out-of-scope findings

If the review notices issues in files **not** in the reviewed set, list them in a
separate `OUT-OF-SCOPE` section. Each entry must include:

```text
OUT-OF-SCOPE:
FILE: <path:line>
ISSUE: <description>
REASON: <why it should eventually be fixed>
OWNER: <person | role | plan slug>
RESOLUTION: <how to fix — prose>
HORIZON: next-session|next-plan|next-minor|next-major|open|unknown
```

File each finding that has full actionability via `/plan-lifecycle:issue-create` with `--owner`, `--resolution-path`,
and `--defer-horizon`. If OWNER, RESOLUTION, or HORIZON is `unknown`, include the finding in the
report as an informational note only — do not file it as a bug. Do not silently drop findings.

## Capture recurring corrections

If a finding here repeats one already corrected in an earlier review or session,
capture the underlying rule with `/meta:learning-capture` so it stops recurring.

## Portability

Each check degrades independently. The Step 1 runner skips whichever linter is
missing and continues; the link (Step 3) and LLM (Step 4) passes are
tool-independent and always run. Note any missing linter in the report.

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
