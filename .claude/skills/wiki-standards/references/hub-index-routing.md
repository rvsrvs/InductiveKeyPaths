# Hub-Index-Routing

The wiki's "page table / TLB". Each `hub` page carries an `### Index` of routing
lines — one per child page — so a query reads the cheap hub indexes first, picks
the few most relevant pages by description, then reads only those full pages. No
grep-over-everything. Obsidian only (flat markdown, YAML frontmatter).

## Routing-line format

A routing line is:

```text
[[NS/Page]] -- description #tag #tag
```

- `[[NS/Page]]` — the `[[wikilink]]` to the child page.
- ` -- ` — the separator (space-hyphen-hyphen-space); parsers split on it.
- `description` — one sentence, **≤ 120 chars**, distinctive. It is the routing
  key: keep it terse and specific, no filler ("Notes about …").
- `#tags` — mirror the page's own `#tags`; multi-match across tags is fine.

## Hub sections

A hub page carries exactly two routing sections:

```markdown
## Tech

### Index
- [[Tech/Strapi]] -- Strapi 5 CMS, ports, deploy + migration gotchas #strapi #deploy
- [[Tech/PM2]] -- PM2 process management on the VPS, cwd/reload bug #pm2 #deploy

### Archive
- [[Tech/Legacy-Foo]] -- (demoted 2026-06-07) old Foo stack, replaced by Bar #archived
```

- `### Index` = **live** (routable). A query only routes off these lines.
- `### Archive` = **demoted** (evicted from routing). The page still exists on
  disk and is findable via the L3 grep fallback; only its routing line moved.
- The hub child list **is** the routing index — there is no separate index file.

Every active page belongs in exactly one hub `### Index`. Ingest sets the routing
line; a page with no line is unroutable. `wiki-lint --fix` backfills missing lines.

## Two-stage query contract

The routing lines above drive a two-stage read:

1. **Stage 1 — route (cheap):** parse the question, identify candidate
   namespaces, and read **only** the hub pages for those namespaces. Match the
   question against the `### Index` routing lines (description + `#tags`) and pick
   the ≤ 5 (target 3) most relevant child pages.
2. **Stage 2 — read (targeted):** read **only** the chosen pages (max 3 loaded
   at once, JIT). This is the sole full-page read the query performs.

**L3 grep fallback:** when routing yields nothing useful (namespace unclear, hub
index missing or empty, no routing line matches), fall back to a plain grep across
all pages and take the top 3–5. This is the slow backing-store scan — the
exception, not the default.

**Re-promote on hit:** if the fallback hits an archived page (`archived::` set),
that is a re-hit on an evicted page — move its routing line from `### Archive` back
into `### Index` and drop the `archived::` property.

Access logging for each full-page read is specified in [access-log.md](access-log.md).
The preservation invariant governing `### Archive` is stated once in
[../SKILL.md](../SKILL.md).
