# Generics References

Topic files for Swift generics, from basic type parameters through protocol witness tables.

## Files in this directory

| File | Contents |
|---|---|
| [01-TypeParametersAndWhereClauses.md](01-TypeParametersAndWhereClauses.md) | `<T>`, `where` clauses, primary associated types, conditional conformances |
| [02-ExistentialsVsOpaqueTypes.md](02-ExistentialsVsOpaqueTypes.md) | `any P` existential boxing vs `some P` opaque types, performance trade-offs |
| [03-ProtocolWitnessTables.md](03-ProtocolWitnessTables.md) | Protocol witness tables, `@inlinable`, `@_alwaysEmitIntoClient`, specialization |

## Choosing the right file

- Writing or reviewing a generic type or function with constraints → `01-TypeParametersAndWhereClauses.md`
- Choosing between `any` and `some`, or reading an "existential" diagnostic → `02-ExistentialsVsOpaqueTypes.md`
- Adding `@inlinable` or `@_alwaysEmitIntoClient`, or understanding why a protocol call goes through a witness table → `03-ProtocolWitnessTables.md`
