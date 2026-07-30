import TypeFamilies

// MARK: - Leaf domain operations & value semantics

//
// `@GADT` generates the `Leaf`/`Branch` structs (fields, memberwise init, `match`/`fold`/`accept`)
// and declares their conformance to `Induction` — which refines `KeyPathOperations` (keyPath,
// componentKeyPaths) and `Sendable`/`Hashable`/`Equatable`. The domain operations and value-semantics
// witnesses are supplied here, in the same module, completing those conformances. A stored
// `KeyPath<Root, Value>` is not `Sendable` for arbitrary `Root`/`Value`, so `Sendable` is satisfied
// with an `@unchecked` promise — the structs are immutable value types over `Sendable` key paths.

// swiftlint:disable:next no_unchecked_sendable
extension InductiveKeyPath.Leaf: @unchecked Sendable {}
// swiftlint:disable:next no_unchecked_sendable
extension InductiveKeyPath.Branch: @unchecked Sendable {}

public extension InductiveKeyPath.Leaf {
    /// The single-hop key path this leaf wraps.
    var keyPath: KeyPath<Root, Value> {
        step
    }

    #if !EMBEDDED_SWIFT
        /// The leaf's own component name, cut-eliminating an identity (`\.self`) hop.
        var componentKeyPaths: [String] {
            name == "self" ? [] : [name.nameString]
        }
    #endif

    /// Reads the focused `Value` out of `root` (the ``Getter`` requirement).
    func get(_ root: Root) -> Value {
        root[keyPath: keyPath]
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

public extension InductiveKeyPath.Branch {
    /// The composed key path: this branch's head step appended to its tail's key path.
    var keyPath: KeyPath<Root, Value> {
        step.appending(path: tail.keyPath)
    }

    #if !EMBEDDED_SWIFT
        /// This branch's own component name (identity-eliminated) followed by the tail's components.
        var componentKeyPaths: [String] {
            (name == "self" ? [] : [name.nameString]) + tail.componentKeyPaths
        }
    #endif

    /// Reads the focused `Value` out of `root` (the ``Getter`` requirement).
    func get(_ root: Root) -> Value {
        root[keyPath: keyPath]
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
