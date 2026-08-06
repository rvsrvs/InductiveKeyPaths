# Existentials vs Opaque Types

Swift provides two ways to abstract over a type at the call site: **existentials** (`any P`)
and **opaque types** (`some P`). They look similar but have different performance
characteristics, identity semantics, and usage rules.

---

## Existentials — `any Protocol`

An existential value boxes a concrete conforming type behind a protocol interface. The
`any` keyword (required in Swift 5.7+) makes the boxing explicit:

```swift
let shape: any Shape = Circle(radius: 5)
```

### How existential boxing works

The compiler stores the value in a fixed-size *existential container*:

```text
┌────────────────────────┬──────────────────────────┐
│  value buffer (3 words)│  pointer to witness table │
│  (or heap pointer)     │  (protocol metadata)      │
└────────────────────────┴──────────────────────────┘
```

Values larger than 3 words are heap-allocated (existential heap boxing). Small values
fit inline. The witness-table pointer is looked up at runtime for each protocol method
call, adding one level of indirection.

### Restrictions

- Protocols with `Self` requirements or associated types cannot be used directly as
  existentials unless constrained with primary associated types (SE-0352):
  `any Collection<Int>` is valid; bare `any Collection` is valid but loses the element type.
- `any P & Q` (existential composition) is supported for protocol lists without
  `Self` or associated-type requirements.
- You cannot store two `any P` values and test for same-type equality without casting.

### When to use `any`

- When the concrete type varies at runtime (heterogeneous collections, injected
  dependencies, delegate slots).
- When the value must cross module or ABI boundaries with type erasure.
- When specialisation is not available or not desired.

---

## Opaque types — `some Protocol`

An opaque type hides the concrete type from the caller but keeps it stable and known to
the compiler. There is **no existential boxing** — the concrete type is fixed for the
lifetime of the value.

```swift
func makeShape() -> some Shape {
    Circle(radius: 5)   // concrete type is Circle; caller sees only Shape API
}
```

### Key properties

- **No runtime overhead** — the concrete type is resolved at compile time; calls
  dispatch statically (or are inlined) rather than through a witness table.
- **Type identity is preserved** — two calls to the same function return the same
  concrete type; the compiler can prove equality.
- **One concrete type per control flow path** — all `return` statements in a function
  returning `some P` must return the same concrete type.

### `some` in return position vs parameter position

| Position | Meaning |
|---|---|
| Return: `-> some P` | Caller cannot name the type; compiler knows it |
| Parameter: `(_ x: some P)` | Sugar for an implicit unnamed type parameter (SE-0341) |

### Opaque type restrictions

- Cannot be used as a stored property type (the hidden type must be determined from a
  function body; properties have no body).
- Cannot return different concrete types from different branches without wrapping in
  an explicit type-erased container.

---

## Comparison table

| Property | `any Protocol` | `some Protocol` |
|---|---|---|
| Boxing | Runtime existential container | None — concrete type, compile-time |
| Protocol dispatch | Witness-table indirection at runtime | Static dispatch / inlining |
| Associated types | Restricted (primary associated types only) | Full — the concrete type is known |
| Value returned same-type across calls | Not guaranteed | Guaranteed by compiler |
| Allowed in stored properties | Yes | No |
| Heterogeneous collections | Yes — `[any P]` | No — `[some P]` is illegal |

---

## Choosing between them

Use `some P` (opaque) when:

- The concrete type is determined at the call site or return expression.
- You want static dispatch and zero boxing overhead.
- You are writing a function whose return type is an implementation detail.

Use `any P` (existential) when:

- The concrete type varies at runtime.
- Heterogeneous values conforming to `P` must be stored.
- Writing a protocol-typed stored property or a heterogeneous collection.

---

## Migration: SE-0335 (existential `any`) and SE-0352 (primary associated types)

Before Swift 5.7, protocols used as types did not require `any`. In Swift 5.7+, the
compiler emits a warning for bare protocol-as-type usage; Swift 6 makes it an error.
Migration steps:

1. Add `any` before each existential type at use sites.
2. For constrained existentials (`any Collection<Int>`), update the protocol declaration
   to declare a primary associated type (SE-0346) if it does not already.
3. Replace `AnySequence<T>` / `AnyCollection<T>` wrappers with `any Sequence<T>` /
   `any Collection<T>` where the boxing overhead is acceptable.
