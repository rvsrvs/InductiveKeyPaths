# Wiki Federation — Rehearsal Report

> **Plan:** `2026-07-30-wiki-federation-split-design` Phase 6  
> **Date:** 2026-07-31

## Acceptance evidence (design §9 / plan Phase 6)

| Criterion | Evidence |
|---|---|
| Author-time cross-wiki stub resolve | `wiki-forest-sync.sh` generated stubs under `wiki/{TypeTheory,Tooling,Brain}/` (current forest wikis only have Home.md until content is published) |
| Publish-time rewrite dry-run | `push-wiki.sh --dry-run` rewrites `[[TypeTheory/…]]` → GitHub wiki Markdown URLs via local registry cache |
| wiki-lint cross-wiki integrity | `lint-scan.sh` emits `critical cross-wiki-dangling` for missing stubs; `push-wiki.sh` fail-closes on those findings when cache present |
| IKP vault project-specific only (nested) | After migrate: 3 nested IKP-destined pages retained; 196 non-IKP nested paths pruned (content preserved in `.claude/wiki-forest/staging/`) |
| Staging completeness | `wiki-forest-migrate.sh --verify` OK for 199 map rows; counts Brain 36 (incl. Forest-Map), TypeTheory 148, Tooling 13, IKP 3 |

## Commands re-run

```bash
/opt/homebrew/bin/bash .claude/skills/wiki-maintenance/scripts/wiki-forest-preflight.sh
/opt/homebrew/bin/bash .claude/skills/wiki-maintenance/scripts/wiki-forest-migrate.sh --verify
/opt/homebrew/bin/bash .claude/skills/wiki-maintenance/scripts/wiki-forest-sync.sh
/opt/homebrew/bin/bash .claude/skills/wiki-maintenance/scripts/push-wiki.sh --dry-run
```

## Maintainer next steps

See `docs/specs/wiki-federation-maintainer-runbook.md`: commit canonical
`wiki-forest.json` to `rvsrvs/Brain` code-repo root; publish staging trees to
each `*.wiki.git` in order Brain → TypeTheory → Tooling → IKP.
