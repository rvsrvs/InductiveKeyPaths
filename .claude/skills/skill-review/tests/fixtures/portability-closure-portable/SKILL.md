---
name: portability-closure-portable
description: This skill should be used when testing closure detection on a portable-declared skill that depends on a project-bound shared script.
portable: true
---

# Portability Closure Fixture (Portable Skill)

A fixture that declares `portable: true` but depends on a shared infrastructure script
that does **not** declare `# portability: any`.

```bash
CLAUDE_SCRIPTS="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/scripts"
bash "${CLAUDE_SCRIPTS}/portability-closure-script.sh"
```

The closure rule applies: this skill is `portable`-declared, but its dependency
(`portability-closure-script.sh`) is project-bound. The classifier must exit non-zero.
