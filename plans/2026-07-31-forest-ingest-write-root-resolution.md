# Forest-ingest write-root resolution (no worktree vault clone)

> **Release:** patch
> **Landed:** 0.3.24
>
> Generated projection of the `kind:plan` git-bug graph — do not edit by hand.
> Regenerate with `plan-project.sh plan <id>`; edit the bug, not the generated projection.

---

**Label / filename:** `2026-07-31-forest-ingest-write-root-resolution`  
**Source design bug:** `df8e73a` (`design`, `kind:bug`) — _wiki-ingest: resolve forest write roots — no worktree vault clone_
## Overview

Follow-on to Plan `2026-07-31-claude-kit-extraction-for-forest-aware-wiki-skills`
(landed **0.3.22**), which froze a pure forest **classifier** and a locked write table
(**kit write-table / contracts §4**, historically labeled “plan D6” in that plan: IKP →
`$ROOT/wiki`, non-IKP → package staging). That table still **assumes** a local `$ROOT/wiki`
for IKP and, on missing cache, forces single-wiki fallback — which pushed agents to **clone**
`*.wiki.git` into the code worktree to “make ingest work.”

User requirement (bug `df8e73a`):

> wiki-ingest should not require us to clone a vault into this worktree. It should be able
> to work on the forest wiki in other repos.

This plan delivers **write-root resolution** so ingest:

1. resolves a concrete vault root per forest destination from **env or existing checkouts**
   (including sibling / other-repo paths);
2. writes to that root when it exists (`MODE=live`);
3. otherwise **stages** under `.claude/wiki-forest/staging/<Dest>/` (`MODE=staging`) —
   **never** invents a vault via `git clone` into the package worktree;
4. hardens `wiki-ingest` skill prose and a fixture-testable resolve script so agents cannot
   re-encode the wrong recovery path.

**Tooling/meta only** — no Swift library sources, no `Package.swift`.

Interview defaults (AskUserQuestion UI declined 2026-07-31; captured from design bug +
recommended plan-create answers): primary deliverable = resolver + contracts + skill gate;
release = **patch**; no live multi-wiki **publish**; no Package.swift; incorporate `df8e73a`.

Plan-review (2026-07-31) applied: locked IKP-unresolved → staging; env-only resolve this plan;
normative resolve CLI in contracts; rename kit “D6” → kit write-table; expanded Exports gates.

### Architectural Notes

Decision Log **D1–D7** prose is the Architectural Notes stand-in for this plan (peer tooling
plans; no separate Architectural Notes section).

### Delivered vs. deferred

| | End of kit plan (0.3.22) | This plan end state |
|---|---|---|
| Classifier | Pure `wiki-forest-classify.sh` + fixtures | Unchanged (still pure; no path I/O) |
| Write targets | IKP → `$ROOT/wiki`; non-IKP → staging; missing cache → single-wiki invent fallback | **Resolved live roots** when present; else **staging** (all dests including IKP); **no** clone-into-worktree; missing cache → `--cache-only` then classify+resolve (never invent `$ROOT/wiki`) |
| Foreign / sibling vaults | Not a first-class write root | **Write if resolved** to existing dir via env; no agent push |
| Live publish of staging / foreign | Deferred (runbook) | Still deferred |
| Registry `local_path` schema | N/A | **Deferred** (env-only this plan; OQ2 closed) |
| Preflight/stub temp clones | Present in maintenance scripts | **Not rewritten** this plan; ingest **must not** invoke them as recovery (OQ3 closed for skill path) |
| Kit install / skill coalesce | Deferred | Still deferred |

### Unchanged behaviors

- **No Swift / `Package.swift` / DocC / Vision** product API changes.
- **Classifier** remains pure (stdout destination only; no network, no path resolution).
- **Master-safe land** unchanged (bot never merges / never pushes `master`).
- **Knowledge-preservation** wiki rules unchanged (append, hub routing, no silent delete).
- **Federation topology** (Brain + TypeTheory + Tooling + IKP) unchanged.
- Existing forest scripts keep contracts unless a phase explicitly extends them.

---

## Non-Goals

- **Live maintainer publish** of staging trees or foreign wiki remotes (`push-wiki` to other
  owners’ wikis as an agent land step).
- **Machine-wide kit install** at `~/.claude` / skill-set coalescing / `skill promote`
  implementation.
- **Grounded / quality-gate ingest** (`docs/specs/2026-07-29-grounded-ingest-design.md`).
- Replacing or rewriting `wiki-forest-classify.sh` matrix / fixtures (unless a one-line call
  site for resolve is needed).
- Formal **registry `local_path` schema** in canonical `wiki-forest.json` (env-only resolve).
- Rewriting **wiki-forest-preflight.sh** / stub-generation clone internals (follow-up OK).
- Making **Tooling** the kit repo’s own wiki; further forest fan-out beyond current four.
- Any Swift library work.
- Automatically **deleting** accidental worktree `wiki/` clones (document only; local/
  gitignored).

---

## Risks & Mitigations

| Risk | Likelihood | Mitigation |
|---|---|---|
| Agents keep cloning vaults into the worktree | High | D3 hard skill rule + resolve script never invokes `git clone`; Phase 3 bans preflight/sync (except `--cache-only`) as recovery; rehearsal proves path without `$ROOT/wiki` |
| Resolved foreign path wrong → write pollution | Med | Resolve only **existing** directories; provenance note on non-IKP writes; no auto-push |
| Unresolved IKP looks “broken” vs old invent fallback | Med | Locked default: stage under `staging/IKP/` with clear STATUS; never silent invent |
| Scope creeps into live multi-wiki publish | Med | Non-Goals + D4; plan-review fences |
| Slug-sync run from package root pollutes tree | Med | Skill: slug-sync only on **resolved live** vault root; document package-root anti-pattern |

---

## Global Constraints

- **No Swift / `Package.swift` change.**
- **Operative phase gates (no-Swift plan)** — Swift gates N/A. Use: `shellcheck`, `shfmt -d`
  (`-i 4 -ci`), `script-review`, `bats`; skills: `skill-review` when SKILL.md changes;
  `markdown-review` + `check-doc-links.sh` when docs change.
- **Brew bash-5 only** (`#!/opt/homebrew/bin/bash`); no `mapfile` in raw agent shell.
- **Worktree / master-safe land** project law unchanged.
- **User-question UX** for any mid-implement consent pause.
- Prefer approved executables under `.claude/skills/wiki-maintenance/scripts/` and
  `.claude/scripts/`.
- **Write-root invariants (this plan):** resolve order D2; env keys
  `WIKI_ROOT_IKP` / `WIKI_ROOT_TypeTheory` / `WIKI_ROOT_Tooling` / `WIKI_ROOT_Brain`; never
  invent or `git clone` into `$ROOT/wiki` for ingest; missing-cache path is D5 (not kit
  single-wiki invent); CLI contract is Phase 1 contracts § Write-root resolution.

---

## Decision Log

| ID | Decision | Context | Options considered | Outcome |
|---|---|---|---|---|
| D1 | Unresolved root policy | Need recovery without clone | Halt always / stage always | **Always stage:** unresolved dest → `STATUS=unresolved` `MODE=staging` `ROOT=$PKG/.claude/wiki-forest/staging/<Dest>` (including IKP). **Never** invent `$ROOT/wiki` via clone |
| D2 | Resolve order | Multiple path sources | Cache local_path / env-only / `$ROOT/wiki` first | **This plan env-only:** (1) `WIKI_ROOT_<DEST>` if set and is an existing directory; (2) for **IKP only**, `$PKG/wiki` if that directory already exists; (3) else **unresolved**. No registry `local_path` read this plan |
| D3 | Clone into worktree | Session failure mode | Allow clone / forbid | **Forbid** for ingest: no `git clone` into package worktree; no using preflight/sync (except `--cache-only`) as “make ingest work” recovery |
| D4 | Live foreign write vs staging | “Other repos” requirement | Always staging / write if resolved / full publish | **Write if resolved** (`MODE=live`); **no agent push**. Unresolved → staging. Publish remains runbook |
| D5 | Missing forest cache | Old single-wiki invent | Hard-fail / invent wiki / cache-only | Sequence: try `wiki-forest-sync.sh --cache-only` once → **always classify** (pure; no cache required) → **always resolve** → write live or stage. Cache absence is a **warn**, not a force to `$ROOT/wiki` |
| D6 | Resolve CLI protocol | STATUS vs MODE confusion in draft | MODE alone / STATUS alone | **Both:** `STATUS=resolved\|unresolved\|review`; `MODE=live\|staging\|` (empty when review); `ROOT=` abs path or empty. See Phase 1 samples |
| D7 | Source bug | Track closure | Separate plan without bug link | Plan **implements** `df8e73a`; Phase 5 notes resolution for archive |

### D1 — Unresolved root policy (locked)

Always stage when unresolved (all destinations, including IKP under `staging/IKP/`). Batch-
friendly; gitignored; never clone. Halt is **not** a resolver status — agents may refuse to
write if the user requires live-only, but the script defaults to staging paths.

### D2 — Resolve order (env-only this plan)

```text
WIKI_ROOT_TypeTheory  → existing dir → live TypeTheory vault
WIKI_ROOT_Tooling     → existing dir → live Tooling vault
WIKI_ROOT_Brain       → existing dir → live Brain vault
WIKI_ROOT_IKP         → existing dir → live IKP vault
# else for IKP only:
$PKG/wiki             → existing dir → live IKP vault
# else:
unresolved → staging under .claude/wiki-forest/staging/<Dest>/
```

Registry `local_path` is **out of scope** (Non-Goals / closed OQ2).

### D3 — No clone-into-worktree

Invariant: no skill step, resolve script, or rehearsal may run `git clone …wiki.git` targeting
`$PKG/wiki` or any path under the package worktree for ingest. Invoking
`wiki-forest-preflight.sh` or `wiki-forest-sync.sh` **without** `--cache-only` is not an
ingest recovery path.

### D4 — Write if resolved

Honors “work on forest wiki in other repos” when those checkouts exist and are pointed at via
env. Does not expand agent authority to push foreign remotes.

### D5 — Missing cache sequence

1. If `.claude/wiki-forest/wiki-forest.json` missing → run
   `wiki-forest-sync.sh --cache-only` once (best-effort).
2. Warn if cache still missing (routing stubs may be thinner; classification still runs).
3. Classify with pure classifier (no cache I/O).
4. Resolve write root; live or stage.
5. **Never** invent `$PKG/wiki` because cache was missing.

### D6 — Resolve CLI protocol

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

Exit codes: `0` success; `2` usage error (bad `--dest` / missing args).  
Mkdir of staging ROOT is **ingest’s job** (resolver does not create directories by default;
optional `--mkdir-staging` may exist but bats default is no mkdir).

### D7 — Closes design bug `df8e73a`

Plan phases map to the bug’s outline (contracts → mechanism → skill → rehearsal → docs).

---

---

## Phases at a Glance

| Phase | Status |
|---|---|
| phase-1 | [x] complete |
| phase-2 | [x] complete |
| phase-3 | [x] complete |
| phase-4 | [x] complete |
| phase-5 | [x] complete |
| phase-6 | [x] complete |

---

## Phase `phase-1` — [x]

> **Depends on:** _none (root)_

Extend forest-ingest contracts so write-root resolution, CLI protocol, unresolved policy, and
no-clone are normative — superseding the kit write-table / contracts §4 and the old §5
missing-cache invent fallback.

- **Consumes:** `docs/specs/2026-07-31-forest-ingest-contracts.md` (kit write-table §4,
  missing-cache §5); `df8e73a`; canonical registry (read-only, shape note only)
- **Produces:** Updated contracts doc with:
  - § Write-root resolution (D1–D5)
  - § Resolve CLI (D6 samples + exit codes)
  - env key spellings
  - explicit supersession of kit write-table invent fallback
  - classifier purity unchanged

Design bug `df8e73a` open; kit plan landed (classifier + old write table).

1. Edit `docs/specs/2026-07-31-forest-ingest-contracts.md`:
   - Rename/qualify historical “plan D6 write table” as **kit write-table (0.3.22)** being
     **superseded** by write-root resolution.
   - Add resolve order, env keys, unresolved→staging (incl. IKP), no-clone invariant.
   - Replace §5 missing-cache invent with D5 sequence.
   - Add normative CLI samples (copy from Decision Log D6).
   - Keep classifier pure and unchanged.
2. Lock env keys exactly: `WIKI_ROOT_IKP`, `WIKI_ROOT_TypeTheory`, `WIKI_ROOT_Tooling`,
   `WIKI_ROOT_Brain`.
3. State **env-only** resolve for this land (no `local_path` field required).
4. Cross-link rehearsal doc (updated in Phase 4).

Canonical CLI samples to embed in contracts:

```bash
wiki-forest-resolve-root.sh --dest TypeTheory|Tooling|Brain|IKP|REVIEW

STATUS=resolved
MODE=live
ROOT=/abs/path/to/TypeTheory.wiki

STATUS=unresolved
MODE=staging
ROOT=/abs/path/to/pkg/.claude/wiki-forest/staging/TypeTheory

STATUS=review
MODE=
ROOT=
```

- [x] Contracts supersede kit write-table invent paths; no dual “D6” meaning
- [x] Resolve order, env keys, CLI samples, exit codes, mkdir policy documented
- [x] D5 missing-cache sequence explicit; classifier still pure
- [x] `markdown-review` clean on touched specs
- [x] `check-doc-links.sh` on changed links (if applicable)
- [x] Swift BUILD / format / lint **N/A**

---

---

## Phase `phase-2` — [x]

> **Depends on:** phase-1

Ship a fixture-testable script that implements D2/D1/D6 and never clones.

- **Consumes:** contracts § Write-root resolution + § Resolve CLI
- **Produces:**
  - `.claude/skills/wiki-maintenance/scripts/wiki-forest-resolve-root.sh`
  - `.claude/skills/wiki-maintenance/tests/wiki-forest-resolve-root.bats`

Phase 1 checklist all `[x]`.

1. Implement `wiki-forest-resolve-root.sh` with `# when:` / `# usage:` / `# approved:` headers.
   - `--dest` required; package root via `git rev-parse --show-toplevel`.
   - Stdout exactly D6 KEY=value protocol.
   - **Must not** call `git clone` or `git init` under package root; **must not** create
     `$PKG/wiki`.
   - Do not mkdir staging by default.
2. Bats fixtures (at least):
   - env wins over `$PKG/wiki` for IKP when both exist
   - missing env + missing `$PKG/wiki` → IKP unresolved staging path
   - non-IKP missing env → unresolved staging
   - existing `$PKG/wiki` without env → IKP resolved live
   - `REVIEW` → STATUS=review empty MODE/ROOT
   - bad dest → exit 2
   - no clone side effects under package root
3. `shellcheck` + `shfmt -d` clean; `script-review` on new script.

- [x] Script implements D2 order, D1 staging default, D6 CLI
- [x] Verified by — `bats .claude/skills/wiki-maintenance/tests/wiki-forest-resolve-root.bats`
- [x] `shellcheck` / `shfmt -d` clean
- [x] `script-review` clean (or Must-fix fixed)
- [x] Swift BUILD / format / lint **N/A**

---

---

## Phase `phase-3` — [x]

> **Depends on:** phase-2

Wire `wiki-ingest` to classifier + resolve-root; forbid clone-into-worktree and non-cache-only
forest-sync/preflight as ingest recovery.

- **Consumes:** `wiki-forest-classify.sh`, `wiki-forest-resolve-root.sh`, contracts
- **Produces:** Updated `.claude/skills/wiki-ingest/SKILL.md` including:
  - frontmatter `description` WHEN text
  - Forest routing section
  - Phase 1 Analyze (destination + resolve)
  - Phase 3 write root (live vs staging)
  - Phase 5 slug-sync (live vault only)
  - AGENTS/CLAUDE one-line map updates only if required

Phase 2 checklist all `[x]`.

1. Rewrite Forest routing / ingest phases:
   - Missing cache → D5 (`--cache-only` once, warn, continue).
   - Always classify; always resolve; honor `STATUS`/`MODE`/`ROOT` (D6).
   - `STATUS=review` → no page write.
   - `MODE=live` → write under `ROOT` vault namespaces.
   - `MODE=staging` → write under staging ROOT with provenance.
   - **Hard bans:** no `git clone` into worktree; no `wiki-forest-preflight.sh`; no
     `wiki-forest-sync.sh` except `--cache-only`; no package-root
     `sync-github-wiki-slugs.sh` as vault substitute.
2. Slug-sync / publish: only when `MODE=live` and `ROOT` is set, via vault wrappers
   (`$ROOT/scripts/…` or `cd "$ROOT"` into the **resolved** vault), never package skill ROOT
   mis-detection against the code tree.
3. Update skill description (WHEN-only, ≤ 500 chars) to mention resolve-root / no clone.
4. `skill-review` on skill body (required).

- [x] Skill invokes classify + resolve; write paths match contracts D6
- [x] Explicit no-clone and no-preflight/non-cache-only-sync recovery bans
- [x] Missing-cache path matches D5
- [x] All skill sections that restated kit write-table updated
- [x] `skill-review` — no Must-fix on skill
- [x] Swift BUILD / format / lint **N/A**

---

---

## Phase `phase-4` — [x]

> **Depends on:** phase-3

Prove write-root behavior without cloning a vault into the worktree.

- **Consumes:** resolve script, contracts, temp dirs as fake foreign roots
- **Produces:** Updated `docs/specs/2026-07-31-forest-ingest-rehearsal.md` with green rows for
  resolve + no-clone (no sibling addendum file)

Phase 3 checklist all `[x]`.

1. Rehearsal matrix (scripted where possible):
   - TypeTheory-class text → classify TypeTheory → unresolved → staging ROOT.
   - TypeTheory-class with `WIKI_ROOT_TypeTheory` = temp existing dir → resolved live.
   - IKP-class with **no** `$PKG/wiki` → unresolved staging/IKP; **no** clone.
   - IKP-class with existing wiki dir → resolved live `$PKG/wiki`.
   - REVIEW dest → STATUS=review no write.
2. Confirm no `wiki/.git` created under package by the rehearsal.
3. Record commands + outcomes in rehearsal doc; link from contracts.

- [x] Rehearsal doc updated with resolve / no-clone cases
- [x] No accidental `git clone` into package worktree during rehearsal
- [x] Staging samples gitignored (or cleaned if required)
- [x] `markdown-review` on rehearsal doc
- [x] Swift BUILD / format / lint **N/A**

---

---

## Phase `phase-5` — [x]

> **Depends on:** phase-4

Close the documentation surface and record the patch landing story.

- **Consumes:** Phases 1–4 outputs
- **Produces:** CHANGELOG entries; optional PROJECT/AGENTS/CLAUDE map one-liners; design bug
  comment on `df8e73a`

Phase 4 checklist all `[x]`.

1. CHANGELOG: patch-oriented bullets for resolve script, contracts, skill gate, rehearsal.
2. Ensure contracts + rehearsal cross-link final script paths.
3. `git bug bug comment df8e73a` noting implemented by this plan label (close on land if
   practice requires).
4. No INDEX edit on feature branch (index-fill post-merge).
5. If AGENTS/CLAUDE/PROJECT map lines change: run `check-agents-claude-sync.sh` and
   `/context-review` (or skill equivalent); fix Must-fix.
6. Explicit N/A: no public Swift symbols, DocC, Vision, Evolution table, skill-creator
   (no new skill).

- [x] CHANGELOG updated for phases
- [x] Specs and skill paths consistent
- [x] No `plans/INDEX.md` on branch
- [x] Design bug referenced in CHANGELOG or bug comment
- [x] Public symbols / DocC / Vision / Evolution / skill-creator **N/A**
- [x] `markdown-review` clean on touched docs
- [x] `check-doc-links.sh` clean on touched links
- [x] If AGENTS/CLAUDE/PROJECT touched: sync check + context-review clean
- [x] Swift BUILD / format / lint **N/A**

---

---

## Phase `phase-6` — [x]

> **Depends on:** phase-5

Land via master-safe path; patch version computed at land from release kind.

- **Consumes:** all prior phases committed on `wt/*`
- **Produces:** merge-ready PR; after maintainer squash-merge, annotated tag via
  `plan-tag-on-merge.sh` (bot)

Phase 5 checklist all `[x]`.

1. `plan-land-prep.sh` for this plan label; prospective patch version.
2. `/land-branch` (or push + `gh-pr-create` + `gh-pr-review`); stop at merge-ready — **never**
   merge or push `master`.
3. After maintainer merges: `plan-tag-on-merge.sh` + index-fill PR as usual.
4. Confirm `Landed:` stamp and `plan:` tag trailer bind this label.
5. Close or comment-resolve design bug `df8e73a` after land.

- [x] Working tree clean on feature branch before land prep
- [x] PR merge-ready (`gh-pr-review`); maintainer merges
- [x] Annotated tag on merge commit; `Landed:` matches actual version
- [x] INDEX fill post-merge (correction PR if needed)
- [x] Design bug `df8e73a` closed or commented resolved after land

---
