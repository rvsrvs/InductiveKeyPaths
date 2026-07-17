# Wiki (`wiki/`) notes

The `wiki/` tree is an Obsidian-style knowledge vault for this project. It is not Swift package source.

## When editing wiki notes

1. Load **`obsidian-markdown`** (`.claude/skills/obsidian-markdown/SKILL.md`)
2. Prefer **wikilinks** `[[Note]]` for in-vault links; Markdown links only for external URLs
3. Use frontmatter properties, callouts, and embeds per that skill’s references
4. For diagrams in wiki markdown, use **`mermaid-diagram`**; DocC does not render Mermaid

## Related skills / commands

| Need | Use |
|---|---|
| Structured wiki workflow | `.claude/commands/wiki.md` (`/wiki`) |
| Obsidian CLI / vault ops | `obsidian-cli` |
| Fetch and clean a web page into notes | `obsidian-defuddle` |

## Do not mix concerns

- Do not put production Swift into `wiki/`
- Do not treat wiki prose as a substitute for `Evolution.md` or plan checklists
- When a phase updates both code and docs, keep gates separate: Swift build/lint for code; Obsidian conventions for `wiki/`
