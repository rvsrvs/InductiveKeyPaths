---
name: law-verify
description: This skill should be used after adding or modifying a type with stated laws. Pass a target as an argument — lens, prism, or algebra — to verify that optic family's laws against the current implementation.
metadata:
  type: skill
allowed-tools: [Agent]
---

# Law Verify

Dispatch law verification to a fresh-context agent for the named optic family.

## Usage

Invoke with a target argument: `/law-verify <target>`

| Target | Verifies |
|---|---|
| `lens` | P1–P8 properties for `InductiveKeyPath` and `LensTypes` |
| `prism` | Round-trip laws for `InductiveCasePath` and `PrismTypes` |
| `algebra` | Operator correctness and Hashable alignment for all optic families |

If no target is given, ask the user which family to verify.

## Dispatch

Select the laws file based on the argument:

| Argument | Laws file |
|---|---|
| `lens` | `.claude/skills/law-verify/references/lens.md` |
| `prism` | `.claude/skills/law-verify/references/prism.md` |
| `algebra` | `.claude/skills/law-verify/references/algebra.md` |

Use the Agent tool with this prompt, substituting `<LAWS_FILE>` with the selected path:

> You are an independent verifier. Assume nothing is correct until verified.
>
> Read `<LAWS_FILE>` for the complete law definitions, verification snippets, failure modes,
> and test locations. Focus on all sections in that file.
>
> 1. Read the source and test files listed in the "Locating the Relevant Tests" section.
> 2. Use RunCodeSnippet in the context of a test file importing KeyPathAlgebra to run each
>    verification snippet. Substitute actual project types for any example types.
> 3. Report PASS or FAIL for each law or property with specific evidence.
>
> Return a verdict table (one row per law/property). Flag failures with the likely cause from
> the failure modes table. Do not propose fixes.

Report the agent's verdict to the user.
