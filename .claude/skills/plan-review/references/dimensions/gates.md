# Phase gates + Exports phase

You are an independent plan reviewer. Assume nothing about conformance until verified. Do not edit
any files.

Run `git rev-parse --show-toplevel` for ROOT. Read:

1. the `plan-create` skill's `references/phase-gate.md` — project-specific tool names for each gate
   category
2. the plan file named in your prompt

For every code-writing phase, verify the checklist has one item from EACH of the five gate
categories (1 fast diagnostics, 2 full build, 3 format, 4 lint, 5 code-review), using the exact tool
names from `phase-gate.md`. Phases touching only docs/markdown omit categories 1-2 but must include
3-5. Phase 0 (Housekeeping) is exempt entirely. Flag every phase missing any gate category.

Then verify the "Exports, Docs, CHANGELOG" phase checklist includes ALL of: all new public symbols
have doc comments; key reference documents in CLAUDE.md's overview table updated to reflect current
API; new skills created (skill-creator) with CLAUDE.md updated if needed; `/meta:context-review` run
with all Must-fix items resolved; stale skill references removed from CLAUDE.md; CHANGELOG entries
verified for all prior phases with missing entries added; any overall-progress tables in
CHANGELOG.md updated; format/lint/code-review gate items.

An item legitimately N/A for this plan (e.g. no Swift symbols) is acceptable if the plan says so —
note it rather than flag it Must fix.
