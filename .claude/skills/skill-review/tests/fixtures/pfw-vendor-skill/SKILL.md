---
name: pfw-vendor-skill
description: This skill should be used when testing --list-portable exclusion of pfw-* vendor skills.
portable: true
---

# PFW Vendor Skill Fixture

A fixture skill whose name starts with `pfw-`. Even though it declares `portable: true`,
`--list-portable` must exclude it because `pfw-*` entries are write-scope-fenced.
