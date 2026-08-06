# Compiler Expert — References

Topic files covering Swift compiler internals. Read the file that matches your task.

## Directories

| Directory | Contents |
|---|---|
| [generics/](generics/) | Type parameters, where clauses, existentials, opaque types, witness tables |
| [abi/](abi/) | ABI stability, `@frozen`, `@inlinable`, resilience, symbol mangling |
| [evolution/](evolution/) | Key Swift Evolution proposals relevant to this project |
| [stdlib/](stdlib/) | Collection/Sequence protocols, UnsafePointer, RawRepresentable |
| [diagnostics/](diagnostics/) | Generic constraint failures, overload ambiguity, missing conformances |

## Choosing the right reference

- **Generic type parameters, constraints, or where clauses** — `generics/01-TypeParametersAndWhereClauses.md`
- **`any P` vs `some P`, existential boxing, `any` overhead** — `generics/02-ExistentialsVsOpaqueTypes.md`
- **Protocol witness tables, `@inlinable`, `@_alwaysEmitIntoClient`** — `generics/03-ProtocolWitnessTables.md`
- **`@frozen`, `@inlinable`, library evolution, ABI stability** — `abi/01-ABIStability.md`
- **Symbol mangling, `swift demangle`, name lookup** — `abi/02-SymbolMangling.md`
- **Which SE proposals introduced a feature** — `evolution/01-KeyProposals.md`
- **Collection/Sequence conformance, UnsafePointer, RawRepresentable** — `stdlib/01-StdlibProtocols.md`
- **Reading a generic constraint error, overload failure, missing conformance** — `diagnostics/01-DiagnosticPatterns.md`
