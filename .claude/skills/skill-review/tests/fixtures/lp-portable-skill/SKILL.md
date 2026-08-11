---
name: lp-portable-skill
description: This skill should be used when testing --list-portable enumeration of a correctly declared portable skill.
portable: true
---

# LP Portable Skill Fixture

A fixture skill that declares `portable: true` and uses only portable resolution patterns.

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/helper.sh"
```

This skill must appear in `--list-portable` output.
