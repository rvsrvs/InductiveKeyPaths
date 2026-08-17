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
| [**§7 — Second review**](07-second-review.md) | **Probed the toolchain rather than the corpus. Two factual errors (`dependencies` exists; `<pack>/bin` is on `PATH`), three sequencing holes** |
| [**§8 — Revision log**](08-revision-log.md) | **Every correction since, with its evidence. The design pages state what is true; this records what they used to say. Rev 8 is the third review — toolchain re-probed, five facts corrected, every stale number reconciled** |

## Where each hole landed in the design

| Hole | Became | Changed |
|---|---|---|
| H1 | [F10](../02-findings/10-plugin-root-insufficient.md) | [Rec E](../03-recommendations/E-harness-cli.md) — `cc-harness exec` precedes extraction |
| H2 | [F9](../02-findings/09-not-a-dag.md) | [step B1](../05-steps/b1-break-edges.md) inserted |
| H3 | mitigation in [Rec B](../03-recommendations/B-pack-repos.md) | two sync rules; largely dissolved by user-scope sync (rev 5) |
| H4 | [F11](../02-findings/11-executable-index.md) | [step B8](../05-steps/b8-migrate-hooks.md) widened |

## What the second review changed

[§7](07-second-review.md) is a different kind of pass: §1–§6 re-derived the plan's claims **from the
tree**, while §7 re-probed its claims **about the toolchain**. That distinction is where §1's one
false negative came from — it verified that no installed manifest uses a `dependencies` field, which
is not the same as verifying the schema lacks one. Its two blockers
([SR-B1](07-second-review.md#b1--harness-exec-is-built-twice-and-step-5-needs-it-before-step-6-builds-it-blocker),
[SR-B2](07-second-review.md#b2--harness-exec-has-a-chicken-and-egg-problem-with-core-and-it-is-never-addressed-blocker))
are why the sequence became [two tracks of one-page steps](../05-steps/README.md).
