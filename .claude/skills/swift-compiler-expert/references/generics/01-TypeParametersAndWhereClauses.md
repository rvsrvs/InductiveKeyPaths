# Type Parameters and Where Clauses

Swift generics express parameterised types and functions through type parameters and
requirement clauses. The compiler resolves all constraints at compile time, producing
specialised code or — when specialisation is suppressed — a single generic copy that
dispatches through protocol witness tables.

---

## Declaring type parameters

Type parameters appear in angle brackets immediately after the declaration name:

```swift
func identity<T>(_ value: T) -> T { value }

struct Stack<Element> {
    private var storage: [Element] = []
    mutating func push(_ item: Element) { storage.append(item) }
    mutating func pop() -> Element? { storage.popLast() }
}
```

Type parameters may carry requirements inline (`:`) or in a `where` clause:

```swift
// Inline requirement — prefer when there is only one simple constraint:
func printAll<C: Collection>(_ collection: C) where C.Element: CustomStringConvertible {
    for element in collection { print(element) }
}
```

---

## Requirements

| Requirement form | Meaning |
|---|---|
| `T: Protocol` | `T` must conform to `Protocol` |
| `T: Class` | `T` must be a class (or subclass of `Class`) |
| `T == U` | `T` and `U` are the same type |
| `T.AssociatedType == U` | An associated type of `T` equals `U` |
| `T.AssociatedType: Protocol` | An associated type of `T` conforms to `Protocol` |

Multiple requirements can be combined in one `where` clause with commas:

```swift
func merge<K: Hashable, V: Equatable>(_ a: [K: V], _ b: [K: V]) -> [K: V]
    where K: Comparable
{ /* … */ }
```

---

## Primary associated types (SE-0346)

A protocol can declare *primary* associated types in angle brackets. This allows
parameterised protocol shorthand — `some Collection<Int>` instead of a full `where`
clause:

```swift
protocol Collection<Element>: Sequence {
    associatedtype Element
    // …
}

// Opaque return constrained to a specific element type:
func integers() -> some Collection<Int> { [1, 2, 3] }

// Existential constrained to a specific element type:
func printIntegers(_ c: any Collection<Int>) {
    for n in c { print(n) }
}
```

Primary associated types are published in the SE-0346 proposal
(`swiftlang/swift-evolution` → `proposals/0346-light-weight-same-type-syntax.md`).

---

## Conditional conformances (SE-0143)

An extension can make a generic type conform to a protocol only when its type
parameter satisfies a requirement:

```swift
extension Stack: Equatable where Element: Equatable {
    static func == (lhs: Stack<Element>, rhs: Stack<Element>) -> Bool {
        lhs.storage == rhs.storage
    }
}
```

Rules:

- The constraint must be expressible as a `where` clause on the extension.
- Retroactive conditional conformances (to a type you do not own, to a protocol you
  do not own) should carry `@retroactive` in Swift 5.7+ to suppress the warning.
- Overlapping conformances are disallowed; the compiler rejects ambiguous paths.

---

## Opaque type parameters (`some` in parameter position, SE-0341)

Swift 5.7 allows `some Protocol` in parameter position as sugar for an implicit
unnamed type parameter:

```swift
// SE-0341 sugar:
func printFirst(_ c: some Collection) { print(c.first as Any) }

// Desugared equivalent:
func printFirst<C: Collection>(_ c: C) { print(c.first as Any) }
```

The sugar form does not allow the type to be named elsewhere in the signature.
To constrain an associated type (e.g. `C.Element == Int`) or use the
type parameter more than once, use the explicit form.

---

## Generic specialisation

The Swift compiler specialises generic functions at compile time when:

- The concrete type is visible at the call site, and
- The function is in the same module or carries `@inlinable`.

Specialisation eliminates witness-table dispatch and enables further optimisations
(inlining, dead-code elimination). Without it, a call goes through a witness table
indirection. See [03-ProtocolWitnessTables.md](03-ProtocolWitnessTables.md) for how
`@inlinable` and `@_alwaysEmitIntoClient` control specialisation across module boundaries.

---

## Common pitfalls

| Pitfall | Symptom | Resolution |
|---|---|---|
| Same-type requirement on an unrelated associated type | Compiler reports "type parameter cannot be constrained" | That associated type must belong to the constrained protocol or one it refines |
| Conditional conformance conflict | "Conflicting conformance" error | Remove the overlapping extension; only one conformance per type–protocol pair is permitted |
| `some` in parameter position when the type is needed twice | Compiler reports the unnamed type "cannot be used as a type" in the second position | Switch to an explicit type parameter `<T: Protocol>` |
| Missing `@retroactive` | "Extension declares a conformance of imported type" warning (Swift 5.7+) | Add `@retroactive` to the conformance |
