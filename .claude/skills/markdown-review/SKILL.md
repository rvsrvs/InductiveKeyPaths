---
name: markdown-review
description: This skill should be used when markdown files (plans, skills, wiki pages, docs, CLAUDE.md) have been written or modified, before creating a PR, or when a deeper documentation review than the git-commit lint gate is wanted.
---

# Markdown Review

Reviews markdown files for style, link integrity, and prose quality. Analogous to
`/code-review` for Swift and `/script-review` for bash — automated linter first,
then a focused LLM pass.

The deterministic linter (`markdownlint-cli2`) also runs automatically in the
`git-commit` pre-flight, so nothing commits with style violations. Invoke this
skill for the deeper link/prose pass: after writing docs, and before a PR.

## Invocation

```text
/markdown-review [<path> ...]
```

If no paths are provided, review all staged `.md` files:

```bash
git diff --cached --name-only --diff-filter=ACM | grep '\.md$'
```

---

## Step 1 — markdownlint-cli2

Run the linter on each file. Rule config lives in `.markdownlint.json`; runner
ignores live in `.markdownlint-cli2.jsonc`.

```bash
markdownlint-cli2 <file.md> ...
```

**Severity:**

- Any reported violation — **Must fix**. Blocks commit (the same gate runs in `git-commit`).

Many style rules auto-fix in place:

```bash
markdownlint-cli2 --fix <file.md> ...
```

Run `--fix`, re-stage rewritten files, then re-run without `--fix` to confirm zero
remaining violations. Non-fixable violations (e.g. a missing heading, a broken
structure) must be fixed by hand.

If `markdownlint-cli2` is not installed, report **Should fix: markdownlint-cli2
not installed** (`brew install markdownlint-cli2`) and continue to Step 2.

---

## Step 2 — Link and reference integrity

For each file, verify (the LLM pass — not covered by markdownlint):

| Check | Requirement | Blocking? |
|---|---|---|
| Relative links resolve | Every `[text](path)` and `[text](path#anchor)` points to a file that exists relative to the document | Must fix |
| Anchor targets exist | Every `#anchor` matches a heading in the target file (slugified) | Must fix |
| Table of contents accurate | If the file has a TOC, its entries match the actual headings | Should fix |
| No orphaned cross-references | `[[wiki-links]]` and `see PlanN.md` references name real targets | Should fix |

Resolve link paths against the document's own directory, not the repo root.

---

## Step 3 — LLM prose pass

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
File: plans/Plan3.md
markdownlint-cli2: PASS (0 violations)
Links: PASS
Prose: 1 Should fix

Must fix:
  (none)

Should fix:
  - [links] line 88: TOC lists "## Rationale" but the section is titled
    "## Design rationale" — anchor #rationale will not resolve.

Info:
  - Consider splitting the 210-line "## Phases" section into per-phase subsections.
```

If no findings: "No findings."

---

## Out-of-scope findings

If the review notices issues in files **not** in the reviewed set, list them in a
separate `OUT-OF-SCOPE` section and file each with `/log-bug` before concluding —
do not silently drop them.

## Capture recurring corrections

If a finding here repeats one already corrected in an earlier review or session,
capture the underlying rule with `/learning-capture` so it stops recurring.

## Portability

If `markdownlint-cli2` is unavailable, Steps 2–3 still run — the link and prose
checks are tool-independent. Note the missing linter in the report.
