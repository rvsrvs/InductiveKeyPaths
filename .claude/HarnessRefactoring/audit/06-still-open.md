# Audit §6 — Still open

*REVIEW-FINDINGS §6.* Up: [Audit index](README.md) · [Map](../README.md)

Every design premise is now settled or confirmed. What remains is specification detail, not
uncertainty about whether the architecture works.

- **Primitive set read-through** — [Rec A](../03-recommendations/A-workflows-orchestrate.md)'s table is
  AST-derived and correct, but wants one review before the spec language is frozen.
  *Since closed:* the primitive set is settled in [§5.1](../04-decisions.md#51-settled) and the
  read-through is [A0](../05-steps/a0-freeze-grammar.md).
- **Index emit format** ([H4](02-design-holes.md#h4--the-executable-index-does-not-survive-extraction-found-while-checking-c6)).
  Mechanism agreed; the per-pack `whenToUse` merge order is unspecified.
  *Since closed:* pack-dependency order, then name within a pack — [F11](../02-findings/11-executable-index.md).

What is open *now* is in [decisions §5.2](../04-decisions.md#52-open): one probe, one deferral.
