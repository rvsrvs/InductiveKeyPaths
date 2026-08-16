---
name: obsidian-defuddle
description: This skill should be used when the user provides a URL and says anything like "read this", "fetch this page", "summarize this article", or "look at this link".
source: https://github.com/kepano/obsidian-skills/tree/main/skills/defuddle
allowed-tools: Bash(defuddle *)
metadata:
  tier: pack
  pack: knowledge
  invocation: discovered
---

# Defuddle

Use Defuddle CLI to extract clean readable content from web pages. Prefer over WebFetch for standard web pages — it removes navigation, ads, and clutter, reducing token usage. If the URL ends in `.md`, use WebFetch directly instead — the content is already markdown.

If not installed: `npm install -g defuddle`

## Usage

Always use `--md` for markdown output:

```bash
defuddle parse <url> --md
```

Save to file:

```bash
defuddle parse <url> --md -o content.md
```

Extract specific metadata:

```bash
defuddle parse <url> -p title
defuddle parse <url> -p description
defuddle parse <url> -p domain
```

## Output formats

| Flag | Format |
|------|--------|
| `--md` | Markdown (default choice) |
| `--json` | JSON with both HTML and markdown |
| (none) | HTML |
| `-p <name>` | Specific metadata property |

## Wiki ingest workflow (canonical)

When ingesting a URL via `knowledge:wiki-ingest` Phase 1, run three metadata calls before the full content fetch — these feed directly into wiki page frontmatter:

```bash
TITLE=$(defuddle parse <url> -p title)
DESC=$(defuddle parse <url> -p description)
DOMAIN=$(defuddle parse <url> -p domain)
CONTENT=$(defuddle parse <url> --md)
```

Use `TITLE` for the page name, `DESC` for the hub routing-line description, and `DOMAIN` for a `source:` property.

## Failure-mode fallback chain

Some pages cannot be scraped cleanly (paywalled, JS-only SPAs, PDFs, binary downloads). Apply in order:

1. **defuddle** — try first; check output is non-empty and not just boilerplate nav.
2. **WebFetch** — if defuddle returns empty or garbled content, fall back to `WebFetch`.
3. **Surface to user** — if both fail, report the URL as unscrapable, record the source in the wiki page as `source: <url>` with `confidence: stale`, and content must be added manually.

Never silently ingest an empty or near-empty page.

## Temp file convention

When saving with `-o`, write to `/tmp/defuddle-<slug>.md` where `<slug>` is a short URL-derived identifier. Delete after the ingest phase completes:

```bash
defuddle parse <url> --md -o /tmp/defuddle-apple-com.md
# … process the file …
rm /tmp/defuddle-apple-com.md
```
