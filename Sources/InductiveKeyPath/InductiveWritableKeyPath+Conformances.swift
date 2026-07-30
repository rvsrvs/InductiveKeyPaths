import TypeFamilies

// MARK: - Leaf domain operations & value semantics

//
// `@GADT` generates the `Leaf`/`Branch` structs (fields, memberwise init, `match`/`fold`/`accept`)
// and declares their conformance to `Induction` — which refines `WritableKeyPathOperations`
// (keyPath, componentKeyPaths, match, get) and `Sendable`/`Hashable`/`Equatable`. The domain
// operations and value-semantics witnesses are supplied here, in the same module, completing those
// conformances. The write-side `set`/`modify` take `inout Root`, so they cannot live on the
// `@BorrowedWitness` operations protocol (a borrowed witness holds an immutable pointer); they are
// concrete methods here, exposed through the `Getter`/`Setter`/`Lens` hierarchy in Phase 2. A stored
// `WritableKeyPath<Root, Value>` is not `Sendable` for arbitrary `Root`/`Value`, so `Sendable` is
// satisfied with an `@unchecked` promise — the structs are immutable value types over `Sendable`
// key paths.

// swiftlint:disable:next no_unchecked_sendable
extension InductiveWritableKeyPath.Leaf: @unchecked Sendable {}
// swiftlint:disable:next no_unchecked_sendable
extension InductiveWritableKeyPath.Branch: @unchecked Sendable {}

public extension InductiveWritableKeyPath.Leaf {
    /// The single-hop writable key path this leaf wraps.
    var keyPath: WritableKeyPath<Root, Value> {
        step
    }

    #if !EMBEDDED_SWIFT
        /// The leaf's own component name, cut-eliminating an identity (`\.self`) hop.
        var componentKeyPaths: [String] {
            name == "self" ? [] : [name.nameString]
        }
    #endif

    /// Reads the focused `Value` out of `root`.
    func get(_ root: Root) -> Value {
        root[keyPath: keyPath]
    }

    /// Writes `value` into `root` along this leaf's writable key path.
    func set(_ root: inout Root, to value: Value) {
        root[keyPath: keyPath] = value
    }

    /// Applies `f` to the focused `Value` in place.
    func modify(_ root: inout Root, _ f: (inout Value) -> Void) {
        f(&root[keyPath: keyPath])
    }

    static func ==(lhs: Self, rhs: Self) -> Bool {
        lhs.step == rhs.step && lhs.name == rhs.name
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(step)
        name.hashName(into: &hasher)
    }
}

// MARK: - Branch domain operations & value semantics

public extension InductiveWritableKeyPath.Branch {
    /// The composed writable key path: this branch's head step appended to its tail's key path.
    /// The composed `WritableKeyPath` is writable iff every hop is writable.
    var keyPath: WritableKeyPath<Root, Value> {
        step.appending(path: tail.keyPath)
    }

    #if !EMBEDDED_SWIFT
        /// This branch's own component name (identity-eliminated) followed by the tail's components.
        var componentKeyPaths: [String] {
            (name == "self" ? [] : [name.nameString]) + tail.componentKeyPaths
        }
    #endif

    /// Reads the focused `Value` out of `root`.
    func get(_ root: Root) -> Value {
        root[keyPath: keyPath]
    }

    /// Writes `value` into `root` along this branch's composed writable key path.
    func set(_ root: inout Root, to value: Value) {
        root[keyPath: keyPath] = value
    }

    /// Applies `f` to the focused `Value` in place.
    func modify(_ root: inout Root, _ f: (inout Value) -> Void) {
        f(&root[keyPath: keyPath])
    }

    static func ==(lhs: Self, rhs: Self) -> Bool {
        lhs.step == rhs.step && lhs.name == rhs.name && lhs.tail == rhs.tail
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(step)
        name.hashName(into: &hasher)
        hasher.combine(tail)
    }
}
