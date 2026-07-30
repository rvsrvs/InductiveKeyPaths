# SwiftUI Environment

Standards for `@Environment`, `EnvironmentKey`, `EnvironmentValues`, and `FocusedValue`.
SwiftUI compares old and new environment values to decide which readers re-evaluate; structs
compare field by field, class references compare by identity, and closures cannot be compared
reliably. Every environment write propagates to the whole subtree.

Source: Apple's `xcode-integration:swiftui-specialist` (`references/environment.md`).

## 5U.13 No closures in custom environment/focus keys

❌ **PROHIBITED** — storing a closure or function value in a custom `@Entry` /
`EnvironmentKey` / `FocusedValueKey`. Closures cannot be compared, so every reader in the
subtree invalidates on every write. Wrapping the closure in a struct, or hoisting it to a
`let` on the `View`, is **not** a fix — the closure still defeats comparison.

✅ **REQUIRED** — eliminate the closure: store the data it would capture as properties on a
struct with `callAsFunction` (or a named method), or on an `@Observable` model, and expose the
behavior as a method. For an open set of context-specific behaviors, use a protocol as the
`@Entry` type with concrete conforming structs injected per view.

This does **not** apply to framework action types (`OpenURLAction`, `DismissAction`,
`RefreshAction`, …) paired with their framework keys — passing a closure to those is the
intended API.

## 5U.14 Stable environment defaults

An environment key's default re-evaluates on every fallback read when declared as a computed
getter (`@Entry` always wraps the default expression in one).

❌ **PROHIBITED** — a default expression that returns a different result between calls: a fresh
reference allocation (`@Entry var model = Model()`), or a captured runtime value (`Date()`,
`UUID()`). Conforming the type to `Equatable` masks the symptom but does not fix the
re-evaluation.

✅ **REQUIRED** — a stable default. Options: (A) back it with a `static let` and reference that;
(B) hand-write the key with `static let defaultValue` (never `static var … { … }`); (C) use an
`Optional` type with a `nil` default. When readers test for an "empty"/sentinel value, prefer
Option C and rewrite readers to `if let`.

A default whose every field already resolves to the same value across calls (literals, `nil`,
a module-level or `static let` reference) is stable — do **not** add defensive `static let`
backing or `Equatable` "for safety".

## 5U.15 Keep high-frequency values out of the environment

❌ **PROHIBITED** — routing rapidly-changing values (scroll offset, window/container size, drag
translation, per-frame animation progress, timer state, pointer location) through an `@Entry`
value or `.environment(\.key, value)`. Every write costs every environment-reading view in the
subtree a comparison.

✅ **REQUIRED** — store such values in an `@Observable` model and expose coarsened thresholds
(a boolean `isWide`, per-item `isVisible`) so views invalidate only on meaningful boundary
crosses. For purely visual scroll-driven effects, prefer `scrollTransition` /
`visualEffect(in:)`, which skip body re-evaluation.

## 5U.16 Delete unused `@Environment` reads

❌ **PROHIBITED** — a KeyPath-form `@Environment(\.key)` / `@FocusedValue(\.key)` declaration
whose wrapped value the body never references. It subscribes the view to every write of that
key for no benefit.

✅ **REQUIRED** — remove it. (For the type form `@Environment(Model.self)`, an unused
declaration is dead-code cleanup with no live invalidation cost.)
