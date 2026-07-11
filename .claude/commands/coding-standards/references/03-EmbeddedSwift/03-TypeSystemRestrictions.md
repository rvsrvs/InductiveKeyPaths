# Type System Restrictions

This chapter covers restrictions on protocol existentials, heap allocation, standard library types, and metatype usage.

## 3.3.1 Protocol Existentials and Type Erasure

❌ **PROHIBITED:**

```swift
// Given a protocol with an associated type as existential
protocol Container {
    associatedtype Item
    var items: [Item] { get }
}

// This is disallowed - existential with associated type
var containers: [any Container] = []

// Type-erased protocol
protocol Drawable {
    func draw()
}
var drawables: [any Drawable] = []  // Existential boxing

// AnyHashable, AnySequence, etc.
let anyHashables: [AnyHashable] = [1, "two", 3.0]
let anySequence = AnySequence([1, 2, 3])
```

✅ **ALLOWED:**

```swift
// Concrete generic type
struct TypedContainer<Item> {
    var items: [Item]
}

var intContainers: [TypedContainer<Int>] = []
var stringContainers: [TypedContainer<String>] = []

// Opaque return type
func makeContainer() -> some Container {
    TypedContainer(items: [1, 2, 3])
}

// Specific protocol without associated types
protocol Drawable {
    func draw()
}

struct DrawableCollection<T: Drawable> {
    var items: [T]
}

// Typed collections
let hashables: [Int] = [1, 2, 3]
let sequence: [Int] = [1, 2, 3]
```

## 3.3.2 Heap Allocation and Reference Semantics

❌ **PROHIBITED:**

```swift
// Allocating classes at runtime
class Node {
    var value: Int
    var next: Node?
    init(value: Int) { self.value = value }
}

func buildList() -> Node {
    let head = Node(value: 1)  // Runtime allocation
    head.next = Node(value: 2) // More runtime allocation
    return head
}

// Capturing self in escaping closures
class Worker {
    var data: [Int] = []

    func doAsyncWork(completion: @escaping () -> Void) {
        DispatchQueue.global().async { [weak self] in
            self?.data.append(1)
            completion()
        }
    }
}

// Reference cycles with closures
class Manager {
    var onComplete: (() -> Void)?

    func setup() {
        onComplete = { [self] in  // Captures self
            self.cleanup()
        }
    }
}
```

✅ **ALLOWED:**

```swift
// Stack-allocated value types
struct Node<T> {
    var value: T
    var next: UnsafePointer<Node<T>>?
}

// Or use arrays for linked structures
struct List<T> {
    var nodes: [T]
    var indices: [Int]  // Next pointers as indices
}

// Async/await instead of escaping closures
actor Worker {
    var data: [Int] = []

    func doAsyncWork() async {
        await Task.detached {
            // work
        }.value
        data.append(1)
    }
}

// Value type with borrowing
struct Manager {
    func setup(borrowing callback: () -> Void) {
        callback()
    }
}

// Static class values only
class Configuration {
    static let shared = Configuration()
    private init() { }
}
```

## 3.3.3 Standard Library Type Restrictions

❌ **PROHIBITED:**

```swift
// Type-erased wrappers
let any: Any = 42
let anyObject: AnyObject = NSObject()
let anyHashable: AnyHashable = "string"
let anyCollection: AnyCollection<Int> = AnyCollection([1, 2, 3])
let anySequence: AnySequence<Int> = AnySequence([1, 2, 3])
let anyIterator: AnyIterator<Int> = AnyIterator([1, 2, 3].makeIterator())

// Existential collections with protocols
let errors: [Error] = [MyError.one, MyError.two]
let equatables: [any Equatable] = [1, "two", 3.0]

// NSArray, NSDictionary (Objective-C bridging)
let nsArray: NSArray = [1, 2, 3] as NSArray
let nsDict: NSDictionary = ["key": "value"] as NSDictionary
```

✅ **ALLOWED:**

```swift
// Concrete types
let value: Int = 42
let object: SomeConcreteClass = SomeConcreteClass()
let hashable: String = "string"
let collection: [Int] = [1, 2, 3]
let sequence: Array<Int> = [1, 2, 3]

// Generic collections with specific types
struct ErrorCollection<E: Error> {
    var errors: [E]
}

let myErrors: ErrorCollection<MyError> = ErrorCollection(
    errors: [.one, .two]
)

// Swift native collections only
let array: [Int] = [1, 2, 3]
let dict: [String: String] = ["key": "value"]
let set: Set<Int> = [1, 2, 3]
```

## 3.3.4 Metatype and Existential Restrictions

❌ **PROHIBITED:**

```swift
// Storing metatypes as Any.Type
let types: [Any.Type] = [Int.self, String.self, Double.self]

// Existential metatypes
protocol P { }
let metatype: P.Type = ConcreteP.self
var metatypes: [P.Type] = []

// Runtime type instantiation
func create<T>(_ type: T.Type) -> T {
    return type.init()  // Requires runtime instantiation
}
```

✅ **ALLOWED:**

```swift
// Compile-time type constraints
func process<T: Numeric>(_ type: T.Type, value: T) -> T {
    return value * 2
}

// Phantom types for compile-time type safety
struct Tagged<Tag, Value> {
    let value: Value
}

enum UserIDTag { }
typealias UserID = Tagged<UserIDTag, Int>

// Static factory methods
protocol Makeable {
    static func make() -> Self
}

struct Factory<T: Makeable> {
    static func create() -> T {
        return T.make()  // Static dispatch
    }
}
```
