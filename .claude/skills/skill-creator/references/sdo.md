# Description Field Discipline (SDO)

Canonical SDO law for skill `description:` frontmatter: triggering conditions only.

**Form constraints:**

- **Third person**: start with "This skill should be used when…" not "Use when…"
- **No nuance clauses**: "Do NOT use when X" reopens negotiation. Express real
  exceptions as conditionals keyed to observable predicates, or omit them.
- **Character budget**: keep descriptions under 500 characters. Only metadata loads
  into every conversation.

---

## Triggering Conditions Only

**Critical finding:** When a description summarizes the skill's workflow, agents follow the
description instead of reading the full SKILL.md body.

A description saying "dispatches subagent per task with code review between tasks" caused an
agent to do ONE review, even though the skill flowchart showed TWO stages. Changing
the description to just the triggering condition fixed the problem.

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

No nuance clauses in trigger conditions. "Don't X unless it matters" reopens negotiation.
Express real exceptions as conditionals keyed to observable predicates.

**Character budget:** Keep descriptions under 500 characters where possible. Only the
metadata loads into every conversation.

---

## Source

Adapted from [obra/superpowers writing-skills](https://github.com/obra/superpowers/tree/main/skills/writing-skills).
The TDD scaffolding and graphviz tooling from that skill were omitted; this SDO guidance is
independent of that ecosystem.
