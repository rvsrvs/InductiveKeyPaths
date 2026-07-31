# Wiki Federation — Maintainer Runbook

> **Plan:** `2026-07-30-wiki-federation-split-design`  
> **Audience:** maintainer only (Claude never runs `gh repo create` or live wiki pushes)  
> **Path:** `docs/specs/wiki-federation-maintainer-runbook.md` (single locked path)

## 1. Provision the three forest repos (E1)

Claude never runs these. Create each code repo, enable Wikis, then create a first wiki page
so `<Name>.wiki.git` exists and is clonable.

```bash
# Maintainer only
gh repo create rvsrvs/Brain --private \
  --description "Forest hub: registry + map + cross-cutting"
gh repo create rvsrvs/TypeTheory --private \
  --description "Subject theory wiki (forest member)"
gh repo create rvsrvs/Tooling --private \
  --description "Technique / tooling knowledge wiki (forest member)"
```

For **each** of `Brain`, `TypeTheory`, `Tooling`:

1. GitHub → Settings → Features → enable **Wikis**.
2. Create the first wiki page (UI “Create the first page”, or first push to
   `git@github.com:rvsrvs/<Name>.wiki.git`) so the wiki git remote exists.

### Verify (Claude / bot)

```bash
/opt/homebrew/bin/bash \
  .claude/skills/wiki-maintenance/scripts/wiki-forest-preflight.sh
```

Exits **0** only when all three repos exist and each `*.wiki.git` is clonable.
On failure it prints this runbook path and exits non-zero.

## 2. Canonical registry (Brain **code** repo)

Canonical `wiki-forest.json` lives at the **`rvsrvs/Brain` code-repo root** (not inside
`Brain.wiki.git`).

After Phase 4 prepares `.claude/wiki-forest/canonical/wiki-forest.json` in the IKP package:

1. Copy it to a checkout of `rvsrvs/Brain`.
2. Commit and push on the Brain code repo as the maintainer.
3. Member tooling refreshes a **gitignored** local cache at
   `.claude/wiki-forest/wiki-forest.json` via `wiki-forest-sync.sh` (never commit the cache
   into IKP).

## 3. Publish mapping (staging → wikis)

Filled further in Phases 3–6. Staging roots (package-local, regenerable):

| Staging root | Destination wiki remote |
|---|---|
| `.claude/wiki-forest/staging/Brain/` | `git@github.com:rvsrvs/Brain.wiki.git` |
| `.claude/wiki-forest/staging/TypeTheory/` | `git@github.com:rvsrvs/TypeTheory.wiki.git` |
| `.claude/wiki-forest/staging/Tooling/` | `git@github.com:rvsrvs/Tooling.wiki.git` |
| `.claude/wiki-forest/staging/IKP/` | `git@github.com:rvsrvs/InductiveKeyPaths.wiki.git` |

### Suggested push order (after rehearsal)

1. **Brain code repo** — canonical `wiki-forest.json`
2. **Brain wiki** — forest map page + cross-cutting (`People`)
3. **TypeTheory wiki**
4. **Tooling wiki**
5. **IKP wiki** — project-specific remainder with reserved-prefix links

Claude rehearses locally only (`push-wiki.sh --dry-run`, staging trees); **live pushes are
maintainer steps** (E3).
