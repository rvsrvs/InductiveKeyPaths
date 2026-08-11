---
name: lp-project-skill
description: This skill should be used when testing --list-portable exclusion of a project-bound skill.
---

# LP Project Skill Fixture

A fixture skill that does **not** declare `portable: true`. It must be excluded from
`--list-portable` output even though it has no portability violations.
