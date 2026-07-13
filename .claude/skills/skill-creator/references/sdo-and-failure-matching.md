# SDO and Failure-Type Matching

Supplementary guidance on two topics the main SKILL.md treats lightly: description field discipline (SDO) and matching guidance form to the type of failure being corrected.

---

## Description Field: Triggering Conditions Only (SDO)

**Critical finding:** When a description summarizes the skill's workflow, agents follow the description instead of reading the full SKILL.md body.

A description saying "dispatches subagent per task with code review between tasks" caused an agent to do ONE review, even though the skill flowchart clearly showed TWO stages. Changing the description to just the triggering condition fixed the problem.

**Rule:** Description = WHEN to use, never HOW it works or WHAT it does.

```yaml
# BAD: workflow summary — agent skips SKILL.md and follows this instead
description: This skill should be used when executing plans — dispatches subagent per
  task with code review between tasks

# BAD: process detail in the description
description: This skill should be used for TDD — write test first, watch it fail,
  write minimal code, refactor

# GOOD: triggering conditions only, no workflow
description: This skill should be used when the user asks to execute implementation
  plans with independent tasks

# GOOD: concrete symptoms, no workflow
description: This skill should be used when tests have race conditions, timing
  dependencies, or pass/fail inconsistently
```

No nuance clauses in trigger conditions. "Don't X unless it matters" reopens negotiation. Express real exceptions as conditionals keyed to observable predicates.

**Character budget:** Keep descriptions under 500 characters where possible. Only the metadata loads into every conversation.

---

## Match the Form to the Failure

Before writing guidance, classify the baseline failure. The wrong form measurably backfires:

| Baseline failure | Right form | Wrong form |
|---|---|---|
| Knows the rule, skips it under pressure | Prohibition + rationalization table | Soft guidance ("prefer…", "consider…") |
| Produces the right action with wrong output shape | Positive recipe / output contract | Prohibition list ("don't do X") |
| Omits a required element from something they already produce | Structural slot in a template | Prose reminders near the template |
| Behavior should depend on a condition | Conditional on an observable predicate | Unconditional rule + exemption clause |

**Why prohibitions backfire on shaping problems:** under a competing incentive, agents negotiate with "don't X". In head-to-head wording tests, the prohibition arm produced more of the unwanted content than a no-guidance control. A recipe leaves nothing to negotiate — the output matches the stated shape or it doesn't.

**No nuance clauses.** A single nuance clause appended to a winning recipe degraded it from consistent to noisy in the same wording tests. If part of the output must be exempt from a rule, restructure so the rule can't reach it.

---

## Source

Adapted from [obra/superpowers writing-skills](https://github.com/obra/superpowers/tree/main/skills/writing-skills). The TDD scaffolding and graphviz tooling from that skill were omitted; the SDO and failure-matching sections are independent of that ecosystem.
