# Compiler Diagnostic Patterns

Swift's compiler diagnostics for generics and protocol conformances can be verbose.
`01-DiagnosticPatterns.md` documents the most common patterns, their root causes, and how to fix them.

---

## Reading a diagnostic chain

Swift often emits a primary diagnostic followed by one or more notes. The primary
diagnostic names the symptom; the notes identify the specific unsatisfied requirement
or the conflicting candidates. Always read the **notes** before making a fix — the
primary diagnostic alone rarely points to the right resolution.

```text
error: type 'MyType' does not conform to protocol 'Collection'          ← symptom
note: protocol requires property 'startIndex' with type 'MyType.Index'  ← root cause
note: candidate has non-matching type 'Int'                             ← specific mismatch
```

---

## Generic constraint failures

### "Type does not conform to protocol"

| Cause | Resolution |
|---|---|
| Missing required witness (method or property) | Implement the missing witness with the exact signature the protocol requires |
| Witness has wrong type | Match the concrete type to the protocol's associated-type requirement |
| Witness is `internal` or `private` | The witness must be at least as accessible as the protocol requirement |
| Associated type cannot be inferred | Declare `typealias AssocType = ConcreteType` explicitly in the conforming type |
| Conditional conformance conflict | Remove the duplicate; only one conformance per type–protocol pair is permitted |

### "Cannot convert value of type X to expected argument type Y" in generic context

This often means a generic constraint is unsatisfied. The compiler infers the wrong
type for a type parameter or cannot find a conformance:

```swift
func process<T: Encodable>(_ value: T) { ... }
process(myValue)   // error if myValue's type doesn't conform to Encodable
```

Resolution steps:

1. Check whether the concrete type conforms to the required protocol.
2. If the conformance exists in another module, ensure the module is imported.
3. If the conformance is conditional (`extension Foo: Bar where T: Baz`), check
   that the condition is satisfied at the call site.

### "Expression type is ambiguous without more context"

The type checker cannot determine the type parameter from context:

```swift
let result = decode()   // what is T?
```

Resolution: add an explicit type annotation or provide a concrete return type:

```swift
let result: MyDecodable = decode()
// or:
let result = decode() as MyDecodable
```

---

## Ambiguous overload resolution

### "Ambiguous use of operator / function"

The compiler found two or more overloads that could apply and cannot choose:

```text
error: ambiguous use of 'append'
note: found this candidate
note: found this candidate
```

Resolution steps:

1. Add an explicit type annotation on the receiver or argument to disambiguate.
2. Cast the argument to the specific overload's parameter type.
3. If you own the overload set, consider renaming one overload or using distinct
   labels.

### "No exact matches in call to operator" / "No exact matches in call to instance method"

The argument types do not match any overload:

```text
error: no exact matches in call to instance method 'encode'
note: candidate requires that 'T' conform to 'Encodable'
```

Resolution: ensure the argument type conforms to the required protocol, or use an
explicit cast to a conforming type.

---

## Missing conformances

### "Candidate requires conformance X to Y"

A protocol extension provides a method only when a conformance is satisfied:

```swift
extension Sequence where Element: Comparable {
    func sortedElements() -> [Element] { sorted() }
}
mySequence.sortedElements()   // error if Element is not Comparable
```

Resolution: constrain the call site so the element type is `Comparable`, or provide
a non-constrained alternative.

### "Type X does not conform to protocol Hashable / Equatable"

Common in dictionary key types, `Set` element types, and `switch` expressions:

| Cause | Resolution |
|---|---|
| Struct has stored properties that are not `Equatable` | Make all stored properties `Equatable`; synthesis then works automatically |
| Class with identity equality wanted | Do not synthesise; implement `==` and `hash(into:)` manually |
| Enum with associated values | Each associated value type must be `Equatable`/`Hashable` for synthesis |

### "Conformance of X to Y was already stated"

Two extensions declare the same conformance, or a conditional conformance duplicates
an unconditional one:

```swift
extension Foo: Bar { }   // first
extension Foo: Bar { }   // duplicate — error
```

Resolution: remove the duplicate extension.

---

## `@inlinable` body visibility errors

### "@inlinable function uses internal declaration"

An `@inlinable` function references a declaration that is not public or
`@usableFromInline`:

```text
error: '@inlinable' function cannot reference internal '_helper'
fix-it: add '@usableFromInline' to '_helper'
```

Resolution: add `@usableFromInline` to `_helper`. Do not make it `public` unless it
is genuinely part of the public API.

---

## `@frozen` exhaustiveness warnings

### "Switch covers known cases, but has additional unknown values"

A `switch` on a non-`@frozen` enum from a library-evolution module is missing the
`@unknown default` case:

```swift
switch direction {
case .north: ...
case .south: ...
// error: switch must be exhaustive, consider adding '@unknown default'
}
```

Resolution: add `@unknown default: break` (or a real handler). This is correct even
if you believe the enum is exhaustive today — library evolution allows new cases.

If you **own** the enum and it is truly closed, mark it `@frozen`. See
[../abi/01-ABIStability.md](../abi/01-ABIStability.md) for the obligations that
implies.

---

## Ownership diagnostic cross-reference

Diagnostics involving `~Copyable`, `~Escapable`, `@lifetime`, or `borrowing` /
`consuming` are covered by `swift-ownership-expert`, not `01-DiagnosticPatterns.md`. Route those
queries to that skill's diagnostic table.
