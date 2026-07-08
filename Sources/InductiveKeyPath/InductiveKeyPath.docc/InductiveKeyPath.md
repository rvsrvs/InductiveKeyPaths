# ``InductiveKeyPath``

Type-safe key paths that preserve every intermediate type in the traversal chain.

@Metadata {
    @DisplayName("InductiveKeyPath")
    @TitleHeading("Library")
}

## Overview

Swift's `KeyPath<Root, Value>` discards all intermediate types in a multi-hop
path, recording only the root and final value. `InductiveKeyPath` solves that
erasure: each composed path is an `InductiveKeyPath<Root, Next, Value>` value
that carries the first intermediate type (`Next`) structurally, with further
hops stored as a typed `child`.

The `#inductive` macro constructs these values from key path literals:

```swift
let path = #inductive(\GrandParent.parent1.base1.i)
// InductiveKeyPath<GrandParent, Parent1, Int>
```

The `#keypath` macro declares named bindings:

```swift
#keypath("toInt", \GrandParent.parent1.base1.i)
// let toInt: InductiveKeyPath<GrandParent, Parent1, Int>
```

Because every intermediate type is preserved in the generic signature, you can
write generic functions that constrain on `Next`, enabling path-indexed
collections, observer registries, and structural path comparisons — all without
runtime type erasure.

## Topics

### Protocol

- ``InductiveKeyPathElement``

### Path Type

- ``InductiveKeyPath``

### Access Modifier

- ``KeyPathAccess``

### Macros

- ``inductive(_:)``
- ``keypath(_:_:)``
- ``keypath(_:_:access:)``

### Foundation

- <doc:TypeFamilies>
- <doc:TypeFamilies/TypeFamiliesProtocolStack>
