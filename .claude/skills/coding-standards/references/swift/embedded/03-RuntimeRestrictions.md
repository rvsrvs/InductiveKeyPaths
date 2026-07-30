# Runtime Restrictions

This chapter covers restrictions on runtime features including reflection, Objective-C interoperability, and dynamic
language features.

## 3.2.1 Reflection and Runtime Type Inspection

❌ **PROHIBITED:**

```swift
// Runtime reflection
let mirror = Mirror(reflecting: value)
for (label, value) in mirror.children {
    print("\(label ?? "unlabeled"): \(value)")
}

// Runtime type checking
let typeName = type(of: instance)
let stringType = String(describing: typeName)

// Dynamic casting with Any
func process(_ items: [Any]) {
    for item in items {
        if let str = item as? String {
            // ...
        }
    }
}
```

✅ **ALLOWED:**

```swift
// Compile-time type information (in generics)
func process<T>(_ value: T) where T: CustomStringConvertible {
    print(value.description)
}

// Static type checking with protocols
func processStrings(_ items: [String]) {
    for item in items {
        // Type is known at compile time
    }
}

// Pattern matching with known types
enum Value {
    case int(Int)
    case string(String)
}

func process(_ value: Value) {
    switch value {
    case .int(let i): print(i)
    case .string(let s): print(s)
    }
}
```

## 3.2.2 Objective-C Runtime and Interoperability

❌ **PROHIBITED:**

```swift
// @objc attributes and NSObject inheritance
@objc class DataModel: NSObject {
    @objc dynamic var value: Int = 0
}

// Objective-C selectors
let selector = #selector(someMethod)
performSelector(selector)

// Key-Value Observing (KVO)
observation = object.observe(\.property) { object, change in
    // ...
}

// Key-Value Coding (KVC)
setValue(42, forKey: "someProperty")
let value = value(forKey: "someProperty")

// Unmanaged references
let unmanagedRef = Unmanaged.passRetained(object)
```

✅ **ALLOWED:**

```swift
// Pure Swift types
struct DataModel {
    var value: Int = 0
}

// Observation with Swift Observation framework (if available)
// or manual observation pattern
protocol Observable {
    associatedtype Value
    var observers: [(Value) -> Void] { get set }
    mutating func addObserver(_ observer: @escaping (Value) -> Void)
}

// Type-safe property access
struct Model {
    var property: Int
}
let keyPath = \Model.property
let value = model[keyPath: keyPath]
```

## 3.2.3 Dynamic Features

❌ **PROHIBITED:**

```swift
// @dynamicMemberLookup
@dynamicMemberLookup
struct DynamicStruct {
    subscript(dynamicMember member: String) -> Any {
        // ...
    }
}

// @dynamicCallable
@dynamicCallable
struct Callable {
    func dynamicallyCall(withArguments args: [Any]) -> Any {
        // ...
    }
}

// Runtime method dispatch
class Base {
    @objc dynamic func method() { }
}
```

✅ **ALLOWED:**

```swift
// Static member lookup with KeyPaths
struct TypedStruct<T> {
    subscript<Value>(keyPath: KeyPath<T, Value>) -> Value {
        // Type-safe access
    }
}

// Callable as function (static)
struct Callable {
    func callAsFunction(_ arg: Int) -> String {
        String(arg)
    }
}

// Static dispatch with protocols
protocol Processable {
    func process() -> Result
}

struct Processor: Processable {
    func process() -> Result {
        // Statically dispatched
    }
}
```
