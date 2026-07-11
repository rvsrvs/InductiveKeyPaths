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

---
