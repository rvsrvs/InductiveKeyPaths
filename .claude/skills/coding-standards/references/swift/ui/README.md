# `swift/ui/` — SwiftUI standards

Standards for SwiftUI view code — the do-this/not-that rules for view structure, data flow,
Environment, `Animatable`, `ForEach`/`List` identity, localization, and soft-deprecated APIs,
sourced from Apple's `xcode-integration:swiftui-specialist` guidance.

Consult this subtree when editing SwiftUI view code, in addition to `swift/core/`.

## Contents

| # | File | Covers |
|---|---|---|
| 01 | [`01-ViewStructure.md`](01-ViewStructure.md) | Factoring sections as `View` types, narrow subview inputs, cheap `init`, no single-child `Group` |
| 02 | [`02-DataFlow.md`](02-DataFlow.md) | Narrow value-type inputs, `@State`/`@Observable`/`@MainActor`, `Equatable` properties, observation granularity, row inputs, `.onChange` isolation, KeyPath bindings, `@Entry` |
| 03 | [`03-Environment.md`](03-Environment.md) | No closures in custom keys, stable defaults, high-frequency values out of the environment, deleting unused reads |
| 04 | [`04-Animatable.md`](04-Animatable.md) | `@Animatable` macro, `@AnimatableIgnored`, when to hand-write `animatableData` |
| 05 | [`05-ForEachIdentity.md`](05-ForEachIdentity.md) | Stable/unique element identity, no position-as-id, cheap ids, unary `List` rows, no inline sort/filter |
| 06 | [`06-Localization.md`](06-Localization.md) | Literal auto-localization, `#bundle`, `LocalizedStringResource`, interpolation, casing, RTL, translator comments |
| 07 | [`07-SoftDeprecatedAPIs.md`](07-SoftDeprecatedAPIs.md) | Never introducing soft-deprecated APIs; scoping notices to edited views |

Files are numbered locally from `01` inside this subtree.
