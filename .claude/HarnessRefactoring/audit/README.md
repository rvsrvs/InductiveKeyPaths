# Audit trail — the adversarial review of the plan

*Formerly `REVIEW-FINDINGS.md`.* Up: [Map](../README.md)

**Reviewed:** 2026-08-15
**Method:** every quantitative claim re-derived against the live tree; JS workflow census redone
with an acorn AST pass rather than grep; plugin/marketplace schema claims checked against
`~/.claude/plugins/marketplaces/`.
**Outcome:** analysis largely sound; four design holes found, two of which invalidate the migration
sequence as written.

This is the audit trail. **Corrections have already been applied to the plan** — read the design
sections for what to do, read here for what was checked, what was wrong, and how it was verified.

| Section | Contents |
|---|---|
| [§1 — Verified correct](01-verified-claims.md) | 14 claims re-derived and confirmed, with reproduction |
| [§2 — Design holes](02-design-holes.md) | **H1** cross-pack resolution *(blocker)* · **H2** not a DAG *(blocker)* · **H3** Grok re-vendoring · **H4** the executable index |
| [§3 — Corrected facts](03-corrected-facts.md) | **C1** `complete` doesn't exist / census redone · **C2** classifier example · **C3** fan-in under-count · **C4** two skills missing · **C5** workflows do straddle packs · **C6** dead ref + one false alarm |
| [§4 — Gaps closed](04-gaps-closed.md) | Five gaps and the fix applied to each |
| [§5 — Interview resolutions](05-interview-resolutions.md) | Provenance of every settled decision; the `invocation` derivation in full |
| [§6 — Still open](06-still-open.md) | Two specification details, no open premises |

## Where each hole landed in the design

| Hole | Became | Changed |
|---|---|---|
| H1 | [F10](../findings/10-plugin-root-insufficient.md) | [Rec E](../recommendations/E-harness-cli.md) — `harness exec` precedes extraction |
| H2 | [F9](../findings/09-not-a-dag.md) | [sequence step 1](../05-migration-sequence.md) inserted |
| H3 | mitigation in [Rec B](../recommendations/B-pack-repos.md) | three sync rules |
| H4 | [F11](../findings/11-executable-index.md) | [sequence step 8](../05-migration-sequence.md) widened |
