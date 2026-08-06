# Key Swift Evolution Proposals

`01-KeyProposals.md` lists SE proposals that directly affect InductiveKeyPath's design or the
compiler internals covered by `swift-compiler-expert`. Always `WebFetch` the live proposal text
rather than relying on this summary — proposals can be amended after acceptance.

## GitHub base URL

```text
https://github.com/apple/swift-evolution/blob/main/proposals/
```

Append `NNNN-proposal-slug.md` for the canonical text.

---

## Generics and type system

| Proposal | Title | Relevance |
|---|---|---|
| SE-0143 | Conditional conformances | Extending generic types to conform when type parameters satisfy requirements |
| SE-0296 | `async`/`await` | Async function types in generic signatures |
| SE-0341 | `some` in parameter position | Implicit unnamed type parameters for concise generic functions |
| SE-0346 | Lightweight same-type requirements (`primary associated types`) | `some Collection<Int>` syntax |
| SE-0352 | Implicitly opened existentials | Allow passing `any P` where a generic `<T: P>` is expected in limited cases |
| SE-0358 | Primary associated types in the standard library | Adopts SE-0346 in `Collection`, `Sequence`, etc. |
| SE-0390 | `noncopyable` structs and enums (move-only) | **Owned by `swift-ownership-expert`** — listed for cross-reference only |
| SE-0427 | Noncopyable generics (phase 2) | **Owned by `swift-ownership-expert`** — listed for cross-reference only |

---

## ABI and resilience

| Proposal | Title | Relevance |
|---|---|---|
| SE-0193 | Cross-module inlining and specialisation | Defines `@inlinable`, `@usableFromInline`, and cross-module optimisation semantics |
| SE-0260 | Library evolution for stable ABI | Formalises resilience, `@frozen`, and `.swiftinterface` |

---

## Existentials

| Proposal | Title | Relevance |
|---|---|---|
| SE-0309 | Unlock existentials for all protocols | Removes the "protocol can only be used as a generic constraint" limitation for most protocols |
| SE-0335 | Introduce existential `any` | Requires the `any` keyword for existential types; improves clarity |
| SE-0352 | Implicitly opened existentials | Cross-reference with SE-0341; enables limited implicit opening |

---

## Key paths

| Proposal | Title | Relevance |
|---|---|---|
| SE-0161 | Smart key paths | Original key-path proposal; defines `KeyPath`, `WritableKeyPath`, `ReferenceWritableKeyPath` |
| SE-0252 | Key path member lookup | `@dynamicMemberLookup` + key paths; subscript forwarding pattern |
| SE-0295 | Codable synthesis for enums with associated values | Adjacent — enum coding and key-path-like reflection |

---

## Standard library

| Proposal | Title | Relevance |
|---|---|---|
| SE-0235 | Ignoring parameters in key paths | `\.self` as identity key path |
| SE-0233 | Make `Numeric` refine a new `AdditiveArithmetic` | Protocol hierarchy clarity |
| SE-0270 | Add `Collection` operations from SE-0074 | Lazy sequence and collection extensions |
| SE-0358 | Primary associated types in stdlib | `Collection<Element>`, `Sequence<Element>` shorthand |

---

## Ownership and lifetimes (cross-reference)

Proposals below are owned by `swift-ownership-expert`, not `swift-compiler-expert`.
They are listed here only so you can route queries to the right skill.

| Proposal | Owned by |
|---|---|
| SE-0377 (`borrowing` / `consuming`) | `swift-ownership-expert` |
| SE-0390 (`~Copyable`) | `swift-ownership-expert` |
| SE-0446 (`~Escapable`) | `swift-ownership-expert` |
| SE-0447, SE-0456, SE-0467, SE-0485 (`Span` family) | `swift-ownership-expert` |
| SE-0465 (non-escapable stdlib adoption) | `swift-ownership-expert` |

---

## Fetching live proposal text

Use `WebFetch` to retrieve the current text before citing specific wording:

```text
https://github.com/apple/swift-evolution/blob/main/proposals/0193-cross-module-inlining-and-specialization.md
https://github.com/apple/swift-evolution/blob/main/proposals/0260-library-evolution.md
https://github.com/apple/swift-evolution/blob/main/proposals/0335-existential-any.md
https://github.com/apple/swift-evolution/blob/main/proposals/0346-light-weight-same-type-syntax.md
https://github.com/apple/swift-evolution/blob/main/proposals/0352-implicit-open-existentials.md
```
