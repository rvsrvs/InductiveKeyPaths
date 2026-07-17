---
type: knowledge
domain: content
created: 2026-07-17
updated: 2026-07-17
confidence: high
source: ingest
article-date: 2020-04-22
url: https://leanpub.com/optics-by-example
---

# Optics By Example (Chris Penner, 2020)

**Author:** [[People/Chris-Penner]]  
**Published:** Leanpub (this PDF version dated **2020-04-22**; copyright 2019–2020)  
**Source:** [leanpub.com/optics-by-example](https://leanpub.com/optics-by-example)  
**Stack:** Haskell + the `lens` library (`Control.Lens`)

Canonical **practical** companion to the theoretical [[Learning/Kmett-Lenses-Talk]] / [[Optics/Van-Laarhoven]] material. The book teaches optics as a **vocabulary of inter-composable combinators** for bidirectional data transformation — not as category theory first.

## Definition (Penner)

> Optics are a family of inter-composable combinators for building **bidirectional data transformations**.

Concrete members covered: Lens, Fold, Traversal, Prism, Iso (plus Indexed optics, classy lenses, JSON, Uniplate, generic-lens).

## Chapter map (high level)

| Ch | Topic | Wiki landing |
|---|---|---|
| 2 | What optics are; strengths/weaknesses | [[Optics/What-Are-Optics]], [[Learning/Optics-By-Example]] |
| 3 | Lenses: anatomy, records, laws, virtual fields, self-correcting | [[Lens]], [[LensLaws]] |
| 4 | Polymorphic optics (`Lens s t a b` vs `Lens' s a`); composition as function composition | [[Optics/Polymorphic-Optics]], [[Optics/Composition]] |
| 5 | Operators (`^.`, `.~`, `%~`, …) | [[Learning/Optics-By-Example]] |
| 6 | Folds (`folded`, `toListOf`, queries) | [[Optics/Fold]] |
| 7 | Traversals, laws, `partsOf` | [[Optics/Traversal]] |
| 8 | Indexable structures (`ix`, `at`) | [[Learning/Optics-By-Example]] |
| 9 | Prisms + laws + server case study | [[Prism]], [[PrismLaws]] |
| 10 | Isos | [[Optics/Iso]] |
| 11 | Indexed optics | [[Learning/Optics-By-Example]] |
| 12 | Reading type errors | [[Learning/Optics-By-Example]] |
| 13–14 | Monads; classy lenses (`makeFields` / `makeClassy`) | [[Learning/Optics-By-Example]] |
| 15 | JSON (`lens-aeson`) | [[Learning/Optics-By-Example]] |
| 16–17 | Uniplate / Plated; `generic-lens` | [[Learning/Optics-By-Example]] |
| 18 | Composition table, compatibility chart, operator cheat sheet, VL constraints | [[Optics/Composition]], [[Optics/Van-Laarhoven]] |

## Strengths stressed in the book

- **Composition** — each optic continues where the last left off; optics form a growing vocabulary
- **Separation of concerns** — *which* data vs *what* to do with it (selector vs action)
- **Concision** — many queries/updates become one path + one action
- **Stable interfaces** — field lenses as external API while internal records refactor (virtual fields)
- **Library-agnostic combinators** — writing an optic does not require depending on `lens`

## Weaknesses called out

- Ugly type errors from polymorphic encodings
- Complex implementations (multiple encodings across languages; profunctor encoding “looking good”)
- Vast combinator surface area (also a strength once searchable)

## Relationship to InductiveKeyPath

| Book concept | Project mapping |
|---|---|
| `Lens' s a` / `view` / `set` / `over` | [[Lens]] / Plan 3 writable path; currently Getter-shaped |
| `Lens s t a b` type-changing | [[Optics/Polymorphic-Optics]]; Bow `PLens`; not yet in IKP |
| Composition as `(.)` | [[Optics/Composition]] three mechanisms (no single VL type) |
| Fold / Traversal | [[Optics/Fold]], [[Optics/Traversal]]; Traversal planned Plan 4 |
| Prism laws | [[PrismLaws]] classical round-trips + Penner’s third law |
| Optic composition table | [[Optics/Composition]] appendix table |
| `makeLenses` / TH | [[MacroSystem]] (`@Inductive`, `@Prism`) |

## Related pages

[[Learning/Optics-By-Example]] · [[People/Chris-Penner]] · [[People/Edward-Kmett]] · [[Learning/Kmett-Lenses-Talk]] · [[Reference/bow-optics]] · [[Content/Rocca-Lenses-Prisms-Swift-2017]]
