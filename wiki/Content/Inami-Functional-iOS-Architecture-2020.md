---
type: knowledge
domain: tech
created: 2026-07-15
updated: 2026-07-15
confidence: high
source: ingest
---

# Functional iOS Architecture for SwiftUI — Yasuhiro Inami (iOSDC 2020)

[SpeakerDeck](https://speakerdeck.com/inamiy/functional-ios-architecture-for-swiftui) · [PDF](https://files.speakerdeck.com/presentations/40557c7f490347f7a3ab66526fcc129d/2020-09-21_Functional_iOS_Architecture__en_.pdf) · iOSDC Japan 2020 (English) · [[People/Yasuhiro-Inami]]

A comparative survey of three functional iOS architectures with detailed coverage of optics-based reducer composition and comonadic UI theory.

---

## Three Frameworks Compared

| Framework | Author | Stars | Effects | Optics | Comonadic UI |
|---|---|---|---|---|---|
| Harvest | Yasuhiro Inami | ~300 | Combine | FunOptics | Moore |
| TCA | Point-Free | ~2000 | Combine | WritableKeyPath + CasePaths | Moore |
| Bow Arch | Tomás Ruiz-López | ~100 | BowEffects | BowOptics | Any Comonads |

---

## Optics for Reducer Composition

The central insight: **[[Lens]] and [[Prism]] enable modular reducer composition** via contravariant transformation.

```swift
struct Lens<Whole, Part> {
    let get: (Whole) -> Part
    let set: (Whole, Part) -> Whole
}

struct Prism<Whole, Part> {
    let tryGet: (Whole) -> Part?
    let build: (Part) -> Whole
}
```

Contravariant lifting of child reducers into parent context:

```swift
// Lift via Lens — parent State → child State (struct decomposition)
func contramapS<Action, State, ChildState>(
    _ lens: Lens<State, ChildState>
) -> Reducer<Action, ChildState>
  -> Reducer<Action, State>

// Lift via Prism — parent Action → child Action (enum decomposition)
func contramapA<Action, ChildAction, State>(
    _ prism: Prism<Action, ChildAction>
) -> Reducer<ChildAction, State>
  -> Reducer<Action, State>
```

This maps directly to InductiveKeyPath's design: [[Lens]] paths on `State`, [[Prism]] paths on `Action`.

### TCA's Approach

- `WritableKeyPath` as Lens (Swift standard — read/write struct access)
- [[Reference/swift-case-paths]] as "Smart Prism" (compiler-synthesised via `@CasePathable`)

### Harvest's Approach

- Custom `FunOptics` library with Lens + Prism
- Effect queue management via nested publisher pattern (see below)

---

## Effect Queue Management (Harvest)

A key Harvest innovation: representing effect queues as nested publishers.

- `Publisher<T>` — a stream of values over time
- `Publisher<Publisher<T>>` — a stream of streams — an effect queue

`FlattenStrategy` controls how inner publishers merge:

| Strategy | Semantics |
|---|---|
| `merge` | All concurrent |
| `concat` | Serialise (FIFO queue) |
| `concurrent(max:)` | Bounded concurrency |
| `switchLatest` | Cancel previous on new arrival |
| `race` | Take the first to complete |

---

## Comonadic UI Architecture (Bow Arch)

**Comonad ≈ OOP − Mutable Reference**

### Comonad Protocol

```swift
protocol Comonad[W] where Functor[W] {
    static func extract<D>(_ wd: W<D>) -> D         // use state to render view
    static func duplicate<D>(_ wd: W<D>) -> W<W<D>> // generate all possible futures
}
```

### Component as Store Comonad

```swift
struct Component<S, V: View>: View {
    var state: S
    let _body: (S) -> V
    var body: V { _body(state) }
}
// Component<S, V> ≅ Store<S, V> comonad
```

### Monad–Comonad Pairing

```swift
protocol Pairing[F, G] {
    static func pair<A, B, C>(f: (A, B) -> C) -> F<A> -> G<B> -> C
}
```

Canonical pairs:
- Store comonad ↔ State monad
- Moore comonad ↔ Mealy input stream
- Cofree comonad ↔ Free monad

### Co<W, A>: Right Kan Lift (Yoneda)

For any comonad `W`, `Co<W>` is a derived monad via `∀R. (X → R) → R ≅ X`:

```swift
struct Co<W, A> {
    let runCo: <R>(W<A -> R>) -> R
}
// Co<Store<S>, A> ≅ State<S, A>
```

### Architecture Mapping

| Comonad | Architecture Analogue |
|---|---|
| Store | React |
| Moore | Elm / Redux |
| Cofree | PureScript Halogen |

---

## Connection to InductiveKeyPath

1. Contravariant Lens/Prism composition is the established technique for reducer modularisation — validates InductiveKeyPath's design direction
2. TCA's production use of `WritableKeyPath` + `CasePaths` shows the combined Lens+Prism approach at scale
3. SwiftUI itself has a Store comonad structure — InductiveKeyPath's Lens paths operate precisely in this space

See [[Optics/Composition]], [[Reference/swift-case-paths]], [[Reference/bow-optics]], [[Prism]], [[Lens]].
