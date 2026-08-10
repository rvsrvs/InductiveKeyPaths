---
name: portability-subject-repo
description: This skill should be used when testing portability detection on a subject-repo git rev-parse reference (must not be flagged).
---

# Portability Subject-Repo Fixture

A fixture that uses `git rev-parse --show-toplevel` to locate the **subject repo** —
the repo the agent is acting on. This is Bucket 5 resolution and must never be flagged.

```bash
PROJECT_ROOT=$(git rev-parse --show-toplevel)
git -C "${PROJECT_ROOT}" status
git -C "${PROJECT_ROOT}" log --oneline -5
```

Note: no `/.claude/skills` or `/.claude/scripts` suffix immediately after the toplevel
substitution. This is a pure subject-repo reference (Bucket 5) and the classifier
must not flag it — a git/gh skill navigating the project root without locating own resources.
