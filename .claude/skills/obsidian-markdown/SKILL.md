---
name: obsidian-markdown
description: This skill should be used when the user is creating or editing Obsidian Flavored Markdown files.
source: https://github.com/kepano/obsidian-skills/tree/main/skills/obsidian-markdown
allowed-tools: Read, Write, Edit
metadata:
  tier: pack
  pack: knowledge
  invocation: discovered
---

# obsidian-markdown

Create and edit valid Obsidian Flavored Markdown. Obsidian extends CommonMark and GFM with wikilinks, embeds, callouts, properties, comments, and other syntax. This skill covers only Obsidian-specific extensions — standard Markdown (headings, bold, italic, lists, quotes, code blocks, tables) is assumed knowledge.

## Workflow: Creating an Obsidian Note

1. **Add frontmatter** with the properties required for the page type (see [Properties](#properties-frontmatter) below). See [PROPERTIES.md](references/PROPERTIES.md) for all property types.
2. **Write content** using standard Markdown for structure, plus Obsidian-specific syntax below.
3. **Link related notes** using wikilinks (`[[Note]]`) for internal vault connections, or standard Markdown links for external URLs.
4. **Embed content** from other notes, images, or PDFs using the `![[embed]]` syntax. See [EMBEDS.md](references/EMBEDS.md) for all embed types.
5. **Add callouts** for highlighted information using `> [!type]` syntax. See [CALLOUTS.md](references/CALLOUTS.md) for all callout types. Note: callouts do not render on the GitHub wiki — use standard blockquotes for pages that will be published. See [GITHUB-COMPAT.md](references/GITHUB-COMPAT.md).
6. **Confirm** frontmatter is valid YAML and all wikilink targets exist in `wiki/`.

> When choosing between wikilinks and Markdown links: use `[[wikilinks]]` for notes within the vault (Obsidian tracks renames automatically) and `[text](url)` for external URLs only.

## Internal Links (Wikilinks)

```markdown
[[Note Name]]                          Link to note
[[Note Name|Display Text]]             Custom display text
[[Note Name#Heading]]                  Link to heading
[[Note Name#^block-id]]                Link to block
[[#Heading in same note]]              Same-note heading link
```

Define a block ID by appending `^block-id` to any paragraph:

```markdown
This paragraph can be linked to. ^my-block-id
```

## Embeds

Prefix any wikilink with `!` to embed its content inline:

```markdown
![[Note Name]]                         Embed full note
![[Note Name#Heading]]                 Embed section
![[image.png]]                         Embed image
![[image.png|300]]                     Embed image with width
```

See [EMBEDS.md](references/EMBEDS.md) for audio, video, search embeds, and external images.

## Callouts

```markdown
> [!note]
> Basic callout.

> [!warning] Custom Title
> Callout with a custom title.

> [!faq]- Collapsed by default
> Foldable callout (- collapsed, + expanded).
```

Common types: `note`, `tip`, `warning`, `info`, `example`, `quote`, `bug`, `danger`, `success`, `failure`, `question`, `abstract`, `todo`.

See [CALLOUTS.md](references/CALLOUTS.md) for the full list with aliases, nesting, and custom CSS callouts.

## Properties (Frontmatter)

Required properties depend on the page `type`. The five wiki page types and their required fields (from `wiki-standards/references/schema.md`):

**`hub`** — namespace landing page:

```yaml
---
type: hub
tags:
  - optics
created: 2024-01-15
---
```

**`knowledge`** — deep, reusable knowledge:

```yaml
---
type: knowledge
tags:
  - optics/lens
created: 2024-01-15
updated: 2024-06-01
confidence: high
---
```

**`entity`** — a concrete thing tracked over time:

```yaml
---
type: entity
tags:
  - tooling
created: 2024-01-15
updated: 2024-06-01
status: active
---
```

**`project`** — an in-flight or completed body of work:

```yaml
---
type: project
tags:
  - optics
created: 2024-01-15
updated: 2024-06-01
status: active
---
```

**`feedback`** — a captured correction or lesson:

```yaml
---
type: feedback
tags:
  - tooling
created: 2024-01-15
updated: 2024-06-01
---
```

Optional on any type: `aliases` (Obsidian only — do not rely on aliases for GitHub wiki routing).

> **Frontmatter is publicly visible on the GitHub wiki** — it renders as a table at the top of every published page. Never put credentials, tokens, or private identifiers in any frontmatter field. See [GITHUB-COMPAT.md](references/GITHUB-COMPAT.md).

See [PROPERTIES.md](references/PROPERTIES.md) for all property types, tag syntax rules, and advanced usage. Property semantics (`status` enums, `confidence` values) are defined in `wiki-standards/references/schema.md`.

## Tags

```markdown
#tag                    Inline tag
#nested/tag             Nested tag with hierarchy
```

## Comments

```markdown
This is visible %%but this is hidden%% text.
```

## Obsidian-Specific Formatting

```markdown
==Highlighted text==                   Highlight syntax
```

## Math (LaTeX)

```markdown
Inline: $e^{i\pi} + 1 = 0$

Block:
$$
\frac{a}{b} = c
$$
```

## Diagrams (Mermaid)

````markdown
```mermaid
graph TD
    A[Start] --> B{Decision}
```
````

Note: DocC does not render Mermaid. Use `/knowledge:mermaid-diagram` skill for wiki `.md` files; use static images for `.docc` files.

## References

- [CALLOUTS.md](references/CALLOUTS.md) — full callout types with aliases and nesting
- [EMBEDS.md](references/EMBEDS.md) — audio, video, search embeds, external images
- [PROPERTIES.md](references/PROPERTIES.md) — frontmatter property types and default properties
- [TAGS.md](references/TAGS.md) — inline tag syntax, allowed characters, and nesting rules
- [GITHUB-COMPAT.md](references/GITHUB-COMPAT.md) — which syntax renders on the GitHub wiki browser vs Obsidian only
- [Obsidian Flavored Markdown](https://help.obsidian.md/obsidian-flavored-markdown)

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
