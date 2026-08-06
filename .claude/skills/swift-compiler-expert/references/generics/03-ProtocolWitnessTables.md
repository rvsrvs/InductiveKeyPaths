# Protocol Witness Tables

Protocol witness tables (PWTs) are the runtime data structures that implement Swift's
protocol-based polymorphism. Understanding them is essential for reasoning about
performance, ABI stability, and the correct use of `@inlinable` and
`@_alwaysEmitIntoClient`.

---

## What a protocol witness table is

When a type conforms to a protocol, the compiler generates a **witness table**: a
contiguous array of function pointers, one per protocol requirement, in a fixed order
determined by the protocol declaration. At runtime, a call through a protocol reference
loads the conforming type's witness table and dispatches through the matching slot index.

```text
protocol Shape {
    func area() -> Double   // slot 0
    func draw()             // slot 1
}

// Witness table for Circle: Shape
┌──────────────────┬──────────────────┐
│ slot 0 → Circle.area  │ slot 1 → Circle.draw  │
└──────────────────┴──────────────────┘
```

The table address is stored alongside the existential value (for `any Shape`) or
passed as an implicit parameter to generic functions that dispatch through it.

---

## Witness table dispatch vs static dispatch

| Call context | Dispatch mechanism | Cost |
|---|---|---|
| Generic function with a concrete type visible, same module | Specialisation → static / inlined | ~zero |
| Generic function, concrete type not visible at call site | Witness-table indirection | one pointer load + indirect call |
| `any Protocol` call | Existential witness-table indirection | one pointer load + indirect call + possible heap alloc |
| `@inlinable` generic function called from another module | Specialisation possible (caller sees body) | ~zero if specialised |

---

## `@inlinable`

`@inlinable` publishes a function's body as part of the module's ABI so that clients
can specialise or inline it:

```swift
@inlinable
public func map<T, U>(_ transform: (T) -> U, over values: [T]) -> [U] {
    values.map(transform)
}
```

Rules and obligations:

- The function body becomes **part of the ABI**. Any change to the body is an
  ABI-breaking change for clients that compiled against the old body.
- All types and declarations referenced in the body must be `public` or themselves
  `@inlinable` (or `@usableFromInline`).
- Private / internal helpers referenced from an `@inlinable` body must be annotated
  `@usableFromInline` to remain accessible after inlining.
- The compiler emits the body into the `.swiftinterface` and into client `.o` files
  that specialise the function.

### When to add `@inlinable`

Add it when:

- The function is a generic hot path and you want clients to specialise it.
- You are shipping a library with `BUILD_LIBRARY_FOR_DISTRIBUTION` enabled and want
  to allow cross-module specialisation.
- The body is stable: changing it will be treated as an ABI break by existing compiled
  clients.

Do **not** add it to:

- Implementation details that may change (use a non-inlinable shim that calls the
  inlinable part).
- Non-public functions (the attribute has no effect; use `@usableFromInline` instead
  to allow referencing from an `@inlinable` body).

---

## `@_alwaysEmitIntoClient`

`@_alwaysEmitIntoClient` is a Swift compiler attribute that forces the function body
to be emitted into every client module that calls it, even without specialisation. It
is stronger than `@inlinable`:

| Attribute | Client behaviour |
|---|---|
| `@inlinable` | Client *may* specialise; ABI entry point still exists in the library |
| `@_alwaysEmitIntoClient` | Client *always* receives a local copy; **no** ABI entry point in the library |

Consequences:

- The function does **not** exist as a symbol in the library binary — it is invisible
  to the dynamic linker.
- Every client module has its own copy of the code; changes in the library do not
  retroactively update deployed clients (they must recompile).
- This is appropriate for thin wrapper functions (e.g. default-argument shims,
  overloads that forward to a versioned implementation) where binary bloat is
  acceptable and backward compatibility via a library ABI symbol is not desired.

### Usage in InductiveKeyPath

`@_alwaysEmitIntoClient` appears on thin forwarding overloads and default-argument
shims in the InductiveKeyPath library. When reviewing such declarations, verify that:

1. The function is truly a thin wrapper — complex logic should not carry this attribute.
2. The declaration is intentionally absent from the library's ABI (no external callers
   that depend on a stable symbol address).

---

## `@usableFromInline`

Marks an `internal` declaration as accessible from `@inlinable` bodies:

```swift
@usableFromInline
internal func _helperImpl<T>(_ x: T) -> T { x }

@inlinable
public func helper<T>(_ x: T) -> T { _helperImpl(x) }
```

Without `@usableFromInline`, the compiler rejects the reference to `_helperImpl` from
the `@inlinable` body.

---

## Specialisation across module boundaries

When a library function is `@inlinable`, a client that calls it with a concrete type
can emit a **specialised copy** in the client module. This copy has the concrete type
substituted in, enabling further optimisations that cannot be performed through the
witness-table call.

Steps the compiler takes:

1. Client reads the function body from the `.swiftinterface` or `.swiftmodule`.
2. Compiler substitutes the concrete type for the type parameter.
3. Compiler optimises the specialised copy (inlining, dead-code elimination, stack
   allocation instead of heap boxing).
4. The specialised copy is emitted into the client `.o`.

If the library is not built with `BUILD_LIBRARY_FOR_DISTRIBUTION`, the `.swiftmodule`
is a binary blob that clients can read for specialisation but that is not stable across
Swift compiler versions.

---

## Witness table and protocol conformance diagnostics

Common witness-table related errors:

| Diagnostic | Cause | Resolution |
|---|---|---|
| `type does not conform to protocol` | A required witness is missing or has the wrong type | Implement the missing requirement; check associated-type bindings |
| `candidate is not as accessible as the protocol requirement` | Witness is `internal` but protocol requires it to be `public` | Raise accessibility of the witness |
| `ambiguous conformance` | Two extensions both provide a witness for the same requirement | Remove the duplicate; one conformance path must dominate |
| `@inlinable function uses internal declaration` | Referenced helper is not `@usableFromInline` | Add `@usableFromInline` to the helper |

For a broader set of generic constraint and conformance diagnostics, see
[../diagnostics/01-DiagnosticPatterns.md](../diagnostics/01-DiagnosticPatterns.md).
