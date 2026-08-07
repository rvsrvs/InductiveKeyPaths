---
name: law-verify
description: This skill should be used when the user asks to verify optic laws (lens, prism, or algebra) against the current implementation.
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
| `lens` | P1–P8 properties for `InductiveKeyPath` GADT values |
| `prism` | Round-trip laws for `InductiveCasePath` GADT values |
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
> and test locations. Focus on all sections in `<LAWS_FILE>`.
>
> 1. Read the source and test files listed in the `Locating the Relevant Tests` section of `<LAWS_FILE>`.
> 2. Use RunCodeSnippet in the context of a test file importing KeyPathAlgebra to run each
>    verification snippet. Substitute actual project types for any example types.
> 3. Report PASS or FAIL for each law or property.
>
> Return a verdict table with one row per law/property and these columns:
> `Law/Property | Verdict | Expected | Actual | Likely cause`.
> For each FAIL, fill: Expected (what a correct implementation yields), Actual (the observed
> value from RunCodeSnippet), and Likely cause (from the failure modes table in the laws file).
> For PASS rows leave Expected/Actual/Likely cause as `—`.
> Do not propose fixes — report the Expected-vs-Actual evidence only; fixing is the implementer's
> job during the phase's reflect-before-fix step.
>
> Fail closed: if a verification snippet cannot be compiled or run to completion (after a bounded
> retry budget of 3 attempts to fix a transient setup error such as a missing import or wrong
> type substitution), report that law as FAIL with the failure noted under "Likely cause" —
> never report PASS for a law whose snippet did not execute. Absent positive proof, the
> verdict is FAIL, not silence (see `coding-standards` →
> `references/workflow/01-WorkflowRouteDiscipline.md` §17.3–17.4).

Report the agent's verdict to the user.

## Post-completion audit (optional)

After this skill's workflow completes, run:

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/scripts/session-subagent-audit.sh" \
  --since-minutes 90 --sidechains
```

to audit spawned subagent contexts and surface scriptability candidates.
