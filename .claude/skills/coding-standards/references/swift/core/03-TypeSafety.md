# Type Safety Requirements

## 6.1 Generic Types

Prefer generic types over type erasure:

✅ **PREFERRED:**

```swift
struct Container<Element> {
    var items: [Element]
}
```

### 6.2 Protocol Constraints

Use protocol constraints appropriately:

✅ **ALLOWED:**

```swift
func compute<T: Numeric>(value: T) -> T { ... }
```

### 6.3 Opaque Types

Use opaque types when appropriate:

✅ **ALLOWED:**

```swift
func makeStorage() -> some VectorStorage { ... }
```

### 6.4 Interface Over Examples

The interface-over-examples principle applies to public API, not only to skill authoring:
enumerated cases, precise field and parameter names, and macro-generated signatures should be
self-guiding, so a caller reads intent from the type itself rather than from a usage example in
a doc comment. Prefer an expressive signature over a doc-comment example block; keep an example
only where it conveys non-redundant structure the signature cannot express. See
`references/context/01-ContextEngineering.md` §18.6.

---
