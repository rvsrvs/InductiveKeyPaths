---
name: portability-positive
description: This skill should be used when testing portability detection on a correctly resolved own-resource reference.
portable: true
---

# Portability Positive Fixture

A fixture that uses the correct pattern: `${CLAUDE_SKILL_DIR}` for own resources.

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/helper.sh"
```

This is the portable pattern and must not be flagged by the classifier.
