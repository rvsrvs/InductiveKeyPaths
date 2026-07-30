# SwiftUI Animatable Types

Standards for making a custom `View` or `Shape` participate in SwiftUI animations.

Source: Apple's `xcode-integration:swiftui-specialist` (`references/animations.md`).

## 5U.17 Prefer the `@Animatable` macro

✅ **REQUIRED** — conform a custom `View` or `Shape` whose properties should animate to
`Animatable` via the `@Animatable` macro rather than hand-writing `animatableData`. When a
property cannot participate, either conform its type to `Animatable` / `VectorArithmetic` (if
it should animate) or mark it `@AnimatableIgnored` (if it should not).

## 5U.18 Hand-write `animatableData` only for derived interpolation

✅ **ALLOWED** — reach for an explicit `animatableData` only when the interpolated value needs
custom logic that does not map 1:1 to a stored property (normalization, clamping, a derived
value). Use `AnimatableValues<…>` for deployment target ≥ 26.0; use `AnimatablePair<…>` for
earlier targets.
