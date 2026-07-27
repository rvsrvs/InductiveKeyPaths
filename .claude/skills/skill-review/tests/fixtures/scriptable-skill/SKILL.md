---
name: scriptable-skill
description: This skill should be used when a fixture with an un-extracted deterministic mechanism run is needed to exercise the scriptability signal.
---

# Scriptable Skill

A deliberately un-extracted mechanism run — three contiguous numbered steps of raw
deterministic CLI that should be flagged for extraction to `scripts/`.

## Step 1 — Collect the changed files

```bash
git diff --name-only HEAD~1
git log --oneline -5
```

Read the output to see what changed.

## Step 2 — Filter to markdown

```bash
find . -name '*.md' -type f
grep -l '^#' ./*.md
```

Keep only the files that matched.

## Step 3 — Derive the report

```bash
awk '/^##/{c++} END{print c}' report.md
sed -n '1,20p' report.md | jq -R .
```

Emit the derived count.
