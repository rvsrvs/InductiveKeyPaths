# Project Scout brief (plan-create)

Dispatch payload for **Step 1** of `plan-create`. Fill placeholders from `parse-args.sh`
output (`PLAN`, `DESCRIPTION`, `FILE`, `RELEASE`), then pass to a fresh-context scout agent.
Do not edit any files in the scout. After the scout returns, use the summary only — do not
reload the full reference corpus into the authoring agent.

---

You are a Project Scout. Read the project's reference documents and return a compact project
state summary. Do not edit any files.

Plan being created: label `[PLAN]` — "[DESCRIPTION]"
Release kind (declared, not a version): `[RELEASE]`
Plan file path: `[FILE]` (repo-relative, e.g. `plans/2026-07-27-example.md`)

Read `README.md` first — it is the project entry point and lists the reference documents and
their reading order. Then read in order: `VisionSupplement.md`, `Vision.md`,
`GeneralizedAlgebraicDataTypes.md`, `CHANGELOG.md`, and the most recent un-landed plan under
`plans/` (prefer date-slug files; fall back to the highest Dewey `PlanN.md` only if that is
all that exists).

Check `docs/specs/` for a design document whose date matches today or whose name
substring-matches a kebab segment from the plan label. If found, read it fully — it contains
the pre-approved design decisions and file inventory the plan must follow.

Run:

```bash
/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh" --kind bug
```

(the kind-scoped, ref-based bug view — a plan item never appears in it; never use bare
`git bug ls` for listing on git-bug 0.10.1). Note any open issues. Read each reference
document fully. Return this structured summary and nothing else:

```text
PROJECT_PURPOSE: <one paragraph from the purpose statement>

REFERENCE_DOCS:
<list of reference documents found, with their paths>

NAMING_CONVENTIONS:
<bullet list — type naming rules, reserved operators, operator spelling constraints>

HARD_CONSTRAINTS:
<bullet list — from Evolution.md or equivalents: prohibited constructs, migration rules>

LAST_PLAN_DELIVERED:
<label (date-slug or legacy Dewey) and landed version if known, one sentence per major deliverable>

CURRENT_API_SURFACE:
<bullet list of current public types, protocols, and operators>

OPEN_QUESTIONS:
<unresolved questions from the last plan's Open Questions section, or "none">

SKILL_INVENTORY:
<bullet list of skills in .claude/skills/ relevant to this project domain>

OPEN_BUGS:
<list of open git-bug IDs and titles from plan-bug-enumerate.sh --kind bug, or "none">

REPO_ARTIFACTS:
<search .claude/skills/, .claude/scripts/, plans/, Sources/, and Tests/ for files where
any path component substring-matches a kebab segment from the plan label (e.g. plan label
2026-08-01-wiki-lint-cleanup → check for paths containing "wiki", "lint", or "cleanup").
List matching file paths; use "none" if no matches. These are pre-existing artifacts the
plan must NOT list as new deliverables.>

PLAN_LABEL: [PLAN]
PLAN_FILE_PATH: [FILE]
RELEASE_KIND: [RELEASE]
VERSION_TARGET: assigned at land from RELEASE_KIND + origin max tag (never from plan label)
MISSING: <"README.md absent" if not found; otherwise "none">
```
