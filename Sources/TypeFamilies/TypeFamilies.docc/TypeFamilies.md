# ``TypeFamilies``

Foundation protocols for type-level programming, inductive chains, and composable path optics.

@Metadata {
    @DisplayName("TypeFamilies")
    @TitleHeading("Library")
}

## Overview

`TypeFamilies` supplies the minimal protocol vocabulary from which
`InductiveKeyPath` and `KeyPathAlgebra` are built. The five protocols
carry no method bodies or stored state — they are purely *type constraints*
that let the Swift compiler enforce structural invariants at compile time
rather than at runtime.

The protocols form two independent lineages that the `@Inductive` macro
combines into a single coherent abstraction:

- **Type-level programming** — ``DependentTypes`` and ``InductiveTypes``
  encode values and chain structure at the type level.
- **Path optics** — ``OpticTypes``, ``OpticPathTypes``, and ``LensTypes``
  form an inheritance hierarchy that tracks traversal provenance and
  exposes key-path fragments for the algebra operators.

For a detailed conceptual guide, read <doc:TypeFamiliesProtocolStack>.

## Topics

### Type-Level Programming

- ``DependentTypes``
- ``InductiveTypes``

### Path Optics

- ``OpticTypes``
- ``OpticPathTypes``
- ``LensTypes``
- ``PrismTypes``

### Case Paths

- ``CasePathable``
- ``CasePathIterable``
- ``AnyCasePath``
- ``Case``

### Inductive Case Paths

- ``InductiveCasePathElement``

### Guides

- <doc:TypeFamiliesProtocolStack>
