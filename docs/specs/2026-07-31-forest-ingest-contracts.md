# Forest-ingest contracts — pure classifier + write-root resolution

> **Status:** contracts (write-root resolution land)
> **Date:** 2026-07-31
> **Plans:**
>
> - Kit baseline: `2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills` (landed **0.3.22**)
> - Write-root resolution: `2026-07-31-forest-ingest-write-root-resolution` (this land)
> **Classifier:** `.claude/skills/wiki-maintenance/scripts/wiki-forest-classify.sh`
> **Resolve root:** `.claude/skills/wiki-maintenance/scripts/wiki-forest-resolve-root.sh`
> **Matrix source:** `docs/specs/wiki-federation-page-map.md` → **Routing rules applied**
> **Rehearsal:** `docs/specs/2026-07-31-forest-ingest-rehearsal.md`

---

## 1. Purpose

Lock a **pure, fixture-testable** destination classifier and a **write-root resolution**
protocol so `wiki-ingest`:

1. does not re-encode the forest matrix only in skill prose;
2. resolves a concrete vault root per destination from **env or existing checkouts**;
3. writes live when resolved, otherwise **stages** (including IKP) — **never** invents a
   vault via `git clone` into the package worktree.

This land **supersedes** the kit write-table (historically labeled “plan D6” in the 0.3.22
kit plan) and the kit missing-cache single-wiki invent fallback. See §4 and §5.

---

## 2. Registry vocabulary (runtime)

| Name | Path | Role |
|---|---|---|
| **Canonical** | `.claude/wiki-forest/canonical/wiki-forest.json` | In-repo artifact |
| **Cache (runtime)** | `.claude/wiki-forest/wiki-forest.json` | Gitignored; install via `wiki-forest-sync.sh --cache-only` |
| **Absent cache** | — | **Warn** only; classify + resolve still run (D5). Cache absence must **not** force invent of `$PKG/wiki`. |

Classifier itself does **not** read the cache (pure). Resolve-root also does **not** read
the cache this land (**env-only**; registry `local_path` deferred).

---

## 3. Classifier interface

```bash
/opt/homebrew/bin/bash .claude/skills/wiki-maintenance/scripts/wiki-forest-classify.sh \
  [--text TEXT] [--namespace NS] [--tags TAGS]
```

| | |
|---|---|
| **Stdout** | Exactly one of `TypeTheory` · `Tooling` · `Brain` · `IKP` · `REVIEW` |
| **Exit** | `0` success · `2` usage error |
| **I/O** | No network, no wiki reads/writes, **no path resolution** |
| **Fixtures** | `.claude/skills/wiki-maintenance/tests/wiki-forest-classify.bats` |

### 3.1 Inputs

| Flag | Meaning |
|---|---|
| `--text` | Free-text summary of the source (title + abstract-level concern) |
| `--namespace` | Optional vault namespace or path hint (`TypeTheory/…`, `People/…`, `Optics/…`) |
| `--tags` | Optional tag string (space/comma separated) |

### 3.2 Namespace hard rules (from page-map)

| Namespace top segment | Destination |
|---|---|
| `TypeTheory/` | TypeTheory |
| `Tooling/` | Tooling |
| `People/` | Brain |
| `Optics/` | TypeTheory unless IKP design/impl keywords → IKP (conflict → REVIEW) |
| `Content/`, `Reference/`, `Learning/` | Keyword split (below); default TypeTheory if no hit |
| `Brain/` / `IKP/` | Brain / IKP |

### 3.3 Keyword extras (new-source free text)

Implemented as case-insensitive substrings in the classifier (not the 199-row migration
inventory). Illustrative sets:

| Class | Example signals |
|---|---|
| **IKP** | InductiveKeyPath, `#inductive`, `@GADT`, `@Prism`, IKP design/impl, `Sources/Inductive` |
| **Tooling** | Claude Code, DSPy, LangGraph, skill-self-play, verification loop, agent harness, `.claude/skills` |
| **Brain** | `People/`, forest hub, wiki-forest registry, biography |
| **TypeTheory** | type theory, Yoneda, profunctor optics, HoTT, ownership manifesto, existential types |

**Conflict:** two or more of {IKP, Tooling, Brain} → **REVIEW**.  
**Empty inputs:** **REVIEW**.  
**Explicit review markers:** `⚠ review`, `needs review`, `#review` → **REVIEW**.  
**No signals (free text only):** **REVIEW** (do not guess).

---

## 4. Write-root resolution (supersedes kit write-table)

### 4.0 Kit write-table (0.3.22) — historical, superseded

The kit land locked a write **table** (often called “plan D6” in that plan’s Decision Log —
**not** the same as **this** plan’s D6 CLI protocol):

| Destination | Kit write target (0.3.22) |
|---|---|
| `IKP` | Invent / use local `$ROOT/wiki` |
| `TypeTheory` / `Tooling` / `Brain` | Package staging only |
| `REVIEW` | No write |

That table **assumed** a local `$ROOT/wiki` for IKP and, on missing cache, forced single-wiki
fallback. Agents recovered by **cloning** `*.wiki.git` into the package worktree. That recovery
path is **forbidden** under write-root resolution.

**Do not** use “D6” for the write table going forward. Use:

- **kit write-table (0.3.22)** — superseded table above
- **D6 (resolve CLI)** — this plan’s KEY=value protocol (§4.3 / Decision Log D6)

### 4.1 Unresolved policy (D1)

When no live vault root is found for a destination (including **IKP**):

| STATUS | MODE | ROOT |
|---|---|---|
| `unresolved` | `staging` | `$PKG/.claude/wiki-forest/staging/<Dest>` |

Always stage — **never** invent `$PKG/wiki` via clone. Halt is not a resolver status; agents
may refuse to write if the user requires live-only, but the script defaults to staging paths.

### 4.2 Resolve order (D2 — env-only this land)

```text
WIKI_ROOT_<DEST>  → set AND existing directory → STATUS=resolved MODE=live ROOT=<abs>
# else for IKP only:
$PKG/wiki         → existing directory → STATUS=resolved MODE=live ROOT=<abs $PKG/wiki>
# else:
unresolved → MODE=staging ROOT=$PKG/.claude/wiki-forest/staging/<Dest>
```

| Env key | Destination |
|---|---|
| `WIKI_ROOT_IKP` | IKP |
| `WIKI_ROOT_TypeTheory` | TypeTheory |
| `WIKI_ROOT_Tooling` | Tooling |
| `WIKI_ROOT_Brain` | Brain |

- Env wins over `$PKG/wiki` for IKP when both exist.
- Non-IKP destinations have **no** package-relative invent path — env or staging only.
- Registry / cache `local_path` is **out of scope** this land (env-only).
- Resolve only **existing** directories (no create-on-miss for live roots).

### 4.3 Resolve CLI protocol (D6)

Script: `.claude/skills/wiki-maintenance/scripts/wiki-forest-resolve-root.sh`

```bash
# usage
wiki-forest-resolve-root.sh --dest TypeTheory|Tooling|Brain|IKP|REVIEW
```

Normative KEY=value stdout (exactly these keys, one per line, stable order):

```text
STATUS=...
MODE=...
ROOT=...
```

| Case | STATUS | MODE | ROOT |
|---|---|---|---|
| Live checkout found | `resolved` | `live` | absolute path to vault root |
| Unresolved (any dest including IKP) | `unresolved` | `staging` | absolute path `$PKG/.claude/wiki-forest/staging/<Dest>` |
| Dest is REVIEW | `review` | _(empty)_ | _(empty)_ |

```bash
# resolved live (WIKI_ROOT_TypeTheory set to existing dir)
STATUS=resolved
MODE=live
ROOT=/abs/path/to/TypeTheory.wiki

# unresolved → staging (any dest, including IKP when no live root)
STATUS=unresolved
MODE=staging
ROOT=/abs/path/to/pkg/.claude/wiki-forest/staging/TypeTheory

# REVIEW destination
STATUS=review
MODE=
ROOT=
```

| | |
|---|---|
| **Exit** | `0` success · `2` usage error (bad `--dest` / missing args) |
| **Package root** | `git rev-parse --show-toplevel` |
| **Mkdir** | Staging ROOT mkdir is **ingest’s job**. Resolver does **not** create directories by default. Optional `--mkdir-staging` may exist; bats default is no mkdir. |
| **Forbidden** | Must **not** call `git clone` or `git init` under package root; must **not** create `$PKG/wiki`. |
| **Fixtures** | `.claude/skills/wiki-maintenance/tests/wiki-forest-resolve-root.bats` |

### 4.4 No clone-into-worktree (D3)

Invariant for ingest: no skill step, resolve script, or rehearsal may run
`git clone …wiki.git` targeting `$PKG/wiki` or any path under the package worktree.

Not an ingest recovery path:

- `wiki-forest-preflight.sh` (any form)
- `wiki-forest-sync.sh` **without** `--cache-only`
- package-root `sync-github-wiki-slugs.sh` as a vault substitute

### 4.5 Write if resolved (D4)

| STATUS / MODE | Write behavior |
|---|---|
| `resolved` / `live` | Write under `ROOT` vault namespaces |
| `unresolved` / `staging` | Write under staging `ROOT` with provenance; **no agent push** |
| `review` | **No page write**; report for human |

Foreign / sibling vaults pointed at via env are first-class live write roots. Publish of
staging or foreign remotes remains a maintainer runbook (non-goal for agent land).

Provenance on staging pages follows federation migrate conventions when the skill creates
files (`migrated-from` / ingest notes as needed).

---

## 5. Skill gate — missing cache (D5; supersedes kit invent fallback)

When `.claude/wiki-forest/wiki-forest.json` is **absent**:

1. Run `wiki-forest-sync.sh --cache-only` **once** (best-effort).
2. **Warn** if cache is still missing (routing stubs may be thinner; classification still runs).
3. **Always classify** with the pure classifier (no cache I/O).
4. **Always resolve** write root; write live or stage per §4.
5. **Never** invent `$PKG/wiki` because cache was missing.

Cache absence is a **warn**, not a force to single-wiki invent. Classifier purity is unchanged.

---

## 6. Non-Goals

- Grounded / quality-gate ingest (`docs/specs/2026-07-29-grounded-ingest-design.md`).
- Live maintainer publish of staging trees or foreign wiki remotes as an agent land step.
- Replacing page-map migration inventory rows (classifier is for **new** sources).
- Registry `local_path` schema in canonical `wiki-forest.json` (env-only resolve this land).
- Rewriting preflight / stub-generation clone internals (ingest must not invoke them as recovery).

---

## 7. Verified by

```bash
bats .claude/skills/wiki-maintenance/tests/wiki-forest-classify.bats
bats .claude/skills/wiki-maintenance/tests/wiki-forest-resolve-root.bats
```

Classifier covers TypeTheory / Tooling / Brain / IKP / REVIEW.  
Resolver covers env vs `$PKG/wiki`, unresolved staging (all dests), REVIEW, usage errors, and
no-clone side effects. End-to-end matrix: `docs/specs/2026-07-31-forest-ingest-rehearsal.md`.
