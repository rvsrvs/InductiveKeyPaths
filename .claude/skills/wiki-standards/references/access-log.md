# Access-Log

The wiki's LRU signal plus routing transparency: an append-only record of which
pages were read and why. `wiki-query` appends to it; `wiki-lint prune` and
`status` parse it to find cold pages. Obsidian only.

## Location

One page: `Reference/Access-Log` (file `Reference/Access-Log.md`). Frontmatter
marks it and exempts it from orphan / stale / demote rules:

```markdown
---
access-log: true
type: reference
created: 2026-01-01
---
## Log (append-only, newest at bottom)
- 2026-06-07 -- [[Tech/Strapi]] -- query -- matched: "Strapi 5 -- ports, deploy, migration"
- 2026-06-07 -- [[Projects/GEO]] -- query -- matched: "L3-grep: geo strategy"
```

## Line format

One line per page **read in full**:

```text
- <ISO-date> -- [[NS/Page]] -- query -- matched: "<reason>"
```

- `<ISO-date>` — `YYYY-MM-DD`.
- `[[NS/Page]]` — the page read.
- `query` — the operation (fixed literal today).
- `matched: "<reason>"` — routing transparency: **why** the page was picked. On
  index routing, the hub `### Index` description or `#tag` that matched the
  question; on the L3 fallback, the grep term. **≤ 60 chars**, in quotes.

## Rules

- **Log only pages read in full** — never the Stage-1 hub-index reads (see
  [hub-index-routing.md](hub-index-routing.md)).
- **Append-only, newest at bottom.** No per-query git commit — the append is
  non-structural and rides along with the next prune / lint / ingest commit,
  avoiding read-churn in the git-tracked wiki.
- **`matched:` is additive.** Legacy lines without it stay valid (the field is
  optional-backward).
- **Parsing is positional.** prune / status split each line on ` -- ` and take the
  date and `[[page]]` from fixed positions; the `matched:` suffix is irrelevant to
  LRU aggregation and does not affect parsing.
- **This page is exempt** from orphan, stale, and demote rules.

## LRU consumption

`wiki-lint prune` derives the last-access date per page from the newest matching
log line (a page never logged uses its `created` date as a proxy), then flags
pages with no access in N months (default 6) as demote candidates. Demotion moves
the routing line to `### Archive` and sets `archived::` — it never deletes the
file (preservation invariant, stated once in [../SKILL.md](../SKILL.md)).
