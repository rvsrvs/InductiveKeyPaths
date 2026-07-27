---
name: signal-rich-skill
description: This skill should be used when a fixture rich in decision signals is needed to prove the decision-signal detector recommends a transform.
---

# Signal Rich Skill

A deliberately signal-rich flow that carries durable state across steps, branches on
earlier results, repairs on failure, gates on a human verdict, and keeps an audit trail —
the full "when-it-fits" cue set from §17.2. It runs single-threaded mechanism with no
delegated judgment, so the recommended transform is extract, not promote.

## Step 1 — Collect and persist state

Collect the changed files and carry that list forward into later steps as durable state.

## Step 2 — Branch on the earlier result

Skip the format step depending on the outcome of Step 1. If the diff is empty then halt.

## Step 3 — Repair on failure

On failure, retry the build once — fix the warning then re-run rather than stopping.

## Step 4 — Human-review gate

Pause before the commit and ask the user for consent, then await instructions.

## Step 5 — Record the audit trail

Record the completion in the ledger so a resumed run reconstructs without re-work.
