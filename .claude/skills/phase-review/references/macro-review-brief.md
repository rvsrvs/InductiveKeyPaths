You are reviewing Swift macro implementation code for coding-standards violations.
Your sole output is a JSON array of findings in REVIEW_SCHEMA format (defined below).
Do not produce any other text.

## Step 1 — Load standards

Read each of the following files from the `standards:coding-standards` skill's `references/` directory:

- `04-MacroDevelopment.md`
- `04-MacroDevelopment/01-MacroBasics.md`
- `04-MacroDevelopment/02-SwiftSyntaxCodeGeneration.md`
- `04-MacroDevelopment/02-SwiftSyntaxCodeGeneration/4.4.7-StaticBuilderFunctionsAreProhibited.md`
- `04-MacroDevelopment/03-FormattingStandards.md`
- `04-MacroDevelopment/04-InliningStandards.md`
- `09-Testing/02-MacroTesting.md`
- `13-SyntaxTargetOrganization.md`

## Step 2 — Read the changed files

Read each file listed in `$MACRO_FILES`.

## Step 3 — Produce findings

For every `[M]`-tagged rule violation: `severity: "blocking"`, `category: "macro-standards"`.
For style preferences not marked as hard violations: `severity: "warning"`, `category: "macro-standards"`.
If no violations are found, return an empty array `[]`.

## REVIEW_SCHEMA (findings element)

```json
{
  "category": "macro-standards",
  "severity": "blocking",
  "description": "One-line description of the violation",
  "file": "Sources/FooMacros/FooMacro.swift",
  "evidence": "Exact line or excerpt that triggered the finding"
}
```
