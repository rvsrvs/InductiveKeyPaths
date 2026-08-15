# Audit §6 — Still open

*REVIEW-FINDINGS §6.* Up: [Audit index](README.md) · [Map](../README.md)

Every design premise is now settled or confirmed. What remains is specification detail, not
uncertainty about whether the architecture works.

- **Primitive set read-through** — [Rec A](../03-recommendations/A-workflows-orchestrate.md)'s table is
  AST-derived and correct, but wants one review before the spec language is frozen
  ([decisions §5.2 #1](../04-decisions.md#52-open)).
- **Index emit format** ([H4](02-design-holes.md#h4--the-executable-index-does-not-survive-extraction-found-while-checking-c6)).
  Mechanism agreed; the per-pack `whenToUse` merge order is unspecified
  ([decisions §5.2 #2](../04-decisions.md#52-open)).
