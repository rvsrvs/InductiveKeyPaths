# SwiftUI `ForEach` / `List` Identity

Standards for element identity in `ForEach` and every data-driven initializer that behaves
like it (`List`, `Table`, `OutlineGroup`, data-iterating `Picker`, `DisclosureGroup` + `ForEach`).
Identity is the anchor SwiftUI uses to preserve per-row state, animate insert/remove/reorder,
and reuse subtrees. Unstable identity resets state, breaks animations, and forces rebuilds.

The rule of thumb: an element's identity must be **stable** (same element, same id across body
evaluations, even when its position changes) and **unique** (no two distinct elements share an
id in one `ForEach`).

Source: Apple's `xcode-integration:swiftui-specialist` (`references/foreach.md`).

## 5U.19 Never use position as identity

❌ **PROHIBITED** — `id: \.self` on indices, `ForEach(items.indices, …)`, or `.enumerated()`
with `id: \.offset`. An index is a position, not an element; reorder/insert/filter makes the
same index refer to a different element.

✅ **REQUIRED** — identify each element by a property that travels with it (`id: \.id`, a
server id, a file URL). `.enumerated()` itself is fine when the id still comes from the
element (`id: \.element.id`) and the index is only row data. On Swift 6.1+, pass
`items.enumerated()` to `ForEach` directly — no `Array(…)` wrapper.

## 5U.20 Identity must persist across body evaluations and edits

❌ **PROHIBITED** — an id generated fresh inside `body` (constructing `Item(id: UUID())` in the
`ForEach` argument), or an id derived from a mutable property (`var id: String { title }`).
The first makes the whole collection look replaced every pass; the second destroys and
recreates the row mid-edit, losing focus and state.

✅ **REQUIRED** — derive identity from an immutable property, or synthesize the id once in
storage that outlives `body` (the model layer, `@State`, a database row). Ask: "If I edit this
element in place, does its id change?" It must not.

## 5U.21 Prefer `Identifiable`; keep ids cheap to hash

✅ **PREFERRED** — conform the element type to `Identifiable` when it has a natural identity, so
callers write `ForEach(items)`. Pass an explicit `id:` key path when the type is not yours or
the id lives elsewhere. Do not add `Identifiable` where the type has no meaningful identity.

❌ **PROHIBITED** — using the whole element as the id (`id: \.self` on a large `Hashable`
struct). Hashing walks every field on every diff.
✅ **REQUIRED** — a small, cheap-to-hash id (`UUID`, `Int`, short `String`, `URL`). Fix the id
choice, not the `Hashable` conformance.

## 5U.22 Prefer unary `List` rows

`List` materializes the full id set to diff. A row body that produces a single top-level view
lets SwiftUI template ids from the element id alone; a multi-shape body forces it to evaluate
every row's body.

❌ **PROHIBITED** as a `List`/lazy-container row body — a bare top-level `switch`, a top-level
`if` without `else`, or an `AnyView`-returning row. Each makes structural identity vary per
row and defeats the fast path. Flattening a `switch` into conditional modifiers, or replacing
`AnyView` with a `@ViewBuilder` `some View` helper, is **not** the fix.

✅ **REQUIRED** — wrap branching content in a single-root container (`VStack`/`HStack`/`ZStack`
or a concrete row `View`) so the row is always exactly one top-level view. If the intent is to
skip an element, filter the collection upstream instead of producing a zero-view row. Diagnose
existing apps with `-LogForEachSlowPath YES`.

## 5U.23 Do not sort or filter inline in `ForEach`

❌ **PROHIBITED** — a non-trivial transform (`filter`, `sorted`, rebuilding `map`, grouping,
dedup) in the `ForEach` argument. It re-runs on every body evaluation, including invalidations
unrelated to the list.

✅ **REQUIRED** — cache the derived collection on the `@Observable` model (recompute in `didSet`
or mutating entry points) or in `@State` (recompute via `onChange(of:)`), and let `body` read
the prepared array. Cheap transforms (`prefix(n)`, a small slice, a trivial struct map) are
fine inline.
