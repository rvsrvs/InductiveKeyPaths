---
description: This skill should be used when a phase has been committed and its types or protocol conformances need to be checked against the canonical optic design in Vision.md.
metadata:
  type: skill
  tier: project
  pack: project
  invocation: explicit
allowed-tools: [Agent]
argument-hint: '[<PLAN-PHASE>]'
disable-model-invocation: true
---

# Vision Consistency Review

Dispatch consistency verification to a fresh-context agent — do not run the checklist inline.

> **Baseline: Plan 2.14 dogfooding is COMPLETE (0.2.14).** The `InductiveKeyPath.{Leaf,Branch}`
> and `InductiveCasePath.{Leaf,Branch}` families are **`@GADT`-generated** from a bare
> `Signature` enum via `@GADT(namespace:operations:)`; the hand-written `Leaf`/`Branch`
> structs are gone. `InductiveKeyPathElement` / `InductiveCasePathElement` and the
> `*Visitor` protocols are typealiases to the generated `Induction` / `Visitor`; the `First`
> associated type is removed; the observable requirements live on hand-written operations
> protocols (`KeyPathOperations` / `CasePathOperations`) decorated with `@BorrowedWitness`.
> Any expectation of hand-written structs, a `First` type, or "@GADT not dogfooded (Plan
> 2.13 NO-GO)" is obsolete.

## Dispatch

The full verifier prompt — the six review sections (GADT family completeness, macro output,
`componentKeyPaths` P/Q laws, operator surface, Vision-doc spot-checks, DocC consistency)
and the optional confirmation greps — lives in
[`../scripts/references/vision-consistency-review/dispatch-prompt.md`](../scripts/references/vision-consistency-review/dispatch-prompt.md).

1. Read `../scripts/references/vision-consistency-review/dispatch-prompt.md`.
2. Pass its verifier block verbatim to the Agent tool (it is addressed to the dispatched
   agent; substitute nothing).
3. Report the agent's section verdicts and overall PASS/FAIL/WARN count to the user.

Update review criteria by editing `../scripts/references/vision-consistency-review/dispatch-prompt.md` only — it is the single
source of truth for what gets checked. The deterministic prohibition/shape sweeps it points
at are `cc-harness exec consistency-greps.sh` (run from the repo root; hard-fails if a removed
construct reappears). Extend `cc-harness exec consistency-greps.sh` when a new invariant is worth gating.

## Reference Documents

- `Vision.md` — canonical Swift examples for every API surface; §"Optics as Instances of a Single GADT" for the one-construction framing.
- `VisionSupplement.md` — §§10–13 Kleisli category / InductiveCasePath theory; §14 initial-vs-profunctor encodings; §15 type-theoretic trajectory.
- `GeneralizedAlgebraicDataTypes.md` — GADT workaround and roadmap (the header status note is authoritative over the body).
- `Evolution.md` — prohibition table for removed constructs.

---


## Post-completion audit (optional)

After this skill completes, run:

```bash
cc-harness exec session-subagent-audit.sh \
  --since-minutes 90 --sidechains
```

to audit spawned subagent contexts and surface scriptability candidates.
