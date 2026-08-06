# Diagnostics References

Topic files for interpreting and resolving Swift compiler diagnostics related to
generics, conformances, and overload resolution.

## Files in this directory

| File | Contents |
|---|---|
| [01-DiagnosticPatterns.md](01-DiagnosticPatterns.md) | Generic constraint failures, ambiguous overloads, missing conformances — patterns and resolutions |

## When to consult this directory

- The compiler reports "type does not conform to protocol" and the cause is unclear.
- An overload resolution fails with "ambiguous use of" or "no exact matches in call".
- A where-clause constraint triggers "cannot convert value of type" unexpectedly.
- Reading a long compiler diagnostic chain to find the root cause.
