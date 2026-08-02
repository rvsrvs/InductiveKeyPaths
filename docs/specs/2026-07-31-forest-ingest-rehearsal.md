# Forest-ingest rehearsal — write-root resolution evidence

> **Plans:**
>
> - Kit baseline: `2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills` Phase 4 (classifier + staging samples)
> - Write-root resolution: `2026-07-31-forest-ingest-write-root-resolution` Phase 4
> **Date:** 2026-07-31
> **Scope:** Prove classify + resolve write roots **without** cloning a vault into the package worktree
> **Contracts:** [`2026-07-31-forest-ingest-contracts.md`](./2026-07-31-forest-ingest-contracts.md)

---

## 1. Automated fixtures

```bash
bats .claude/skills/wiki-maintenance/tests/wiki-forest-classify.bats
bats .claude/skills/wiki-maintenance/tests/wiki-forest-resolve-root.bats
```

| Suite | Result |
|---|---|
| `wiki-forest-classify.bats` | 14/14 ok (TypeTheory / Tooling / Brain / IKP / REVIEW) |
| `wiki-forest-resolve-root.bats` | 10/10 ok (env vs `$PKG/wiki`, unresolved staging, REVIEW, usage, no-clone, mkdir-staging) |

---

## 2. Portable resolve matrix (CI-safe)

Scripts:

```bash
ROOT="$(git rev-parse --show-toplevel)"
CLASS="$ROOT/.claude/skills/wiki-maintenance/scripts/wiki-forest-classify.sh"
RESOLVE="$ROOT/.claude/skills/wiki-maintenance/scripts/wiki-forest-resolve-root.sh"
# Host env must not leak into fixtures:
unset WIKI_ROOT_IKP WIKI_ROOT_TypeTheory WIKI_ROOT_Tooling WIKI_ROOT_Brain
```

| # | Scenario | Classify | Resolve outcome | Notes |
|---|---|---|---|---|
| P1 | TypeTheory-class text, no env | `TypeTheory` | `STATUS=unresolved` `MODE=staging` `ROOT=$PKG/.claude/wiki-forest/staging/TypeTheory` | No live foreign root required |
| P2 | TypeTheory-class + `WIKI_ROOT_TypeTheory`=temp dir | `TypeTheory` | `STATUS=resolved` `MODE=live` `ROOT=<temp abs>` | Temp dir created for fixture; removed after |
| P3 | IKP-class, **no** env, **no** `$PKG/wiki` | `IKP` | `STATUS=unresolved` `MODE=staging` `ROOT=…/staging/IKP` | Package wiki moved aside only for this row; **no** `git clone`; `$PKG/wiki` not recreated by resolve |
| P4 | IKP-class, existing `$PKG/wiki` only | `IKP` | `STATUS=resolved` `MODE=live` `ROOT=$PKG/wiki` (abs) | Env unset; pre-existing dir only (never invent) |
| P5 | REVIEW dest | `REVIEW` | `STATUS=review` `MODE=` `ROOT=` | **No write** |

### Commands (portable)

```bash
# P1
DEST="$(/opt/homebrew/bin/bash "$CLASS" --namespace TypeTheory/Foo)"
/opt/homebrew/bin/bash "$RESOLVE" --dest "$DEST"
# → STATUS=unresolved MODE=staging ROOT=…/staging/TypeTheory

# P2
TT="$(mktemp -d)"
env WIKI_ROOT_TypeTheory="$TT" /opt/homebrew/bin/bash "$RESOLVE" --dest TypeTheory
# → STATUS=resolved MODE=live ROOT=<abs TT>
rmdir "$TT"

# P3 (aside/restore $PKG/wiki only if present — do not clone)
# hide wiki → resolve IKP → assert ! -e $PKG/wiki after resolve → restore
# → STATUS=unresolved MODE=staging ROOT=…/staging/IKP

# P4
unset WIKI_ROOT_IKP
/opt/homebrew/bin/bash "$RESOLVE" --dest IKP
# → STATUS=resolved MODE=live when $PKG/wiki exists

# P5
/opt/homebrew/bin/bash "$CLASS" --text "ambiguous paper needs review"   # → REVIEW
/opt/homebrew/bin/bash "$RESOLVE" --dest REVIEW
# → STATUS=review MODE= ROOT=
```

**Result (2026-07-31):** all five portable rows matched the table. Resolve never created
`$PKG/wiki` or ran `git clone`.

---

## 3. Optional live rows (maintainer machine / Appendix A)

Non-portable absolute paths from plan Appendix A. **Skipped** when a path is absent.

```bash
export WIKI_ROOT_TypeTheory=/Users/rvs/Development/Projects/compositional-ai/TypeTheory.wiki
export WIKI_ROOT_Tooling=/Users/rvs/Development/Projects/compositional-ai/Tooling.wiki
export WIKI_ROOT_Brain=/Users/rvs/Development/Projects/compositional-ai/Brain.wiki
export WIKI_ROOT_IKP=/Users/rvs/Development/Projects/compositional-ai/InductiveKeyPaths.wiki
```

| Dest | Path present? | Resolve | Result (2026-07-31) |
|---|---|---|---|
| TypeTheory | yes | `MODE=live` | `ROOT=/Users/rvs/Development/Projects/compositional-ai/TypeTheory.wiki` |
| Tooling | yes | `MODE=live` | `ROOT=/Users/rvs/Development/Projects/compositional-ai/Tooling.wiki` |
| Brain | yes | `MODE=live` | `ROOT=/Users/rvs/Development/Projects/compositional-ai/Brain.wiki` |
| IKP | yes | `MODE=live` | `ROOT=/Users/rvs/Development/Projects/compositional-ai/InductiveKeyPaths.wiki` |

No package-worktree clone used for these rows.

---

## 4. Sample write dry-runs (staging only; no maintainer publish)

Historical kit samples (still valid for staging layout):

| Destination | Write target used in kit rehearsal | Result |
|---|---|---|
| TypeTheory | `.claude/wiki-forest/staging/TypeTheory/Content/_rehearsal-forest-ingest-sample.md` | Created (gitignored staging) |
| Tooling | `.claude/wiki-forest/staging/Tooling/Tooling/_rehearsal-forest-ingest-sample.md` | Created (gitignored staging) |
| Brain | `.claude/wiki-forest/staging/Brain/People/_rehearsal-forest-ingest-sample.md` | Created (gitignored staging) |
| IKP (unresolved) | `.claude/wiki-forest/staging/IKP/…` | Staging when no live root (D1) |
| REVIEW | — | **No write** |

Staging tree is gitignored (`.gitignore` → `.claude/wiki-forest/staging/`). Samples may remain
on disk for local inspection; they are not committed. This phase **did not** invent a new
`wiki/.git` under the package worktree.

---

## 5. Cache / skill wiring (no forbidden recovery)

Missing-cache path (D5): try `wiki-forest-sync.sh --cache-only` once, warn if still missing,
**always** classify + resolve. **Not** an ingest recovery path:

- `wiki-forest-preflight.sh`
- `wiki-forest-sync.sh` without `--cache-only`
- `git clone …wiki.git` into `$PKG/wiki`

Skill gate: `wiki-ingest` SKILL.md references `wiki-forest-classify.sh` +
`wiki-forest-resolve-root.sh` and the hard bans above.

Optional cache install (maintainer):

```bash
bash .claude/skills/wiki-maintenance/scripts/wiki-forest-sync.sh --cache-only
# → OK: local registry cache ← canonical (when run)
```

`push-wiki.sh` remains maintainer/runbook-owned; this rehearsal does not publish.

---

## 6. Verdict

| Gate | Status |
|---|---|
| Classifier fixtures | green |
| Resolve fixtures | green |
| Portable resolve matrix (P1–P5) | green; no clone |
| Optional Appendix A live rows | green on this maintainer machine |
| Staging samples gitignored | yes |
| Forbidden recovery not used | yes |

Write-root resolution is proven without cloning a vault into the package worktree.
