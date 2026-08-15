# F2 — The hand-ports have already diverged, and the gate cannot see it

*Plan §3.2.* Up: [Findings index](README.md) · [Map](../README.md)

`issue-compliance-check` is the clearest case. The JS evaluates compliance deterministically
(`/^Owner:/m.test(body)`, label-set membership) across 4 agent calls. The Rhai makes **1** agent
call and hands the whole rule to the model as English prose. Its header says why: `// no regex in Rhai`.

| Workflow | JS agents | Rhai agents | JS lines | Rhai lines |
|---|---|---|---|---|
| `plan-implement` | 11 | 3 | 400 | 68 |
| `issue-triage` | 11 | 2 | 520 | 170 |
| `stop-review-sweep` | 4 | 1 | 219 | 84 |
| `plan-review` | 3 | 1 | 378 | 219 |
| `issue-compliance-check` | 4 | 1 | 88 | 65 |

AST census (acorn, not grep): **154** deterministic member-call sites and **20 regex literals**
across the JS workflows; **0** of either across all 13 Rhai files. The parity gate reports all 13
green because it compares only `name`, `description` and phase titles
(`check-workflow-parity.sh:86–108`). *N implementations, zero assurance.*

Regex literals cluster exactly where the divergence hurts: `issue-triage` 8, `issue-fix` 7,
`issue-compliance-check` 3, `plan-implement` 1, `session-audit` 1.

---

**Leads to:** [Rec A — evict deterministic logic](../recommendations/A-workflows-orchestrate.md) ·
[Sequence step 0 — the pilot](../05-migration-sequence.md) ·
[Worked example §7.5](../06-reference-schemas.md#75-worked-example--a-workflow-spec)
**Audit:** [C1 — census corrected](../audit/03-corrected-facts.md#c1--complete-is-not-a-primitive-the-census-was-grep-derived) ·
[verified line counts](../audit/01-verified-claims.md)
