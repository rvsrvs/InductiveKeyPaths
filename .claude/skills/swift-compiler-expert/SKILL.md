---
name: swift-compiler-expert
description: This skill should be used when writing or reviewing Swift code that involves generic type parameters, where clauses, existential or opaque types, protocol witness tables, ABI stability, @frozen or @inlinable attributes, symbol mangling, stdlib Collection/Sequence/RawRepresentable protocols, or when diagnosing generic constraint failures, ambiguous overloads, or missing conformances.
metadata:
  type: reference
  role: advisory language-expertise (not enforcement)
  tier: pack
  pack: swift
  invocation: discovered
---

# Swift Compiler Expert

Advisory reference for Swift compiler internals not covered by `swift:swift-ownership-expert`:
generics, ABI stability, Swift Evolution proposals, standard library protocols, and
compiler error diagnosis patterns. This skill supplies **semantics and citations** — the
*why* and the *authoritative source*. It is the companion to `standards:coding-standards`, which
supplies the enforced *rules*. It does not police or rewrite code; it explains, routes,
and shows correct patterns.

Sibling to `swift:swift-ownership-expert`, `swift:swift-syntax-expert`, and `swift:swift-macro-expert`:
language-expertise, not a lint gate.

---

## Scope boundary with `swift:swift-ownership-expert`

`swift:swift-ownership-expert` owns the ownership and lifetime frontier. Consult it — not this
skill — for:

- `~Copyable` (move-only / affine types)
- `~Escapable` (region-scoped / non-escapable types)
- `@lifetime` dependencies and the borrow→source edge
- The `Span` / `MutableSpan` / `OutputSpan` family
- `borrowing` / `consuming` / `inout` parameter ownership

This skill covers everything else the compiler enforces at the type-system and ABI level:
generics, existentials, witness tables, frozen/inlinable ABI, symbol mangling, stdlib
protocol hierarchies, and how to read generic constraint failure diagnostics.

---

## Quick routing table

See [references/README.md](references/README.md) for a navigation guide to all topic
files within this skill.

| Task | Reference |
|---|---|
| Generic type parameters, constraints, where clauses | [references/generics/01-TypeParametersAndWhereClauses.md](references/generics/01-TypeParametersAndWhereClauses.md) |
| Existentials (`any P`) vs opaque types (`some P`) | [references/generics/02-ExistentialsVsOpaqueTypes.md](references/generics/02-ExistentialsVsOpaqueTypes.md) |
| Protocol witness tables, `@inlinable`, `@_alwaysEmitIntoClient` | [references/generics/03-ProtocolWitnessTables.md](references/generics/03-ProtocolWitnessTables.md) |
| ABI stability, `@frozen`, `@inlinable`, resilience | [references/abi/01-ABIStability.md](references/abi/01-ABIStability.md) |
| Symbol mangling and `swift demangle` | [references/abi/02-SymbolMangling.md](references/abi/02-SymbolMangling.md) |
| Key Swift Evolution proposals for this project | [references/evolution/01-KeyProposals.md](references/evolution/01-KeyProposals.md) |
| Collection/Sequence, UnsafePointer, RawRepresentable | [references/stdlib/01-StdlibProtocols.md](references/stdlib/01-StdlibProtocols.md) |
| Generic constraint failures, overload ambiguity, missing conformances | [references/diagnostics/01-DiagnosticPatterns.md](references/diagnostics/01-DiagnosticPatterns.md) |

---

## Verify against live sources first

Swift generics, ABI rules, and stdlib APIs change across releases. **Do not trust memory
for syntax or semantics.** Before quoting a rule as current:

1. Run `DocumentationSearch` (xcode-tools MCP) for the type or attribute — local, fast,
   and newer than training data.
2. For proposal text, `WebFetch` the canonical GitHub path from
   [references/evolution/01-KeyProposals.md](references/evolution/01-KeyProposals.md).
3. For stdlib sources, fetch from `swiftlang/swift` (paths in the stdlib reference)
   rather than reproducing a frozen snapshot.

This skill carries **curated pointers, not inline stdlib copies** — a frozen tree drifts
and violates the repeatable-process principle.

---

## Interaction with project rules

- `standards:coding-standards` §06-Protocols is the **enforced** rule set for protocol conformance
  patterns. This skill is the semantic companion — cite it to explain *why* a rule holds.
- `swift:swift-ownership-expert` owns `~Copyable`, `~Escapable`, `@lifetime`, and `Span`.
  Consult it for any ownership or lifetime question before applying patterns from this
  skill.
- On review, check `@frozen` usage against the ABI stability reference to confirm the
  exhaustiveness commitment is intentional and documented.

---

## References

- [references/generics/](references/generics/) — type parameters, existentials, witness tables
- [references/abi/](references/abi/) — ABI stability, `@frozen`, `@inlinable`, symbol mangling
- [references/evolution/](references/evolution/) — key SE proposals for this project
- [references/stdlib/](references/stdlib/) — Collection/Sequence, UnsafePointer, RawRepresentable
- [references/diagnostics/](references/diagnostics/) — generic constraint and conformance diagnostics

---

`assets/graph.mmd` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
