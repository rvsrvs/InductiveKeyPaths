# Advanced Restrictions

This chapter covers advanced restrictions on unsafe pointer operations, concurrency patterns, and
Foundation/platform-specific types.

## 3.4.1 Unsafe Pointer Operations (Restricted)

❌ **PROHIBITED (without careful justification):**

```swift
// Arbitrary pointer casts
let ptr = UnsafeMutableRawPointer.allocate(byteCount: 100, alignment: 8)
let intPtr = ptr.bindMemory(to: Int.self, capacity: 1)
let anyPtr = UnsafeRawPointer(ptr)

// Untyped memory access
func processBytes(_ bytes: UnsafeRawPointer, count: Int) {
    // Untyped byte processing
}

// Type punning without safety
let double: Double = 3.14
withUnsafeBytes(of: double) { bytes in
    let int = bytes.load(as: Int.self)  // Unsafe type punning
}
```

✅ **ALLOWED (with documentation):**

```swift
// Typed pointer operations
func processInts(_ ptr: UnsafePointer<Int>, count: Int) {
    for i in 0..<count {
        let value = ptr[i]
        // Process value
    }
}

// Safe buffer access
func processBuffer(_ buffer: UnsafeBufferPointer<Double>) {
    for value in buffer {
        // Type-safe iteration
    }
}

// Documented type punning for specific use cases
/// Converts Double to bit pattern for serialization
func doubleToBits(_ value: Double) -> UInt64 {
    return withUnsafeBytes(of: value) { bytes in
        bytes.load(as: UInt64.self)
    }
}
```

## 3.4.2 Concurrency and Asynchronous Patterns

❌ **PROHIBITED:**

```swift
// DispatchQueue with escaping closures
DispatchQueue.main.async {
    // ...
}

DispatchQueue.global().async {
    // ...
}

// OperationQueue
let queue = OperationQueue()
queue.addOperation {
    // ...
}

// GCD semaphores and barriers
let semaphore = DispatchSemaphore(value: 1)
semaphore.wait()
semaphore.signal()

// NSLock and pthread locks
let lock = NSLock()
lock.lock()
defer { lock.unlock() }

// Thread-based concurrency
Thread.detachNewThread {
    // ...
}
```

✅ **ALLOWED:**

```swift
// Structured concurrency with async/await
func processData() async {
    await performWork()
}

// Task groups for parallel work
func processAll() async {
    await withTaskGroup(of: Result.self) { group in
        for item in items {
            group.addTask {
                await process(item)
            }
        }

        for await result in group {
            // Handle result
        }
    }
}

// Actors for synchronization
actor DataStore {
    private var data: [Int] = []

    func append(_ value: Int) {
        data.append(value)
    }
}

// Atomics for lock-free operations
import Atomics

struct Counter {
    let value = ManagedAtomic<Int>(0)

    mutating func increment() {
        value.wrappingIncrement(ordering: .relaxed)
    }
}

// AsyncSequence for async iteration
func processStream() async {
    for await value in asyncSequence {
        // Process value
    }
}
```

## 3.4.3 Foundation and Platform-Specific Types

❌ **PROHIBITED:**

```swift
// Objective-C Foundation types
let nsString: NSString = "text" as NSString
let nsNumber: NSNumber = 42 as NSNumber
let nsData: NSData = Data() as NSData

// Reference-type Foundation classes
let url = NSURL(string: "https://example.com")
let bundle = Bundle.main
let fileManager = FileManager.default

// Codable with untyped errors
func decode(_ data: Data) throws -> Model {
    try JSONDecoder().decode(Model.self, from: data)
}

// UserDefaults (references AppKit/UIKit)
UserDefaults.standard.set(value, forKey: "key")

// NotificationCenter
NotificationCenter.default.addObserver(
    self,
    selector: #selector(handleNotification),
    name: .didFinish,
    object: nil
)
```

✅ **ALLOWED:**

```swift
// Pure Swift value types
let string: String = "text"
let number: Int = 42
let data: Data = Data()

// Swift-native URL type (if available in Embedded Swift)
// Or custom URL type
struct URL {
    let string: String
}

// Explicit error types with typed throws
enum DecodingError: Error {
    case invalidData
    case decodingFailed
}

func decode(_ data: Data) throws(DecodingError) -> Model {
    // Custom decoding logic
}

// Custom key-value storage
struct Storage {
    private var values: [String: Data] = [:]

    mutating func set<T: Codable>(_ value: T, forKey key: String) {
        // Implementation
    }
}

// Manual notification pattern with async
actor NotificationCenter {
    typealias Handler = @Sendable () async -> Void
    private var handlers: [String: [Handler]] = [:]

    func addObserver(
        forName name: String,
        handler: @escaping Handler
    ) {
        handlers[name, default: []].append(handler)
    }

    func post(name: String) async {
        for handler in handlers[name] ?? [] {
            await handler()
        }
    }
}
```
