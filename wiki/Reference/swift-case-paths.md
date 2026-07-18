---
type: entity
entity-type: tool
created: "2026-07-14"
updated: "2026-07-18"
status: active
source: ingest
---

# swift-case-paths

[pointfreeco/swift-case-paths](https://github.com/pointfreeco/swift-case-paths) · MIT · ~1046 stars

Extends Swift's key path hierarchy to enum cases via the `@CasePathable` macro and `CaseKeyPath` type.

> "Case paths extends the key path hierarchy to enum cases."

## Key Types

| Type | Role |
|---|---|
| `CaseKeyPath<Root, Value>` | Key path for a single enum case. IS-A `KeyPath` (over the synthesised `Cases` namespace), IS-A `AnyKeyPath`. |
| `@CasePathable` | Macro: synthesises `CasePathable` conformance + `AllCasePaths` type for an enum. |
| `CasePathable` | Protocol enabling `[case:]` subscript, `is(_:)`, and `modify(_:)`. |
| `AnyCasePath<Root, Value>` | Legacy runtime-reflection case path. Deprecated; prefer `CaseKeyPath`. |

## Core API

```swift
@CasePathable
enum UserAction {
  case home(HomeAction)
  case settings(SettingsAction)
}

// Extract (partial — nil if wrong case)
userAction[case: \.home]               // Optional<HomeAction>

// Embed
(\UserAction.Cases.home)(.onAppear)    // UserAction.home(.onAppear)

// Test
userAction.is(\.settings)             // Bool

// Mutate in place
result.modify(\.success) { $0 += ", Jr." }

// Fully qualified
\UserAction.Cases.home                 // CaseKeyPath<UserAction, HomeAction>
// Inferred
\.home as CaseKeyPath<UserAction, HomeAction>
```

## Composition

Case paths compose exactly like regular key paths — dot-chaining and `.append(path:)`:

```swift
let path: CaseKeyPath<AppAction, HomeAction> = \.user.home
let p2 = (\AppAction.Cases.user).append(path: \UserAction.Cases.home)
```

`CaseKeyPath` erases to `AnyKeyPath`, so prism steps and lens steps share the same `components: [AnyKeyPath]` array (used by [[InductiveCasePath]] and [[InductiveKeyPath]]).

## Used By (Point-Free Ecosystem)

- [swift-composable-architecture](https://github.com/pointfreeco/swift-composable-architecture) — state domain decomposition; Yasuhiro Inami (iOSDC 2020) calls it a "Smart Prism" — it serves as the enum-decomposition half of TCA's optics pair (`WritableKeyPath` as Lens + `CaseKeyPath` as Prism); see [[Content/Inami-Functional-iOS-Architecture-2020]]
- [swiftui-navigation](https://github.com/pointfreeco/swiftui-navigation) — `Binding` extensions for enum cases
- [swift-parsing](https://github.com/pointfreeco/swift-parsing) — parser combinators

## Role in InductiveKeyPath

`InductiveCasePath` uses `CaseKeyPath<Root, Next>` as its step type, exactly as `InductiveKeyPath` uses `KeyPath<Root, Next>`. The `@Prism` macro (Layer 1) generates `CasePathable` conformance, then builds `InductiveCasePath` statics (Layer 2) and `PrismTypes` structs (Layer 3) on top.

## Requirements & Version

- **Swift:** 5.9+ (uses SE-0389 macros)
- **Latest release:** 1.8.0 (2026-06-18) — 55 releases total
- **License:** MIT · ~1k stars · 136 forks
- **Docs:** Swift Package Index

## Computed Case Paths

Cases that cannot be synthesised by the macro (computed from other state, or with custom
embed/extract logic) can be expressed by extending the `AllCasePaths` namespace:

```swift
extension YourEnum.AllCasePaths {
    var computed: AnyCasePath<YourEnum, SomeValue> {
        AnyCasePath(
            embed: { YourEnum.someCase($0) },
            extract: { guard case .someCase(let v) = $0 else { return nil }; return v }
        )
    }
}
```

Computed case paths use the legacy `AnyCasePath` runtime type — they cannot be expressed as
`CaseKeyPath` because they lack compiler-native synthesis. All composability operators still apply.

## Identity Path

Every `@CasePathable` enum gets a free identity path — a `CaseKeyPath<Enum, Enum>` whose
extraction always succeeds and whose embed is the identity function:

```swift
\UserAction.Cases.self   // CaseKeyPath<UserAction, UserAction>
userAction[case: \.self] // Optional(userAction)  — always .some
```

Useful for lifting a total value into a partial-access context without discarding the type.

## Point-Free Episodes

Three episodes document the design philosophy behind the library (see
[Point-Free](https://www.pointfree.co)). Core argument: enum cases are the categorical dual of
struct properties — case paths are the missing half of the key path hierarchy.

See [[Optics/CaseKeyPath]], [[Prism]], [[InductiveCasePath]], [[MacroSystem]].

---

## Language foundation: cases as static members

[[Content/SE-0280-Enum-Cases-as-Protocol-Witnesses]] (Swift 5.3) lets cases witness static protocol requirements — the same “case ≅ static factory of `Self`” model that makes embed on a `CaseKeyPath` feel natural. Case-paths remain the library layer for **extract + compose**; SE-0280 is the language layer for **protocol factories**.
