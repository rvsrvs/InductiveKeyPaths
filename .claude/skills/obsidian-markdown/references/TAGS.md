# Tags Reference

## Inline tag syntax

```markdown
#tag
#nested/tag
#tag-with-dashes
#tag_with_underscores
```

Tags can contain: letters (any language), numbers (not first character), underscores `_`, hyphens `-`, forward slashes `/` (for nesting).

## Frontmatter tag syntax

```yaml
---
tags:
  - tag1
  - nested/tag2
---
```

## Nesting

Use `/` to create a tag hierarchy. A nested tag like `#optics/lens` implies `#optics` — both are searchable. Depth is unlimited but prefer two levels (`#namespace/leaf`) for clarity.

## Tag taxonomy (this vault)

Tags use hierarchical, all-lowercase, `/`-separated naming (`optics/lens`, `theory/category-theory`, `swift/generics`). See `wiki-standards` for the full taxonomy.
