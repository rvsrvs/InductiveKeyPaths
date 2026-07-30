# SwiftUI Localization

Standards for user-facing text in SwiftUI — `Text`, `Button`, `Label`, navigation/toolbar
titles, alerts — and for types that carry localizable strings.

Source: Apple's `xcode-integration:swiftui-specialist` (`references/localization.md`).

## 5U.24 Let SwiftUI localize string literals; never double-wrap

SwiftUI initializers that accept `LocalizedStringKey` (`Text`, `Button`, `.navigationTitle`)
treat string literals as localization keys automatically.

❌ **PROHIBITED** — wrapping a literal in `NSLocalizedString`, `String(localized:)`, or
`LocalizedStringResource` when passing it to such an initializer. It resolves eagerly and
ignores `\.locale` overrides.
✅ **REQUIRED** — pass the literal directly (`Text("start_workout")`). Use `Text(verbatim:)`
to opt a literal out of localization (e.g. a debug label).

## 5U.25 Supply `bundle: #bundle` in packages and frameworks

❌ **PROHIBITED** — omitting `bundle` for user-facing text inside a Swift package or framework.
SwiftUI then looks up `Bundle.main` and the string silently appears unlocalized.
✅ **REQUIRED** — pass `bundle: #bundle` (`Bundle.module` / `Bundle(for:)` are older forms).

## 5U.26 Type user-facing text as `LocalizedStringResource`, not `String`

A `String` passed to `Text` runs the `StringProtocol` overload and is **not** localized;
`LocalizedStringKey(_:)` on a runtime value does not help (no literal to extract).

✅ **REQUIRED** — on view models and non-view types that carry user-facing text, type the
property as `LocalizedStringKey` or `LocalizedStringResource` (defers resolution to display
time, preserving locale and bundle). Model a fixed set of strings as a type exposing
`LocalizedStringResource`. Apply this when designing new types or changing user-facing text —
do not sweep existing `String` properties during unrelated edits. Outside views, use
`String(localized:)`, not `NSLocalizedString` or `String(format:)`.

## 5U.27 Interpolate, never concatenate, localized text

❌ **PROHIBITED** — building a sentence with `+` or gluing separately localized fragments; `+`
yields a plain `String` and word order varies across languages.
✅ **REQUIRED** — a single interpolated literal (`Text("Created by \(authorName)")`) so
translators can rearrange structure.

## 5U.28 Bake casing into the string; format via format styles

❌ **PROHIBITED** — runtime case transforms on localized text (`.textCase(_:)`,
`.localizedUppercase`) and hardcoded `DateFormatter`/`NumberFormatter` format strings or
`joined(separator:)`.
✅ **REQUIRED** — provide the desired case in the string itself; use `Text`'s `format:` /
`.formatted()` (`.currency(code:)`, `.dateTime…`, `Array.formatted()`) so output adapts to
locale.

## 5U.29 Author for RTL and script variation

✅ **REQUIRED** — use `.leading`/`.trailing` (not `.left`/`.right`), text styles (not fixed
point sizes), and `ViewThatFits` for layouts that may not fit longer translations. Do not
hardcode text frame sizes. Read locale via `@Environment(\.locale)`, not `Locale.current`.

## 5U.30 Add translator comments

✅ **REQUIRED** — pass a `comment:` describing the UI element and, for interpolated strings,
each placeholder by position (translators do not see Swift variable names). Keep one source of
truth per string (call-site `comment:` or the String Catalog Comment field, not both).
