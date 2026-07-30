# SwiftUI View Structure

Standards for factoring SwiftUI view hierarchies. A view is SwiftUI's unit of
invalidation: when an input changes, SwiftUI re-runs the body of the smallest enclosing
view that depends on it. Factoring is a performance decision, not only a readability one.

Source: Apple's `xcode-integration:swiftui-specialist` (`references/structure.md`).

## 5U.1 Factor sections as `View` types, not computed properties

When a view has distinct sections (header/list/footer, sidebar + main, content + counter),
declare each section as its own `struct` conforming to `View`.

❌ **PROHIBITED** — sections as `private var` computed properties or `@ViewBuilder` helper
methods on the parent. A computed property is inlined into the parent's body; it shares the
parent's invalidation boundary, so it does not reduce update cost.

✅ **REQUIRED** — a separate `View` type per section with explicit, narrow inputs. It
invalidates only when its own inputs change.

Computed properties and small `@ViewBuilder` helpers remain acceptable only for tiny
fragments reused two or three times within one body that have no independent invalidation
story. The rule targets factoring done for organization or body length.

## 5U.2 Pass each subview only the data it reads

Pass each subview exactly the fields it renders (or forwards to a child), never a whole
struct model when it reads one field. See `02-DataFlow.md` §5U.4 for the invalidation
rationale.

## 5U.3 Keep view `init` cheap

A view's `init` runs every time the parent re-evaluates its body — many times per second
inside `List`, `LazyVStack`, scroll containers, or animated parents.

❌ **PROHIBITED** — decoding JSON, allocating formatters, touching the file system, or
building large structures in `init`.

✅ **REQUIRED** — treat `init` as a constant-time copy of inputs into stored properties.
Move derived-value computation to the model layer, an `@State`-owned `@Observable` model,
or a `.task`.

## 5U.4 No single-child `Group`

❌ **PROHIBITED** — `Group { SomeView() }` around a single concrete view. It wraps the view
in `Group<SomeView>`, forcing every chained modifier to type-check against the wrapper.

✅ **ALLOWED** — a `Group` whose content is a `ForEach`, a `TupleView` of siblings, or an
`if`/`else` (`_ConditionalContent`). Those do real work and are correct.
