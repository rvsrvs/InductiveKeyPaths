---
name: portability-negative
description: This skill should be used when testing portability detection on an own-resource toplevel ref anti-pattern.
---

# Portability Negative Fixture

A fixture that uses the anti-pattern: locating own resources via `$(git rev-parse --show-toplevel)`.

```bash
REPO=$(git rev-parse --show-toplevel)
bash "${REPO}/.claude/skills/portability-negative/scripts/helper.sh"
```

This anti-pattern makes the skill project-bound and must be flagged by the classifier.
