# Failure-Type Matching

Match the form of guidance to the type of failure being corrected. Cite this table when
rewriting a description or body; do not restate it in `SKILL.md`.

---

## Match the Form to the Failure

Before writing guidance, classify the baseline failure. The wrong form measurably backfires:

| Baseline failure | Right form | Wrong form |
|---|---|---|
| Knows the rule, skips it under pressure | Prohibition + rationalization table | Soft guidance ("prefer…", "consider…") |
| Produces the right action with wrong output shape | Positive recipe / output contract | Prohibition list ("don't do X") |
| Omits a required element from something they already produce | Structural slot in a template | Prose reminders near the template |
| Behavior should depend on a condition | Conditional on an observable predicate | Unconditional rule + exemption clause |

**Why prohibitions backfire on shaping problems:** under a competing incentive, agents
negotiate with "don't X". In head-to-head wording tests, the prohibition arm produced more of
the unwanted content than a no-guidance control. A recipe leaves nothing to negotiate — the
output matches the stated shape or it doesn't.

**No nuance clauses.** A single nuance clause appended to a winning recipe degraded it from
consistent to noisy in the same wording tests. If part of the output must be exempt from a
rule, restructure so the rule can't reach it.

---

## Source

Adapted from [obra/superpowers writing-skills](https://github.com/obra/superpowers/tree/main/skills/writing-skills).
The TDD scaffolding and graphviz tooling from that skill were omitted; this failure-matching
guidance is independent of that ecosystem.
