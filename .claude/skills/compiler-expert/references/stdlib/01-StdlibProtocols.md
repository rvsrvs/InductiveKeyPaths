# Standard Library Protocols

`01-StdlibProtocols.md` covers three standard library areas most relevant to InductiveKeyPath:
the `Collection`/`Sequence` hierarchy, the `UnsafePointer` family, and
`RawRepresentable`.

Always verify against the live stdlib source (`swiftlang/swift` on GitHub) rather
than relying on this summary. API spellings change between Swift releases.

---

## `Sequence` and `Collection` hierarchy

### Protocol inheritance chain

```text
Sequence
  └─ Collection
       ├─ BidirectionalCollection
       │    └─ RandomAccessCollection
       │         └─ MutableCollection (orthogonal axis)
       └─ MutableCollection (can also refine Collection directly)
```

`StringProtocol` and `LazySequenceProtocol` sit alongside this chain as separate
refinements of `Sequence`.

### Key associated types

| Protocol | `Element` | `Index` | `SubSequence` |
|---|---|---|---|
| `Sequence` | Required | — | `any Sequence<Self.Element>` (default) |
| `Collection` | Required | Required | `Self.SubSequence` (often `Slice<Self>`) |
| `BidirectionalCollection` | Inherited | Inherited | `Slice<Self>` or custom |
| `RandomAccessCollection` | Inherited | Must be `Strideable` | `Slice<Self>` or custom |

### Minimum `Collection` conformance

```swift
struct MyCollection: Collection {
    typealias Index = Int

    var startIndex: Int { 0 }
    var endIndex: Int { storage.count }

    subscript(position: Int) -> Element {
        storage[position]
    }

    func index(after i: Int) -> Int { i + 1 }

    private let storage: [Element]
}
```

All other `Collection` methods (`map`, `filter`, `first`, `count`, etc.) have default
implementations in terms of `startIndex`, `endIndex`, `subscript`, and `index(after:)`.

### `Index` requirements

- Indices must be `Comparable`.
- For `RandomAccessCollection`, the index must also be `Strideable` with `Stride == Int`
  (or implement `index(_:offsetBy:)` and `distance(from:to:)` in O(1)).
- Indices are **not** required to be integers — use integer indices only when random
  access is genuinely O(1).

### Lazy collections

Wrap any `Sequence` or `Collection` with `.lazy` to defer element computation:

```swift
let squares = (0..<1000).lazy.map { $0 * $0 }
// No computation happens until elements are accessed.
```

Lazy wrappers (`LazyMapSequence`, `LazyFilterCollection`, etc.) conform to the same
protocol hierarchy; they forward the `Index` type from their base.

---

## `UnsafePointer` family

The `UnsafePointer` family provides direct memory access for performance-critical
low-level code. All members carry the `Unsafe` prefix as a reminder that the caller
is responsible for memory safety.

### Type hierarchy

| Type | Mutability | Typed |
|---|---|---|
| `UnsafePointer<T>` | Read-only | Yes — `T` is the pointee type |
| `UnsafeMutablePointer<T>` | Read-write | Yes |
| `UnsafeRawPointer` | Read-only | No — byte-level access |
| `UnsafeMutableRawPointer` | Read-write | No |
| `UnsafeBufferPointer<T>` | Read-only | Yes — contiguous slice |
| `UnsafeMutableBufferPointer<T>` | Read-write | Yes — contiguous slice |

### Common operations

```swift
// Typed read:
let value: Int = pointer.pointee

// Typed write:
mutablePointer.pointee = 42

// Advance by element:
let next = pointer.advanced(by: 1)

// Byte-level read of an Int (load unaligned):
let raw: UnsafeRawPointer = ...
let value = raw.loadUnaligned(as: Int.self)

// Buffer iteration:
for element in bufferPointer { /* element: T */ }
```

### Safety rules

- A pointer is valid only as long as the allocation it references is live.
- Never store an `UnsafePointer` across a call that may trigger reallocation of the
  backing storage (e.g., appending to a `Array` whose `withUnsafeBufferPointer` scope
  you are inside).
- Prefer `withUnsafeBytes` / `withUnsafeMutableBytes` (on `Data`, `Array`, etc.) over
  manual pointer management; the closure scope delimits the valid lifetime.
- For non-escapable, region-scoped access, prefer `Span` / `MutableSpan` (see
  `swift-ownership-expert`).

---

## `RawRepresentable`

`RawRepresentable` bridges a Swift type to a raw value (typically `Int`, `String`, or
`Data`), enabling interoperability with C enums, Codable bridging, and key-path
subscripts over raw-valued enums.

### Protocol definition (simplified)

```swift
public protocol RawRepresentable<RawValue> {
    associatedtype RawValue
    init?(rawValue: RawValue)
    var rawValue: RawValue { get }
}
```

### Automatic synthesis

The compiler synthesises `RawRepresentable` for:

- Enums with a raw type: `enum Direction: String { case north, south, east, west }`
- Enums backed by `Int`, `UInt`, `Float`, `Double`, `String`, `Character`, or
  `Unicode.Scalar`.

The synthesised `init?(rawValue:)` returns `nil` if the raw value does not match any
case.

### Key-path subscript and `RawRepresentable`

`RawRepresentable` conformance combined with `CaseIterable` is a common pattern for
building tag-based key-path subscripts over enum-keyed dictionaries:

```swift
enum Feature: String, CaseIterable { case darkMode, notifications }

struct Settings {
    subscript(feature: Feature) -> Bool {
        get { store[feature.rawValue] ?? false }
        set { store[feature.rawValue] = newValue }
    }
    private var store: [String: Bool] = [:]
}
```

### Common pitfalls

| Pitfall | Symptom | Resolution |
|---|---|---|
| Non-unique raw values | Compiler error on synthesis | Each case must have a distinct raw value |
| `init?(rawValue:)` not `nil`-initializable | Unexpected `nil` at runtime | Verify all expected raw values are declared cases |
| Using `RawRepresentable` across module boundaries with a `String` raw type | Performance: String comparison on every lookup | Use integer-backed enums for hot-path dispatch |
