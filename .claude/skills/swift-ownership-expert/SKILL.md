---
name: swift-ownership-expert
description: This skill should be used when writing or reviewing Swift code that uses ~Escapable, ~Copyable, @lifetime, lifetime dependencies, Span/MutableSpan/OutputSpan, or borrowing/consuming, or when designing linear, affine, or region-scoped APIs.
metadata:
  type: reference
  role: advisory language-expertise (not enforcement)
  tier: pack
  pack: swift
  invocation: discovered
---

# Swift Ownership & Lifetime Expert

Advisory reference for the ownership/lifetime frontier of Swift: non-escapable
and non-copyable types, `@lifetime` dependencies, the `Span` family, and
`borrowing`/`consuming` parameter ownership. This skill supplies **semantics and
citations** — the *why* and the *authoritative source*. It is the companion to
`standards:coding-standards`, which supplies the enforced *rules*. It does not police or
rewrite code; it explains, cites, and shows correct patterns.

Sibling to `swift:swift-testing-pro`: language-expertise, not a lint gate.

## When this matters here

This project's theory direction treats these features as type-system carriers:

- `~Copyable` ⇒ **affine** (used at most once)
- `~Escapable` ⇒ **region-scoped** (cannot outlive its lending scope)
- both together ⇒ **linear** (used exactly once, region-bound)
- `@lifetime` ⇒ the explicit **dependency edge** between a borrow and its source

`@BorrowedWitness` already emits `~Copyable, ~Escapable` witnesses; region-scoped
and `@lifetime`-annotated generated code is on the roadmap (session types, effect
rows, embedded register paths). Consult this skill before generating or reviewing
any such code.

## Verify against live sources first

These features change every 3–4 Swift releases; training data drifts. **Do not
trust memory for syntax or semantics.** Before quoting a rule as current:

1. Run `DocumentationSearch` (xcode-tools MCP) for the type or attribute — it is
   local, fast, and newer than training data.
2. For proposal text, `WebFetch` the canonical GitHub path in
   `references/swift-evolution-index.md` (do **not** rely on a vendored copy).
3. For stdlib patterns, cite the `swiftlang/swift` path in the index and
   `WebFetch` the current file rather than reproducing a frozen snapshot.

This skill deliberately carries **curated pointers, not a stdlib copy** — a frozen
tree drifts and violates the repeatable-process principle. The index is the map;
the live fetch is the territory.

## Swift Evolution proposal index

Full detail, links, and concept maps live in
[references/swift-evolution-index.md](references/swift-evolution-index.md). Quick map:

| Feature | Proposal(s) | One-line role |
|---|---|---|
| Non-escapable types (`~Escapable`) | SE-0446 | Values that cannot escape their scope |
| Non-escapable stdlib primitives | SE-0465 | Stdlib adoption + migration patterns |
| `Span` (read-only) | SE-0447, SE-0456 | Safe view into contiguous storage |
| `MutableSpan` | SE-0467 | Mutable shared access; sharing with Tasks |
| `OutputSpan` | SE-0485 | Output-only buffer writing, relaxed lifetime |
| `@lifetime` / lifetime dependencies | Experimental (Swift 6.2+) | Declares the borrow→source dependency edge |
| `~Copyable` / ownership | SE-0390, SE-0377 | Move-only types; `borrowing`/`consuming`/`inout` |

## `@lifetime` syntax cheat-sheet

`@lifetime` is experimental — gate builds with
`.enableExperimentalFeature("LifetimeDependence")` (and `"Lifetimes"` where the
toolchain requires it). Verify the exact feature flag with `DocumentationSearch`
for the target toolchain before adding it to `Package.swift`.

| Form | Meaning | Typical site |
|---|---|---|
| `@lifetime(copy self)` | Return value borrows for `self`'s lifetime | Method returning a view/iterator into `self` |
| `@lifetime(borrow self)` | Return value borrows `self` (non-consuming) | Accessor yielding a scoped borrow |
| `@lifetime(copy x)` | Result's lifetime tied to parameter `x` | Initializer storing a borrowed source |
| `@lifetime(&x)` | Result depends on an exclusive (mutable) borrow of `x` | `MutableSpan`-producing accessor |
| `@lifetime(self: copy other)` | `self`'s lifetime depends on `other` | `init` binding a stored non-escapable field |

Canonical shape — a scoped iterator over a non-escapable source:

```swift
struct UnicodeScalarIterator: ~Escapable {
    let codeUnits: UTF8Span

    @lifetime(copy codeUnits)          // iterator lives no longer than the span
    init(_ codeUnits: UTF8Span) {
        self.codeUnits = codeUnits
    }
}

extension UTF8Span {
    @lifetime(copy self)               // returned iterator tied to self
    func makeUnicodeScalarIterator() -> UnicodeScalarIterator {
        .init(self)
    }
}
```

Spellings evolve (`copy`/`borrow`/`&`, argument labels). Confirm the current form
with `DocumentationSearch` or the forum thread in the index before asserting one.

## Diagnostic → resolution table

| Diagnostic (paraphrased) | Cause | Resolution |
|---|---|---|
| `lifetime of 'x' depends on lifetime of 'y'` | Missing dependency edge on a returned borrow | Add `@lifetime(copy y)` (or `borrow`/`&`) to the returning member |
| `escaping closure captures ~Escapable value` | A `~Escapable` value stored/captured past its scope | Confine to the scoped entry-point closure; do not store or capture |
| `cannot return non-escapable value` | Returning a scoped borrow without declaring its source | Declare `@lifetime(...)` tying the result to its source parameter/`self` |
| `'consuming' parameter used after consume` | An affine (`~Copyable`) value used twice | Restructure so the value is consumed exactly once; pass `borrowing` where a read suffices |
| `missing reinitialization of 'inout' ~Copyable` | `inout` move-only left in a consumed state | Reinitialize the `inout` binding before the function returns |
| `overlapping access to exclusive borrow` | Two live `&`/`MutableSpan` borrows of one source | Sequence the borrows; hold at most one exclusive borrow at a time |

When a diagnostic is not listed, `DocumentationSearch` the exact message text and
cite the matching SE proposal from the index.

## Interaction with project rules

- `standards:coding-standards` §07-MemoryManagement is the **enforced** rule set for
  `~Copyable` / `borrowing` / `consuming` / `inout`. This skill is the semantic
  companion — cite it when explaining *why* a rule holds, not to override it.
- `@BorrowedWitness` `~Copyable, ~Escapable` witnesses: use only inside the scoped
  entry-point closure. See the confined-existential and `~Escapable` notes in
  `standards:coding-standards`.
- On review, check generated `~Escapable` / `@lifetime` code against the diagnostic
  table above and confirm each borrow has a declared source.

## References

- [references/swift-evolution-index.md](references/swift-evolution-index.md) —
  per-proposal detail, GitHub `swiftlang/swift-evolution` paths, stdlib citation
  paths, concept relationship map, and the experimental-flag notes.

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
