# GitHub Wiki Rendering Compatibility

Which Obsidian Flavored Markdown syntax renders correctly on the GitHub wiki browser.
Use this when authoring pages that will be published via `wiki-maintenance`.

## Rendering matrix

| Syntax | Obsidian | GitHub wiki | Action |
|---|---|---|---|
| `[[Note]]` wikilinks | Yes | Yes — resolves to `/wiki/Note` | Safe; root slug must exist (run slug-sync) |
| `[[NS/Page]]` nested wikilinks | Yes | Yes — resolves to `/wiki/NS-Page` | Safe; requires generated root alias via `sync-github-wiki-slugs.sh` |
| `[[Note\|Display text]]` | Yes | Yes | Safe |
| `[[Note#Heading]]` section link | Yes | Partial — link renders; anchor may not resolve | Verify in browser after publish |
| `![[Note]]` note embed | Yes | No — renders as literal `![[Note]]` text | Replace with a plain `[[Note]]` link or copy the content inline |
| `![[image.png]]` image embed | Yes | No — renders as literal text | Use standard `![alt](path)` instead for published pages |
| `> [!callout]` callouts | Yes | No — renders as a plain blockquote without styling | Use standard `> **Note:**` blockquote for GitHub-safe callouts |
| `==highlight==` | Yes | No — renders as `==text==` literal | Avoid; use **bold** for emphasis instead |
| `%%comment%%` | Yes (hidden) | No — renders as visible text | Remove before publish or wrap in an HTML comment `<!-- -->` |
| `^block-id` markers | Yes | No — renders as visible `^block-id` text | Remove from publishable content |
| `[[Note#^block-id]]` block links | Yes | No | Replace with a heading link or remove |
| Frontmatter YAML block | Properties panel (hidden) | Renders as a markdown table | Frontmatter is **publicly visible** on GitHub — no secrets |
| Fenced code blocks | Yes | Yes | Safe |
| Mermaid fenced blocks | Yes | Yes — GitHub renders Mermaid in wikis | Safe |
| LaTeX `$...$` inline math | Yes | No | Avoid in published pages; use prose descriptions |
| LaTeX `$$...$$` block math | Yes | No | Avoid in published pages; use images or prose |
| Standard GFM (bold, italic, tables, lists) | Yes | Yes | Safe |
| HTML tags | Partial | Yes (GitHub sanitizes) | Use sparingly |

## Frontmatter on GitHub

Frontmatter renders as a table at the top of every GitHub wiki page. All keys and values are publicly visible. Rules:

- No credentials, tokens, or private identifiers in any frontmatter field.
- `type`, `created`, `updated`, `status`, `confidence` are safe metadata — they add useful context for GitHub readers.
- Keep `tags` values clean: hierarchical tags like `optics/lens` render literally in the table.

## Callout alternatives for dual-surface pages

When a page will be published to GitHub, use blockquote variants instead of callouts:

```markdown
> **Note:** This is a note.

> **Warning:** This is a warning.

> **Tip:** This is a tip.
```

These render correctly in both Obsidian (as a blockquote) and GitHub wiki. Reserve `> [!callout]` syntax for Obsidian-only pages (tooling notes, personal learning pages) that will not be published.

## Slug resolution

The `[[NS/Page]]` → `/wiki/NS-Page` mapping depends on the generated root alias existing. After any new nested page is added:

1. Run `sync-github-wiki-slugs.sh` (or publish via `push-wiki.sh`).
2. Verify with `sync-github-wiki-slugs.sh --check`.

See `wiki-maintenance` for the full sync/publish workflow and `wiki-standards/references/github-wiki.md` for slug-collision rules.
