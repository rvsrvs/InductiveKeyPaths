# Professional Style Guide and Architecture Layout Techniques

Load this file for Step 3 when generating architecture diagrams or diagrams for documentation or publication.

## Architecture Diagram Layout: Junction Technique

When generating `architecture-beta` diagrams, use `junction` nodes as invisible anchor points on a virtual grid to control component placement precisely. Direct edges between services often produce unexpected positioning.

### Without junctions (unpredictable layout)

```mermaid
lb:R --> L:scim
lb:R --> L:webapi
```

### With junctions (controlled vertical/horizontal placement)

```mermaid
junction j_lb_r
lb:R -- L:j_lb_r
junction j_scim_l
j_lb_r:T -- B:j_scim_l
j_scim_l:R --> L:scim
junction j_webapi_l
j_lb_r:B -- T:j_webapi_l
j_webapi_l:R --> L:webapi
```

Place junctions on all four sides of components to anchor them on the grid.

### Floating components (no logical connection to others)

Use a junction with the `{group}` modifier to position without implying a relationship:

```mermaid
junction j_acd_t
j_algolia_proc_b{group}:B -- T:j_acd_t
j_acd_t:B -- T:acd
```

## Professional/Publication Style

Apply when generating diagrams for documentation, papers, or technical writeups.

### Visual Standards

- **White background** — no decorative patterns or gradients
- **Sans-serif fonts** — Arial or Helvetica; minimum 14pt equivalent
- **Restrained color palette** — 3-5 coordinated colors, not rainbow
- **Print-friendly** — must be readable in grayscale
- **Thin solid borders** — 2-3px, professional colors

### Layout Standards

- **Horizontal flow** — left-to-right is standard for pipelines
- **Clear grouping** — use subtle background boxes for related modules
- **Consistent sizing** — similar components get similar sizes
- **Balanced whitespace** — not cramped, not sparse

### Arrow Standards (CRITICAL)

- **Thick strokes** — 4-6px minimum (thin arrows disappear when printed/zoomed out)
- **Clear arrowheads** — large, filled triangular heads
- **Dark colors** — black or dark gray (#333333); avoid colored arrows
- **Labeled** — every arrow should indicate what data or control flows through it
- **No crossings** — reorganize layout to avoid arrow crossings
- **CORRECT DIRECTION** — always verify arrows point to the right target

### Recommended Color Palette

| Role | Color |
|------|-------|
| Inputs | Green (#10B981) |
| Encoders/Processors | Blue (#2563EB) |
| Fusion/Combination | Purple (#7C3AED) |
| Outputs | Orange (#EA580C) |
| Arrows | Dark gray (#333333) |
| Background | White (#FFFFFF) |

### What to Avoid

- Rainbow color schemes
- Hairline arrows
- Heavy drop shadows or glow effects
- 3D effects or perspective
- Excessive icons
- Text too small to read when rendered at 72dpi
