# Forest-ingest rehearsal — Phase 4 evidence

> **Plan:** `2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills` Phase 4
> **Date:** 2026-07-31
> **Scope:** Prove classification + write-path gates without live multi-wiki publish

---

## 1. Classification fixtures

```bash
bats .claude/skills/wiki-maintenance/tests/wiki-forest-classify.bats
```

**Result:** 14/14 ok (TypeTheory / Tooling / Brain / IKP / REVIEW covered).

## 2. Sample classify commands

```bash
ROOT="$(git rev-parse --show-toplevel)"
CLASS="$ROOT/.claude/skills/wiki-maintenance/scripts/wiki-forest-classify.sh"

/opt/homebrew/bin/bash "$CLASS" --namespace TypeTheory/Foo
# → TypeTheory

/opt/homebrew/bin/bash "$CLASS" --text "Khattab DSPy agent harness"
# → Tooling

/opt/homebrew/bin/bash "$CLASS" --namespace People/Ada
# → Brain

/opt/homebrew/bin/bash "$CLASS" --text "InductiveKeyPath design notes"
# → IKP

/opt/homebrew/bin/bash "$CLASS" --text "ambiguous paper needs review"
# → REVIEW
```

**Result:** all five destinations matched expectation.

## 3. Sample write dry-runs (no maintainer publish)

Write path per D6 / contracts:

| Destination | Write target used in rehearsal | Result |
|---|---|---|
| TypeTheory | `.claude/wiki-forest/staging/TypeTheory/Content/_rehearsal-forest-ingest-sample.md` | Created (gitignored staging) |
| Tooling | `.claude/wiki-forest/staging/Tooling/Tooling/_rehearsal-forest-ingest-sample.md` | Created (gitignored staging) |
| Brain | `.claude/wiki-forest/staging/Brain/People/_rehearsal-forest-ingest-sample.md` | Created (gitignored staging) |
| IKP | `$ROOT/wiki/Optics/_rehearsal-…` (would-write) | Written then **removed** so vault stays clean; path documented |
| REVIEW | — | **No write** |

Staging tree is gitignored (`.gitignore` → `.claude/wiki-forest/staging/`). Samples may remain
on disk for local inspection; they are not committed.

## 4. Federation / forest gates re-checked

```bash
bash .claude/skills/wiki-maintenance/scripts/wiki-forest-preflight.sh
# → ✅ all three forest repos and wikis are present
```

Cache install (Phase 0):

```bash
bash .claude/skills/wiki-maintenance/scripts/wiki-forest-sync.sh --cache-only
# → OK: local registry cache ← canonical
```

`push-wiki.sh` has no `--dry-run` flag in this tree; publish remains maintainer/runbook-owned.
Cross-wiki reserved-prefix and lint fail-closed behavior were established under federation land
**0.3.21** (`docs/specs/wiki-federation-rehearsal-report.md`); this rehearsal does not re-litigate
those rules — it cites them and re-runs preflight only.

## 5. Skill wiring smoke

`wiki-ingest` skill body references `wiki-forest-classify.sh` and the D6 write table
(Phase 3 commit). Classifier fixtures remain the automated gate.

## 6. Verdict

Classification fixtures green; sample write targets documented for every destination including
REVIEW no-write; preflight green; no live multi-wiki publish performed.
