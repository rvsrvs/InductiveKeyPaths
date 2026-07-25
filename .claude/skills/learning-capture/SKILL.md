---
name: learning-capture
description: This skill should be used when a correction or non-obvious lesson surfaces during implementation or review that would otherwise be repeated in a later session.
metadata:
  type: skill
allowed-tools: [Bash]
---

# Learning Capture

Record a durable lesson so a mistake is not repeated. Lessons accumulate in
`.claude/learnings.md`; a lesson that recurs is escalated to a hard rule in
`CLAUDE.md` and pruned. This closes the compounding-context loop: each session
reads prior lessons, and every repeated mistake sharpens the standing rules.

## Invocation

```text
/learning-capture "<lesson>" [tag]
```

- `<lesson>` — one action-oriented sentence, imperative where possible
  ("Declare the concrete expansion type in `#inductive`", not "macros are tricky").
- `tag` — optional: `build` · `api` · `test` · `process` · `design` · `tooling` (default `general`).

## What counts as a lesson

Capture only what would change future behavior and is not already recorded elsewhere:

- ✅ A convention discovered the hard way (e.g. "`some Protocol` returns are illegal in freestanding macros — declare the concrete type").
- ✅ A correction the user has now made more than once.
- ✅ A non-obvious build or tooling gotcha.
- ❌ Historical phase state, PR URLs, or fix recipes — those belong in git.
- ❌ One-off facts with no bearing on future work.
- ❌ Anything already stated in `CLAUDE.md`, `coding-standards`, or a skill body.

One line only. Dense paragraphs get skipped; one-liners get read.

## Execution

Run the deterministic capture script — it owns the entry format and recurrence
detection:

```bash
bash .claude/skills/learning-capture/scripts/capture.sh "<lesson>" [tag]
```

Report the script's `CAPTURED:` line to the user.

## Escalate on recurrence

If the script exits with a `RECURRENCE:` message (exit code 2), the lesson was
already recorded — capturing it a second time is the signal to promote it:

1. Add it as a hard rule to the most specific standing document: `CLAUDE.md`
   for a project-wide rule, or the relevant skill / `coding-standards` entry.
2. Delete the matched line (the script printed it) from `.claude/learnings.md`.

Escalation is what keeps `learnings.md` small — it is a staging area, not an archive.

## Reading learnings

`.claude/learnings.md` is referenced from `CLAUDE.md` and should be consulted at
the start of implementation work. The `context-review` skill audits it for bloat
and for recurrences that were never escalated.
