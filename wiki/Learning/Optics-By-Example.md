---
type: knowledge
domain: tech
created: 2026-07-17
updated: 2026-07-17
confidence: high
source: ingest
---

# Learning path — Optics By Example

Study notes for [[Content/Penner-Optics-By-Example-2020]] (Chris Penner, Leanpub 2020). Use this page as the **chapter routing guide**; deep concepts live on dedicated Optics pages.

**Stack assumed by the book:** Haskell, `lens`, often `aeson` / `lens-aeson` / `containers` / `mtl`.

**How Penner recommends reading:** mostly linear; do exercises; type signatures are often *simplified first*, then generalized (especially simple `Lens'` → polymorphic `Lens s t a b`).

## Vocabulary (Ch 3 anatomy)

Every optics expression decomposes into:

| Piece | Role |
|---|---|
| **Action** | What to do (`view`, `set`, `over`, `toListOf`, …) |
| **Path** | One or more composed optics |
| **Structure** | The whole value |
| **Focus** | The selected part(s) |

Example shape: `view (_2 . _1) (42, ("hello", False))` — action `view`, path `_2 . _1`, structure the tuple, focus `"hello"`.

## Progression (what to learn when)

1. **Lens basics** — exactly one focus; never fail; `view` / `set` / `over`; `lens getter setter`; `makeLenses` + underscore field idiom → [[Lens]], [[LensLaws]]
2. **Laws** — set-get, get-set, set-set; lawful vs useful-but-unlawful (virtual fields, clamping, `lensProduct`) → [[LensLaws]]
3. **Polymorphic optics** — when the focus type changes, the structure type changes → [[Optics/Polymorphic-Optics]]
4. **Composition** — nested record updates without record-syntax soup; composition is function composition → [[Optics/Composition]]
5. **Operators** — `^.` view, `.~` set, `%~` over; State variants with `=`; index `@`; force `!` → cheat sheet in book appendix / [[Content/Penner-Optics-By-Example-2020]]
6. **Folds** — 0+ foci, read-only; `folded`, `toListOf` (`^..`), `both`, `each`, `folding`, `to` → [[Optics/Fold]]
7. **Traversals** — 0+ foci with update; `traversed`, laws, `partsOf` → [[Optics/Traversal]]
8. **Prisms** — 0-or-1 + review; `preview` / `review`; three laws → [[Prism]], [[PrismLaws]]
9. **Isos** — lossless both ways; one reversibility law → [[Optics/Iso]]
10. **Advanced** — indexed optics, classy lenses, JSON, Uniplate, generic-lens (stay on [[Content/Penner-Optics-By-Example-2020]] until split out)

## Design principle (repeated in the book)

Prefer **many small precise combinators** that compose, rather than editing a large custom optic for each new need. Same spirit as InductiveKeyPath’s single-hop components + composition.

## Pair with

| Source | Role |
|---|---|
| [[Learning/Kmett-Lenses-Talk]] | VL encoding + hierarchy origin |
| [[Optics/Van-Laarhoven]] | Constraint → tier table |
| [[Content/Rocca-Lenses-Prisms-Swift-2017]] | Swift get/set Prism/Lens without Haskell |
| [[Reference/bow-optics]] | Full hierarchy already attempted in Swift |

## Related

[[People/Chris-Penner]] · [[Optics/What-Are-Optics]] · [[Optics/Composition]] · [[InductiveKeyPath]]
