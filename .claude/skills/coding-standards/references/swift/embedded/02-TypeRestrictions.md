# Type Restrictions

This chapter covers fundamental type system restrictions for Embedded Swift compatibility, including type erasure,
closures, error handling, and class instantiation.

## 3.1.1 Type-Erased Declarations

❌ **PROHIBITED:**

```swift
func process(_ value: Any) -> Any { ... }
var storage: [Any] = []
typealias Handler = (Any) -> Void
```

✅ **ALLOWED:**

```swift
func process<T>(_ value: T) -> T { ... }
var storage: [some Numeric] = []  // If using opaque types
typealias Handler<T> = (T) -> Void
```

## 3.1.2 Escaping Closures

❌ **PROHIBITED:**

```swift
func doWork(completion: @escaping () -> Void) { ... }
var callback: (@escaping (Int) -> Void)?
```

✅ **ALLOWED:**

```swift
func doWork(completion: @Sendable (Int) -> Void) async { ... }
// Use async/await or borrowing parameters instead
```

**Note:** Audit call sites for residual `@escaping` during review; prefer async / non-escaping patterns.

## 3.1.3 Untyped Throws

❌ **PROHIBITED:**

```swift
func riskyOperation() throws -> Int { ... }
throw MyError.somethingWrong
```

✅ **ALLOWED:**

```swift
func riskyOperation() throws(MyError) -> Int { ... }
enum ComputationError: Error { ... }
func compute() throws(ComputationError) -> Double { ... }
```

## 3.1.4 Class Instance Creation

❌ **PROHIBITED:**

```swift
class DataProcessor {
    var data: [Int]
    init() { data = [] }
}

func createProcessor() -> DataProcessor {
    return DataProcessor()  // Runtime class instantiation
}
```

✅ **ALLOWED:**

```swift
// Static class values only
class Configuration {
    static let shared = Configuration()
    private init() { }
}

// Prefer structs for most use cases
struct DataProcessor {
    var data: [Int]
}
```
