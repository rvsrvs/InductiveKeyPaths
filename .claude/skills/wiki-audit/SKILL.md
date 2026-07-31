---
name: wiki-audit
description: This skill should be used when asked to audit the project wiki vault against wiki-standards in parallel (report-only — never writes or deletes pages).
---

# Wiki Audit (report-only)

Thin dual-dispatch wrapper for the `wiki-audit` workflow. **Never** writes or deletes
wiki pages — report only.

## Dual-dispatch (Claude vs Grok)

Contract: `.grok/workflows/README.md`.

```bash
REPO=$(git rev-parse --show-toplevel)
HARNESS=$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/detect-agent-harness.sh" --print) \
  || { echo "Set AGENT_HARNESS=claude|grok"; exit 2; }
```

| Host | Require | Invoke |
|---|---|---|
| `claude` | `.claude/workflows/wiki-audit.js` | Claude `Workflow` tool `{name:'wiki-audit', args:{vault}}` |
| `grok` | `.grok/workflows/wiki-audit.rhai` | Grok `workflow` tool `{name:'wiki-audit', args:{vault}}` |

**Args:** `vault` — vault root relative to repo (default `"."` or `wiki/` as the operator prefers; Claude JS default is `"."`).

## On completion

Present the summary and must-fix counts. Do **not** apply fixes unless the user explicitly
asks for a separate non-audit skill (`wiki-lint`, `wiki-standards`, etc.).
