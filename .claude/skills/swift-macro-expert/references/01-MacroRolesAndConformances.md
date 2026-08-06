# Macro Roles and Protocol Conformances

Swift macros are declared with a **role attribute** that specifies where the macro can
appear in source and what it produces. Each role attribute maps to one or more protocol
conformances the implementation type must satisfy in `MyMacroImpl`.

---

## `@freestanding` roles

Freestanding macros appear as `#macroName(...)` expressions or declarations.

### `@freestanding(expression)`

Produces a value at an expression site. The macro declaration must specify a **concrete**
return type — `some Protocol` is prohibited.

```swift
// Declaration (in MyMacro target):
@freestanding(expression)
public macro stringify<T>(_ value: T) -> (T, String) =
    #externalMacro(module: "MyMacroImpl", type: "StringifyMacro")

// Implementation type (in MyMacroImpl target) must conform to:
// ExpressionMacro
```

### `@freestanding(declaration)`

Produces one or more declarations at the top-level or inside a type body.

```swift
// Declaration:
@freestanding(declaration, names: named("makeAddFunction"))
public macro makeAddFunction(_ funcName: String) =
    #externalMacro(module: "MyMacroImpl", type: "MakeAddFunctionMacro")

// Implementation type must conform to:
// DeclarationMacro
```

The `names:` argument is required when the macro emits named declarations. Use:

- `named("literalName")` for a fixed name
- `arbitrary` when the emitted name is computed at expansion time
- `prefixed("_")` when names share a predictable prefix
- `suffixed("Impl")` when names share a predictable suffix

---

## `@attached` roles

Attached macros appear as `@MacroName` attributes on declarations. One macro declaration
can carry multiple role attributes.

### `@attached(accessor)`

Adds accessors (`get`, `set`, `init`, `willSet`, `didSet`) to a stored property.

```swift
@attached(accessor)
public macro Logged() =
    #externalMacro(module: "MyMacroImpl", type: "LoggedMacro")

// Implementation type must conform to:
// AccessorMacro
```

### `@attached(memberAttribute)`

Adds attributes to members of the annotated type or extension.

```swift
@attached(memberAttribute)
public macro AddSendable() =
    #externalMacro(module: "MyMacroImpl", type: "AddSendableMacro")

// Implementation type must conform to:
// MemberAttributeMacro
```

### `@attached(member)`

Adds new member declarations (stored properties, methods, initializers) to the annotated
type or extension.

```swift
@attached(member, names: named("init"))
public macro AutoInit() =
    #externalMacro(module: "MyMacroImpl", type: "AutoInitMacro")

// Implementation type must conform to:
// MemberMacro
```

### `@attached(peer)`

Emits a peer declaration alongside the annotated declaration.

```swift
@attached(peer, names: prefixed("_Async_"))
public macro AddAsync() =
    #externalMacro(module: "MyMacroImpl", type: "AddAsyncMacro")

// Implementation type must conform to:
// PeerMacro
```

### `@attached(extension)`

Emits a new `extension` on the annotated type, optionally with conformances.

```swift
@attached(extension, conformances: Equatable, names: named("=="))
public macro AutoEquatable() =
    #externalMacro(module: "MyMacroImpl", type: "AutoEquatableMacro")

// Implementation type must conform to:
// ExtensionMacro
```

### `@attached(body)`

Replaces or generates the body of the annotated function.

```swift
@attached(body)
public macro Memoized() =
    #externalMacro(module: "MyMacroImpl", type: "MemoizedMacro")

// Implementation type must conform to:
// BodyMacro
```

---

## Combining roles

A single implementation type can conform to multiple macro protocols and the declaration
can carry multiple role attributes:

```swift
@attached(member, names: named("init"))
@attached(extension, conformances: Decodable)
public macro AutoDecodable() =
    #externalMacro(module: "MyMacroImpl", type: "AutoDecodableMacro")

// Implementation type conforms to MemberMacro AND ExtensionMacro
```

---

## Overloading rules

### `@freestanding(expression)` overloads — avoid

Do **not** overload a `@freestanding(expression)` macro name with labeled variants or
with variants that differ only in return type. Swift performs type-directed re-expansion:
the compiler selects the macro overload based on the expected return type at the call
site. When two overloads share a name, disambiguation requires type inference to resolve
before expansion begins, which is fragile and breaks in practice.

**Use distinct names for distinct variants:**

```swift
// CORRECT — distinct names:
@freestanding(expression)
public macro inductive<Root, Value>(...) -> AnyInductiveKeyPath<Root, Value> = ...

@freestanding(expression)
public macro inductiveWritable<Root, Value>(...) -> AnyInductiveCasePath<Root, Value> = ...

// WRONG — named overloads of the same macro name:
// public macro inductive<Root, Value>(writable: ...) -> AnyInductiveCasePath<Root, Value>
```

### `@attached` overloads

Attached macros can safely share a name if they have different role attributes and
different parameter signatures. The role attribute (not type inference) selects the
expansion path, so name-sharing is not ambiguous.

---

## Protocol conformance quick reference

| Role attribute | Required conformance |
|---|---|
| `@freestanding(expression)` | `ExpressionMacro` |
| `@freestanding(declaration)` | `DeclarationMacro` |
| `@attached(accessor)` | `AccessorMacro` |
| `@attached(memberAttribute)` | `MemberAttributeMacro` |
| `@attached(member)` | `MemberMacro` |
| `@attached(peer)` | `PeerMacro` |
| `@attached(extension)` | `ExtensionMacro` |
| `@attached(body)` | `BodyMacro` |

All protocols are from `SwiftSyntaxMacros` (imported in `MyMacroImpl` only).
