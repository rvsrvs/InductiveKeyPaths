# Write-plan checklist (plan-create Step 4)

Use with `plan-template.md` and `phase-gate.md`. Write to `FILE` from `parse-args.sh`
(`plans/<slug>.md`, or `plans/Plan<N>.md` only with `--allow-dewey`).

## Header (release kind — authoritative)

```markdown
> **Release:** <RELEASE>
> **Landed:** _assigned at land_
```

Use `RELEASE` from `parse-args.sh` or interview **Group B**. Do **not** hard-code a
`0.N.0` (or any) version — land-time tagger fills `Landed:` (Plan 3.8, D2).

## Mandatory sections (no leftover placeholders)

Fill every template placeholder — no `<!-- … -->` comments may remain:

| Section | Role |
|---|---|
| **Non-Goals** | Scope exclusions |
| **Unchanged Behaviors** | Regression contract |
| **Risks & Mitigations** | Top risks with recovery paths |
| **Decision Log** | At minimum D1: table row **and** prose subsection |
| **Architectural Notes** | Key design constraints or invariants that span phases — or an explicit one-line stand-in: `This plan introduces no new architectural constraints.` (silent omission is not acceptable) |

## Every implementation phase

- **Goal** — one sentence
- **Interfaces** — Consumes / Produces (exact type/protocol/operator names)
- **Prerequisites** — prior phase checklist all `[x]`
- **Steps** — numbered; canonical Swift examples where known
- **Checklist** — ends with items from `phase-gate.md` (fast diagnostics, full build,
  format, lint, code-review)

When acceptance is a testable property, add optional **"Verified by"** naming the
executable artifact (`law-verify` case, snapshot suite, or `Vision.md` example) rather
than restating the property (Plan 3.4 D4; `coding-standards` →
`references/context/01-ContextEngineering.md` §18.5).

## Terminal phases

1. Second-to-last: always **Exports, Docs, CHANGELOG**
2. Last: always **Commit & Tag** — records release kind; **tag is computed at land**, not
   from the plan label or phase number

## Open questions

Unresolved items from Step 3 go in an **Open Questions** section at the end — never dropped.
