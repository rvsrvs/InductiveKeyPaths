# SwiftUI Data Flow

Standards for how data enters and lives in SwiftUI views. Which views invalidate — and
when — is determined by input shape and ownership tool. `@State` owns view-local state;
`@Observable` models carry shared data with per-property tracking; `Binding` lets a child
edit a parent's state.

Source: Apple's `xcode-integration:swiftui-specialist` (`references/dataflow.md`).

## 5U.4 Narrow value-type inputs

SwiftUI compares value-type inputs field by field: a view declared with `let user: User`
invalidates whenever any `User` field changes, even unread ones.

❌ **PROHIBITED** — taking a whole value-type struct when the view reads one field.
✅ **REQUIRED** — take only the fields the view reads or forwards to a child. Break a large
payload into per-view structs, or hold it in an `@Observable` model, rather than passing it
whole through the tree.

Reference-type inputs compare by pointer identity, so this rule targets value types.

## 5U.5 Mark `@State` `private`

✅ **REQUIRED** — every `@State` property is `private`. When reviewing existing non-private
`@State`, recommend the change but do not apply it unprompted (it can break the build).

## 5U.6 Use `@Observable`, not `ObservableObject`

✅ **REQUIRED** — use `@Observable` for model classes that provide data to views. It
generates per-property tracking that scopes invalidation to the views reading the changed
property. `@Observable` is not supported on `actor` types.

✅ **REQUIRED** — mark `@Observable` classes `@MainActor` unless the project sets main-actor
default isolation. Views read the model on the main actor during body evaluation; without it,
background writes race with main-actor reads and strict concurrency flags the model.

## 5U.7 Make `@Observable` property types `Equatable`

✅ **PREFERRED** — conform the types of stored `@Observable` properties to `Equatable`. The
generated setter skips invalidation when the new value equals the current one, but only when
it can compare them. This applies to collection element types too (a collection's `Equatable`
delegates to its elements).

## 5U.8 Respect per-property observation granularity

Observation tracks at the *property* level, not the field-within-a-property level. A property
whose type is a struct, `Array`, `Dictionary`, or `Set` creates a dependency on the whole
value; a computed property establishes dependencies transitively on whatever its body reads.

❌ **PROHIBITED** — reaching a single item through a whole collection (`state.users.first {…}`),
or a computed property that proxies the same wide read, when a view needs one derived value.
✅ **REQUIRED** — cache the derived value as its own stored property kept in sync via `didSet`;
or extract a smaller `@Observable` model; or expose a struct's fields as individual model
properties so each is tracked separately.

Reading several already-narrow properties from one model is fine and does not need splitting.

## 5U.9 Pass collection elements directly to row views

❌ **PROHIBITED** — a row view that reaches back into the model by index/key
(`UserRow(state: state, index: index)`). Every row then depends on the whole collection.
✅ **REQUIRED** — pass the row only the field it displays, or a persisted per-element
`@Observable` instance (the parent must store and reuse the instances — vending a fresh one
per read re-runs every row).

## 5U.10 Isolate `.onChange` side effects

When a view reads a dependency (`@Environment`, `@Binding`, `@Observable` property) only to
drive an `.onChange` side effect, that read creates a dependency that re-evaluates the whole
body.

✅ **PREFERRED** — when the host body is expensive and the dependency is not also used for
rendering, extract the read and its `.onChange` into a dedicated `ViewModifier`. Do not apply
this when the dependency also drives rendering (the view invalidates regardless) or when the
body is already trivial.

## 5U.11 Use KeyPath bindings, not closure bindings

❌ **PROHIBITED** — a get/set closure `Binding(get:set:)` inside `body`. Each body run
allocates a new closure, defeating comparison and triggering invalidations.
✅ **REQUIRED** — a KeyPath/subscript binding (`$model[scoreFor: player]`). Add a labeled
subscript to the model as a functional projection if none exists.

## 5U.12 Prefer `@Entry` for custom values

✅ **REQUIRED** — use `@Entry` to define custom environment, transaction, container, or
focused values rather than hand-writing an `EnvironmentKey`/`ContainerValuesKey`/
`FocusedValueKey` conformance with a get/set extension. `@Entry` requires iOS 18 / macOS 15 /
Xcode 16 and a stable default (see `03-Environment.md`). `FocusedValues` entries must be
`Optional`.
