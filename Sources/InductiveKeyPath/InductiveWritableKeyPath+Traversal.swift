// MARK: - Traversal conformances for InductiveWritableKeyPath (Phase 3)

//
// Every lens is a traversal with exactly one focus. `Traversal` requires `forEach`, `setAll`, and
// `over` — the implementations delegate to the composed lens operations (`get`, `set`, `modify`)
// that `InductiveWritableKeyPath.Leaf`/`Branch` already implement as concrete methods, rather than
// recursing through `tail`. This avoids conditional conformances (046f4a5 limitation) while keeping
// the implementations correct for any path depth.
//
// `setAll` on a lens requires exactly one value — a cardinality mismatch is a caller precondition
// violation (D5). A `precondition` is placed unconditionally (not `#if DEBUG`) because a lens has
// a statically-known cardinality of 1 and mismatching it is always a programming error.

extension InductiveWritableKeyPath.Leaf: Traversal {
    /// Visits the single `Value` focus by passing `get(root)` to `body`.
    public func forEach(_ root: Root, _ body: (Value) -> Void) {
        body(get(root))
    }

    /// Replaces the single `Value` focus with `values[0]`.
    ///
    /// Precondition: `values.count == 1` — a lens has exactly one focus.
    public func setAll(_ root: inout Root, _ values: [Value]) {
        precondition(values.count == 1, "setAll on a Lens requires exactly one value")
        set(&root, to: values[0])
    }

    /// Applies `f` to the single `Value` focus in place.
    public func over(_ root: inout Root, _ f: (inout Value) -> Void) {
        modify(&root, f)
    }
}

extension InductiveWritableKeyPath.Branch: Traversal {
    /// Visits the single `Value` focus by passing `get(root)` to `body`.
    public func forEach(_ root: Root, _ body: (Value) -> Void) {
        body(get(root))
    }

    /// Replaces the single `Value` focus with `values[0]`.
    ///
    /// Precondition: `values.count == 1` — a lens has exactly one focus.
    public func setAll(_ root: inout Root, _ values: [Value]) {
        precondition(values.count == 1, "setAll on a Lens requires exactly one value")
        set(&root, to: values[0])
    }

    /// Applies `f` to the single `Value` focus in place.
    public func over(_ root: inout Root, _ f: (inout Value) -> Void) {
        modify(&root, f)
    }
}
