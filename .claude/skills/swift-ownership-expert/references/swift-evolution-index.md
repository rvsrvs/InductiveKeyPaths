# Swift Evolution Index — Ownership & Lifetime

Curated citations for the ownership/lifetime feature set. **Pointers, not a
vendored copy.** Fetch the live source before quoting — proposals and stdlib
change between toolchains.

- Proposals base: `https://github.com/swiftlang/swift-evolution/blob/main/proposals/`
- Stdlib base: `https://github.com/swiftlang/swift/tree/main/stdlib/public/core/`
- Prefer `DocumentationSearch` (xcode-tools MCP) for API semantics; `WebFetch`
  the paths below for proposal/stdlib text.

## Non-escapable types

### SE-0446 — Non-escapable Types

- Path: `0446-non-escapable.md`
- Introduces `~Escapable`: values that cannot escape their defining scope, plus
  the `borrowing` / `consuming` ownership annotations.
- Foundation for every lifetime-constrained type; `Span` builds on it.
- Key concepts: non-escapable types, ownership annotations, lifetime constraints,
  interaction with `Span`.

### SE-0465 — Non-escapable Standard Library Primitives

- Path: `0465-nonescapable-stdlib-primitives.md`
- Non-escapable variants of stdlib types; the practical adoption + migration story.

## Span family

### SE-0447 — Span: Safe Access to Contiguous Storage

- Path: `0447-span-access-shared-contiguous-storage.md`
- Introduces `Span<T>` and `RawSpan`: non-owning, lifetime-safe views into
  contiguous storage.

### SE-0456 — Span Properties

- Path: `0456-stdlib-span-properties.md`
- Adds properties/methods and iteration patterns to `Span`.

### SE-0467 — MutableSpan

- Path: `0467-MutableSpan.md`
- `MutableSpan<T>` / `MutableRawSpan` for mutable shared access. Central to
  sharing mutable memory with another `Task` under lifetime dependencies.

### SE-0485 — OutputSpan

- Path: `0485-outputspan.md`
- `OutputSpan<T>` / `OutputRawSpan` for output-only buffer writing with relaxed
  lifetime requirements.

### Stdlib citation paths

- `Span/Span.swift`, `Span/MutableSpan.swift`, `Span/OutputSpan.swift`
- `Span/RawSpan.swift`, `Span/MutableRawSpan.swift`, `Span/OutputRawSpan.swift`
- `@lifetime` usage examples: `UTF8Span*.swift` (notably `UTF8SpanIterators.swift`)

Fetch these from the stdlib base above; do not reproduce them here.

## @lifetime and lifetime dependencies

- Status: experimental in Swift 6.2+; still evolving. There is no single merged SE
  proposal number for the attribute spelling — track the forum thread and
  `DocumentationSearch`.
- Forum thread: `https://forums.swift.org/t/experimental-support-for-lifetime-dependencies-in-swift-6-2-and-beyond/78638`
- Enable with `.enableExperimentalFeature("LifetimeDependence")` (some toolchains
  also require `"Lifetimes"`). **Confirm the exact flag for the target toolchain
  with `DocumentationSearch` before editing `Package.swift`** — and per CLAUDE.md,
  `Package.swift` dependency/flag changes need explicit user approval.

### Dependency forms

- `@lifetime(copy source)` — result borrows for `source`'s lifetime (copy edge).
- `@lifetime(borrow source)` — non-consuming borrow edge.
- `@lifetime(&source)` — exclusive (mutable) borrow edge; used by
  `MutableSpan`-producing accessors.
- `@lifetime(self: copy source)` — `self`'s lifetime depends on `source` (binding
  a stored non-escapable field in an `init`).

Argument labels and `copy`/`borrow`/`&` spellings have shifted across snapshots.
Verify the current form before asserting it.

## Ownership (affine / linear carriers)

### SE-0390 — Noncopyable Structs and Enums

- Path: `0390-noncopyable-structs-and-enums.md`
- `~Copyable` move-only types — the affine carrier.

### SE-0377 — borrowing / consuming Parameter Ownership

- Path: `0377-parameter-ownership-modifiers.md`
- `borrowing` / `consuming` parameter modifiers; the read-vs-consume distinction
  the diagnostic table depends on.

## Relationship map

```text
SE-0446 (~Escapable)
   ├─ SE-0447 (Span) ── SE-0456 (Span properties)
   │      ├─ SE-0467 (MutableSpan)
   │      └─ SE-0485 (OutputSpan)
   └─ SE-0465 (non-escapable stdlib primitives)

SE-0390 (~Copyable) ── SE-0377 (borrowing/consuming)

@lifetime (experimental) ── declares the borrow→source edge across all of the above
```

## Project theory mapping

| Swift carrier | Type-theory reading | Project use |
|---|---|---|
| `~Copyable` | affine (≤ 1 use) | move-only optic state |
| `~Escapable` | region-scoped | scoped witnesses, register paths |
| `~Copyable, ~Escapable` | linear (= 1 use) | session-typed / effect-row carriers |
| `@lifetime` | dependency edge | ties a generated borrow to its source |

Cross-reference: `coding-standards` §07-MemoryManagement (enforced rules) and the
`@BorrowedWitness` notes there (scoped `~Copyable, ~Escapable` witnesses).
