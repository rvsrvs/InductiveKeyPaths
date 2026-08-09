---
name: wiki-lint
description: This skill should be used when asked to lint, prune, health-check, or report the status of the wiki, or to find orphan or stale pages, broken references, or index drift.
---

# Wiki Lint

The upkeep operation of the `wiki-*` suite: check the wiki's health, report its
metrics, and demote cold pages from routing — never deleting anything. All page
schema, routing, and access-log formats live in
[`wiki-standards`](../wiki-standards/SKILL.md); this skill navigates there rather
than restating them. Obsidian vault (authoring) + GitHub wiki (publishing) only;
no Logseq.

Each mode is a thin layer over one script that emits machine-readable candidates;
this skill applies the judgment (which findings to fix, which demotions to
confirm). The scans stay in the scripts; the decisions stay here.

## Preservation invariant

`prune` **demotes only — it never deletes.** The canonical statement lives once in
[`wiki-standards`](../wiki-standards/SKILL.md): nothing in the wiki is ever
deleted. `scripts/prune-lru.sh` contains no `rm`; a demotion moves a page's routing
line from a hub's `### Index` into its `### Archive` and sets an `archived::`
marker, leaving the file, its content, and its incoming `[[links]]` in place —
greppable as an L3 fallback and re-promotable on the next query hit.

## Path discipline

Resolve the vault root via `wiki-root.sh` before invoking any script (works from any slot worktree):

```bash
REPO=$(git rev-parse --show-toplevel)   # worktree root — for .claude/ paths only
source "$REPO/.claude/scripts/lib/wiki-root.sh"
# $WIKI_ROOT — vault path (.worktrees/wiki), correct from any context
```

Pass `$WIKI_ROOT` as the VAULT_ROOT argument to each script below.

## Modes

Run against the vault root (pass `$WIKI_ROOT` as the argument, or `cd` into it first).

| Mode | Script | Emits |
| --- | --- | --- |
| `lint` | [`scripts/lint-scan.sh`](scripts/lint-scan.sh) | orphans, broken refs, stale, empty, weak cross-refs, credential leaks, index drift, root knowledge pages |
| `prune` | [`scripts/prune-lru.sh`](scripts/prune-lru.sh) | cold-page **demote candidates** (no access in N months, default 6) |
| `status` | [`scripts/status-metrics.sh`](scripts/status-metrics.sh) | counts, per-namespace / per-type breakdown, live-vs-archive index sizes, git activity |
| `markdown` | [`scripts/markdown-lint-all.sh`](scripts/markdown-lint-all.sh) | Full-pass markdownlint structure + vale prose (skills tree only) |

### lint

```bash
REPO=$(git rev-parse --show-toplevel)
source "$REPO/.claude/scripts/lib/wiki-root.sh"
/opt/homebrew/bin/bash "$REPO/.claude/skills/wiki-lint/scripts/lint-scan.sh" "$WIKI_ROOT"
```

Each finding is `SEVERITY\tCHECK\tPAGE\tdetail` (`critical` / `warning` / `info`).
Report them grouped by severity. The check tokens map to the rules in
[schema.md](../wiki-standards/references/schema.md) and
[hub-index-routing.md](../wiki-standards/references/hub-index-routing.md):
`orphan`, `missing-type`, `stale`, `broken-ref`, `empty-page`, `weak-crossref`,
`credential-leak`, `index-drift-orphan`, `index-drift-unrouted`,
`root-knowledge-page`.

On `--fix`, apply judgment-backed backfills — do not automate them blindly:

- `index-drift-unrouted` → generate a routing line (page title + a one-sentence
  description from the first content block + the page's `#tags`) and insert it into
  the namespace hub's `### Index`, in the format from
  [hub-index-routing.md](../wiki-standards/references/hub-index-routing.md).
- `index-drift-orphan` → the routing line points at a missing page; remove the
  stale line (the page is already gone — this is not a deletion of wiki content).
- `stale` → downgrade the page's `confidence` from `high` to `stale`.
- `broken-ref` → propose a stub page or fix the link; never auto-create silently.
- `credential-leak` → stop and surface to the user; never auto-edit a secret.
- `root-knowledge-page` → move the page under the correct namespace folder, rewrite
  wikilinks to `[[NS/Page]]`, add a hub routing line, then slug-sync + hide (or
  publish). Never “fix” by deleting the page.

Never fix by deleting a page. After fixes, hand publishing to
[`wiki-maintenance`](../wiki-maintenance/SKILL.md) and commit the structural change.

### prune

```bash
REPO=$(git rev-parse --show-toplevel)
source "$REPO/.claude/scripts/lib/wiki-root.sh"
/opt/homebrew/bin/bash "$REPO/.claude/skills/wiki-lint/scripts/prune-lru.sh" [--months N] "$WIKI_ROOT"
```

The script parses `Reference/Access-Log` (format in
[access-log.md](../wiki-standards/references/access-log.md)), derives the last
access per page, and emits `CANDIDATE\tPAGE\tlast-access\tage-months` for pages
gone cold, plus `EXEMPT` lines (hubs, the access-log, already-archived pages, and
active projects are never demoted). **Show the candidate list to the user before
any write.** For each confirmed candidate, apply the demotion by hand:

1. Add `archived:: <today>` to the page's frontmatter (never touch `created` /
   `updated`). For `entity` pages also set `status: archived`; for `project` /
   `knowledge` pages do **not** set an out-of-enum status — the `archived::` marker
   is the demotion signal (see [schema.md](../wiki-standards/references/schema.md)).
2. Move the routing line verbatim from the hub's `### Index` into its `### Archive`.
3. Do not rename the page or move the file — linking is by page name; a move would
   break every incoming `[[link]]`.

Then commit the structural change (hub index + page frontmatter).

### status

```bash
REPO=$(git rev-parse --show-toplevel)
source "$REPO/.claude/scripts/lib/wiki-root.sh"
/opt/homebrew/bin/bash "$REPO/.claude/skills/wiki-lint/scripts/status-metrics.sh" "$WIKI_ROOT"
```

Emits `METRIC\tkey\tvalue` lines: total pages, per-namespace and per-type
breakdown, total cross-references, live-vs-archive index sizes, newest
`archived::` date (last prune), and 7-/30-day git activity. Present them as a
dashboard. Pair with a `prune --months N` dry run to show the demote-ready cold
count and recommend a prune when it is high. `status` never modifies a page.

### markdown

```bash
.claude/skills/wiki-lint/scripts/markdown-lint-all.sh [VAULT_ROOT]
```

The report-only full pass complementing per-ingest / per-commit gates (which see
only changed files). It runs markdownlint-cli2 over all content pages (structure,
respecting `.markdownlint-cli2.jsonc` ignores) and vale error-level over
`.claude/skills/**` (prose; content pages are vale-ungated per `.vale.ini`). It
never `--fix`es and never stages — present the findings as a backlog to triage,
then fix per page and hand publishing to
[`wiki-maintenance`](../wiki-maintenance/SKILL.md). Structure config is
`.markdownlint.json`; prose styles are `.vale/styles/InductiveKeyPath/`. `wiki-ingest`
Phase 4 runs the changed-file gate; this mode is the whole-vault sweep.

## Fixture

[`tests/preservation-test.sh`](tests/preservation-test.sh) asserts the invariant:
after `prune-lru.sh` runs on the fixture vault under `tests/fixture/`, the cold
page still exists on disk, its content and `[[links]]` are intact, the script
flags it as a demote candidate, and no page file is removed. Run it with
`bash .claude/skills/wiki-lint/tests/preservation-test.sh`.

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
