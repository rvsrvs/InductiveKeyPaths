---
type: entity
entity-type: person
created: 2026-07-15
updated: 2026-07-15
status: active
source: ingest
---

# Yasuhiro Inami

[@inamiy](https://speakerdeck.com/inamiy) · iOS engineer · functional programming and category theory advocate

Author of the [Harvest](https://github.com/inamiy/Harvest) framework and numerous iOSDC Japan talks on functional iOS architecture.

## Frameworks

- **Harvest** (formerly Reactive State Machine) — Elm-like architecture using Combine/FRP with optics (Lens & Prism) for modularisation, effect queue management via nested publishers (`Publisher<Publisher<T>>`), and Moore comonad structure; ~300 GitHub stars

## Talks

| Year | Event | Title |
|---|---|---|
| 2016 | iOS Conf SG | Reactive State Machine |
| 2018 | iOSDC Japan | Category Theory in Swift |
| 2020 | iOSDC Japan | Functional iOS Architecture for SwiftUI |
| 2022 | iOSDC Japan | Actor Model × Elm Architecture |

## Key Ideas

- `FlattenStrategy` for effect queue semantics (merge / concat / switchLatest / race)
- Contravariant `contramapS` (Lens) and `contramapA` (Prism) for reducer composition
- Moore comonad as the formal model of Elm/Redux architectures

## Resources

- Talk (2020): [[Content/Inami-Functional-iOS-Architecture-2020]]
- Book: *Functional iOS Architecture for SwiftUI* — zenn.dev/inamiy/books/3dd014a50f321040a047
- Demo gallery: github.com/inamiy/Harvest-SwiftUI-Gallery

See [[Prism]], [[Lens]], [[Content/Inami-Functional-iOS-Architecture-2020]].
