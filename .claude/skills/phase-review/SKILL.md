---
name: phase-review
description: This skill should be used when a committed phase needs to be verified against the plan before it is recorded as done.
allowed-tools: [Agent, Read, Bash, mcp__xcode-tools__RunAllTests]
---

# Phase Review

Verifies that a single committed phase delivered exactly what was planned.

## Invocation

```bash
/phase-review PLAN-PHASE
# e.g. /phase-review 2.5-3
# Parse with: bash .claude/skills/phase-implement/scripts/parse-args.sh <args>
```

## Inputs (read before any check)

```bash
git diff HEAD~1 HEAD --name-only   # files changed by this commit
git diff HEAD~1 HEAD --stat        # change summary
```

Read Phase N's **Steps** and **Checklist** sections from `plans/PlanN.md`.

---

## Check 1 — Scope

For each file in `--name-only` output, determine whether it can be traced to the phase's Steps text.

**Always exempt** (post-flight artifacts automatically updated by `phase-implement`):

- `plans/PlanN.md`
- `CHANGELOG.md`
- `.claude/progress/PlanN.md`

Classification:

- **blocking** — changed file has no traceable justification anywhere in Steps
- **warning** — file is tangentially related but not explicitly named in Steps

---

## Check 2 — Completeness

First verify the commit under review is for this phase:

```bash
git log --oneline -1   # message must reference "Phase N" for this plan
```

- **blocking** — commit message does not reference Phase N (the wrong commit is being reviewed; the phase was likely never committed)

Read the phase's Checklist from `plans/PlanN.md`.

- **warning** — any item still `[ ]` (the commit is ground truth; an unchecked box means the agent forgot to tick it, not that the work is missing — verify with artifact spot-check below)

Spot-check three checklist items that ARE marked `[x]`: for each, open the file(s) that would satisfy the item and verify the artifact exists.

- **blocking** — artifact claimed by a `[x]` item is absent from the code

---

## Check 3 — Test validity

Run `RunAllTests` (all targets). Any test failure is immediately **blocking** with `category: "test-failure"`.

For each test file in the diff, read it and classify:

- **blocking** — entire file has zero assertions, or all test methods disabled (`#if false`, `.skip()`)
- **warning** — individual test method has zero assertions, or assertion of the form `XCTAssertTrue(true)` / `XCTAssertEqual(x, x)` (vacuous)

---

## Check 4 — Macro coding standards (conditional)

```bash
MACRO_FILES=$(bash .claude/skills/phase-review/scripts/find-macro-impl-files.sh)
```

If `$MACRO_FILES` is empty, skip. Otherwise spawn a single Agent using the brief at
`.claude/skills/phase-review/references/macro-review-brief.md`, substituting `$REPO`
(`git rev-parse --show-toplevel`) and `$MACRO_FILES` for their placeholder values.

Append every finding the Agent returns into the main `findings` array.

---

## Verdict rule

`verdict: "FAIL"` if any finding has `severity: "blocking"`. Otherwise `verdict: "PASS"`.
Warnings are included in `findings` but do not affect the verdict.

**Fail-closed.** The verdict is fail-closed: if any check cannot be completed — a required
input is missing, `RunAllTests` cannot run to completion, or an artifact spot-check cannot be
resolved — emit `verdict: "FAIL"` with a `blocking` finding describing the unverifiable check.
Never emit `PASS` for a check that did not run: absent positive proof, the outcome is
FAIL, not silence. See `coding-standards` → `references/17-WorkflowRouteDiscipline.md` §17.3.

---

## Output (REVIEW_SCHEMA)

```json
{
  "verdict": "PASS",
  "findings": [
    {
      "category": "scope",
      "severity": "blocking",
      "description": "Sources/Foo/Bar.swift changed but not mentioned in Phase Steps",
      "file": "Sources/Foo/Bar.swift",
      "evidence": "git diff --name-only: Sources/Foo/Bar.swift"
    }
  ]
}
```

---

## Extensibility note

The check list is a living catalogue. New checks receive the next sequential number and are appended to the end of the check list.
