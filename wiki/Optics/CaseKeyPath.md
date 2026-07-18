---
type: knowledge
domain: tech
created: "2026-07-14"
updated: "2026-07-18"
confidence: high
---

# CaseKeyPath

`CaseKeyPath<Root, Value>` — Swift's compiler-native prism type, provided by [[Reference/swift-case-paths]]. A `KeyPath` scoped to the synthesised `Cases` namespace, so IS-A `KeyPath`, IS-A `AnyKeyPath`.

## Position in the Optic Hierarchy

| Optic | Access | Fail? | Set |
|---|---|---|---|
| `KeyPath` (Lens) | `Root → Value` | Never | In-place |
| `CaseKeyPath` (Prism) | `Root → Value?` | Yes (wrong case) | Via embed |
| `AffineTraversal` | `Root → Value?` | Yes | In-place |

`CaseKeyPath` satisfies the [[PrismLaws]] (Q1–Q8): round-trip extraction/embedding, idempotent re-embed, case distinction.

## Enabling Macro

```swift
@CasePathable
enum Destination {
  case home(HomeState)
  case settings(SettingsState)
}

\Destination.Cases.home     // CaseKeyPath<Destination, HomeState>
\Destination.Cases.settings // CaseKeyPath<Destination, SettingsState>
// Inferred:
\.home as CaseKeyPath<Destination, HomeState>
```

The macro attaches `@attached(extension, conformances: CasePathable, CasePathIterable)` and `@attached(member, names: named(AllCasePaths), …)`. It synthesises one computed property per case on the `AllCasePaths` inner type.

## Dynamic Member Lookup

Add `@dynamicMemberLookup` alongside `@CasePathable` for property-access sugar:

```swift
@CasePathable @dynamicMemberLookup enum UserAction { … }
userAction.home                    // Optional<HomeState>
actions.compactMap(\.home)         // [HomeState]
```

## AnyKeyPath Compatibility

Because `CaseKeyPath` IS-A `KeyPath`, it erases to `AnyKeyPath`:
- Prism steps and Lens steps live in the same `components: [AnyKeyPath]` array inside [[InductiveCasePath]] / [[InductiveKeyPath]].
- The same `>=~`/`<=~` prefix ordering operators apply to mixed paths crossing struct fields and enum cases.

## Identity Path

Every `@CasePathable` enum synthesises a `CaseKeyPath<Enum, Enum>` identity path via `\.self`.
Extraction always returns `.some(value)`. Useful for lifting a total value into an
optionally-focused context.

## Computed Case Paths

Cases needing custom embed/extract logic extend `AllCasePaths` with `AnyCasePath` properties.
These use runtime `EnumMetadata` rather than compiler-native synthesis — they erase to
`AnyKeyPath` and compose normally, but cannot be expressed as `CaseKeyPath`. See
[[Reference/swift-case-paths#Computed Case Paths]].

## Legacy: AnyCasePath

`AnyCasePath<Root, Value>` pre-dates the macro; uses runtime `EnumMetadata` reflection and an embed closure. Extracting associated values requires a cache keyed on enum tag. Available via `init(unsafe:)` for backwards compat — all new code should use `CaseKeyPath`.

See [[Reference/swift-case-paths]], [[Prism]], [[InductiveCasePath]], [[PrismLaws]].

---

## Related language feature: SE-0280

[[Content/SE-0280-Enum-Cases-as-Protocol-Witnesses]] (Swift 5.3): a no-payload case witnesses `static var …: Self`, a payload case witnesses `static func … -> Self`. That is the same “case as embed factory” idea that `CaseKeyPath` makes first-class as a **path** (extract + embed). SE-0280 is about **protocol witness matching**; `CaseKeyPath` is about **composable case access**. Complementary layers.
