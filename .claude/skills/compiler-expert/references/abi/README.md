# ABI References

Topic files for Swift ABI stability, resilience, and symbol mangling.

## Files in this directory

| File | Contents |
|---|---|
| [01-ABIStability.md](01-ABIStability.md) | ABI stability, `@frozen`, `@inlinable`, resilience, `BUILD_LIBRARY_FOR_DISTRIBUTION` |
| [02-SymbolMangling.md](02-SymbolMangling.md) | Swift symbol mangling scheme, `swift demangle`, common patterns |

## Choosing the right file

- Adding `@frozen` to a struct or enum, or asking whether a change is ABI-breaking → `01-ABIStability.md`
- Reading a mangled symbol in a crash log or linker error, or using `swift demangle` → `02-SymbolMangling.md`
