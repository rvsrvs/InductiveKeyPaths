# ``TypeFamilies``

Foundation protocols for type-level programming, inductive chains, and composable path algebra.

@Metadata {
    @DisplayName("TypeFamilies")
    @TitleHeading("Library")
}

## Overview

`TypeFamilies` supplies the foundation protocol vocabulary from which
`InductiveKeyPath` and `KeyPathAlgebra` are built. The protocols
carry no method bodies or stored state — they are purely *type constraints*
that let the Swift compiler enforce structural invariants at compile time
rather than at runtime.

``DependentTypes`` and ``InductiveTypes`` encode values and chain structure
at the type level. The `@Lens` and `@Prism` attached macros promote GADT
values to `DependentTypes`-conforming named types.

For a detailed conceptual guide, read <doc:TypeFamiliesProtocolStack>.

## Topics

### Type-Level Programming

- ``DependentTypes``
- ``InductiveTypes``

### Case Paths

- ``CasePathable``
- ``CasePathIterable``
- ``AnyCasePath``
- ``Case``

### Inductive Case Paths

- ``InductiveCasePathElement``

### Guides

- <doc:TypeFamiliesProtocolStack>
