---
name: phase-review
description: This skill should be used when a committed phase needs to be verified against the plan before it is recorded as done.
allowed-tools: [Agent, Read, Bash, mcp__xcode-tools__RunAllTests]
---

# Phase Review

Verifies that a single committed phase delivered exactly what was planned.

## Invocation

```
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

Read the phase's Checklist from `plans/PlanN.md`. Every item must be `[x]`.

- **blocking** — any item still `[ ]`

Spot-check three checklist items: for each, open the file(s) that would satisfy the item and verify the artifact exists.

- **blocking** — artifact claimed by a `[x]` item is absent from the code

---

## Check 3 — Test validity

Run `RunAllTests` (all targets). Any test failure is immediately **blocking** with `category: "test-failure"`.

For each test file in the diff, read it and classify:
- **blocking** — entire file has zero assertions, or all test methods disabled (`#if false`, `.skip()`)
- **warning** — individual test method has zero assertions, or assertion of the form `XCTAssertTrue(true)` / `XCTAssertEqual(x, x)` (vacuous)

---

## Check 4 — Macro coding standards (conditional)

**Skip this check entirely** if either condition is false:

```bash
REPO=$(git rev-parse --show-toplevel)

# Condition 1: project has macro targets
grep -qE '\.macro\(' "$REPO/Package.swift" && echo "HAS_MACROS=true" || { echo "SKIP"; exit 0; }

# Condition 2: diff touches a file inside a macro implementation target's source directory.
# Macro implementation targets are executableTargets that list SwiftCompilerPlugin as a dependency.
# Extract their names, then check whether any diff file lives under Sources/<name>/.
IMPL_TARGETS=$(grep -B10 'SwiftCompilerPlugin\|CompilerPlugin' "$REPO/Package.swift" \
  | grep -oE 'name: "[A-Za-z0-9_-]+"' | grep -oE '"[A-Za-z0-9_-]+"' | tr -d '"' | sort -u)

DIFF_FILES=$(git diff HEAD~1 HEAD --name-only | grep '\.swift$')

MACRO_FILES=""
for target in $IMPL_TARGETS; do
  MACRO_FILES="$MACRO_FILES $(echo "$DIFF_FILES" | grep "Sources/$target/")"
done
MACRO_FILES=$(echo "$MACRO_FILES" | xargs)   # trim whitespace

[ -z "$MACRO_FILES" ] && { echo "SKIP: no macro implementation files in diff"; exit 0; }
echo "MACRO_FILES=$MACRO_FILES"
```

If both conditions are true, spawn a single Agent with the following brief and inputs.

### Agent brief

> You are reviewing Swift macro implementation code for coding-standards violations.
> Your sole output is a JSON array of findings in REVIEW_SCHEMA format (see below).
> Do not produce any other text.
>
> **Step 1 — Load standards.** Read each of these files from
> `$REPO/.claude/skills/coding-standards/references/`:
> - `04-MacroDevelopment.md`
> - `04-MacroDevelopment/01-MacroBasics.md`
> - `04-MacroDevelopment/02-SwiftSyntaxCodeGeneration.md`
> - `04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.7-StaticBuilderFunctionsAreProhibited.md`
> - `04-MacroDevelopment/03-FormattingStandards.md`
> - `04-MacroDevelopment/04-InliningStandards.md`
> - `09-Testing/02-MacroTesting.md`
> - `13-SyntaxTargetOrganization.md`
>
> **Step 2 — Read each changed file** listed in `$MACRO_FILES`.
>
> **Step 3 — Produce findings.**
> For every `[M]`-tagged rule violation: `severity: "blocking"`, `category: "macro-standards"`.
> For style preferences not marked as hard violations: `severity: "warning"`, `category: "macro-standards"`.
> If no violations are found, return an empty array `[]`.

Substitute `$REPO` and `$MACRO_FILES` with their actual values before passing the brief.

### Merge findings

Append every finding the Agent returns into the main `findings` array. The existing verdict rule applies — any `blocking` finding from this check fails the overall review.

---

## Verdict rule

`verdict: "FAIL"` if any finding has `severity: "blocking"`. Otherwise `verdict: "PASS"`.
Warnings are included in `findings` but do not affect the verdict.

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
