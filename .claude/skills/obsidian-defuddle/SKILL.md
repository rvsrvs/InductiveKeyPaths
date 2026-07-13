---
name: obsidian-defuddle
description: This skill should be used when the user provides a URL and says anything like "read this", "fetch this page", "summarize this article", or "look at this link" — for online documentation, articles, blog posts, or Swift Evolution proposals.
source: https://github.com/kepano/obsidian-skills/tree/main/skills/defuddle
allowed-tools: Bash(defuddle *)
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

