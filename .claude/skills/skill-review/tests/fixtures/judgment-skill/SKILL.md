---
name: judgment-skill
description: This skill should be used when a fixture whose steps are gated by judgment, MCP tools, and user consent is needed to prove the scriptability signal stays silent.
---

# Judgment Skill

Every step here mixes a deterministic command with an irreducible judgment, an MCP-backed
tool, or a user-consent gate — so no contiguous pure-mechanism run remains to extract.

## Step 1 — Build and weigh the result

Run `BuildProject` and weigh whether the reported warnings are acceptable for this change.

```bash
git log --oneline -3
```

Interpret the recent history before deciding how to proceed.

## Step 2 — Review and decide whether to continue

```bash
grep -r 'TODO' .
find . -name '*.swift'
```

Assess each finding and decide whether it blocks. Judgment, not mechanism, drives the call.

## Step 3 — Confirm with the user before pushing

Ask the user for consent, then pause before the push. Only proceed once they confirm.

```bash
git push origin HEAD
```

Report the outcome.
