# Quick Reference Summary

## Critical Project Rules

| Rule | Requirement | | ------------------------------ | ---------------------------------------------- | |
**Package.swift dependencies** | **MUST have user approval before ANY changes** | | Automatic dependency changes |
Prohibited - always request approval first |

### Prohibited Constructs (Non-Macro Code)

| Construct | Reason | Alternative | | ---------------------------- | ----------------------- |
-------------------------------- | | `Any`, `AnyObject` | Type erasure | Generic types `<T>` | | `@escaping` closures |
Heap allocation | `async/await`, `borrowing` | | `throws` (untyped) | Runtime errors | `throws(ErrorType)` | | Runtime
class instantiation | Heap allocation | Static values, structs | | `Mirror`, `type(of:)` | Runtime reflection |
Compile-time generics | | `@objc`, `NSObject` | ObjC runtime | Pure Swift types | | `@dynamicMemberLookup` | Runtime
dispatch | Static `KeyPath` | | `any Protocol` | Existential boxing | `some Protocol`, generics | | `DispatchQueue` |
GCD with closures | Structured concurrency | | `NSString`, `NSArray` | ObjC bridging | Swift native types | | `[Error]`
collections | Existentials | Generic `ErrorCollection<E>` | | Untyped pointers | Type safety | Typed `UnsafePointer<T>`
| | `.tab` in macro code | Inconsistent formatting | `.spaces(n)` | | **Static builder functions** | **Namespace
pollution** | **Initializers on return types** |

### Allowed Patterns

| Pattern | Use Case | Example | | ------------------------ | ------------------------ |
------------------------------------------------------------------------ | | Generic types | Type-safe abstractions |
`struct Container<T>` | | `async/await` | Asynchronous code | `func work() async` | | `Actor` types | Synchronization |
`actor DataStore` | | `Atomics` | Lock-free ops | `ManagedAtomic<Int>` | | Typed throws | Error handling |
`throws(MyError)` | | `borrowing` | Ownership | `func f(borrowing x: T)` | | `consuming` | Move semantics |
`func f(consuming x: T)` | | `~Copyable` | Resource mgmt | `struct Handle: ~Copyable` | | Opaque types | Return
abstraction | `-> some Protocol` | | KeyPath | Type-safe access | `\Model.property` | | Structs | Value semantics |
`struct Model { }` | | SIMD types | Performance | `SIMD4<Float>` | | `.spaces(n)` | Macro indentation |
`leadingTrivia: .spaces(4)` | | `@inlinable` annotations | Performance optimization | `@inlinable` for core logic,
`@inlinable @inline(__always)` for wrappers |

---
