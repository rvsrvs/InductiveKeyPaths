import TypeFamilies

// MARK: - Leaf domain operations & value semantics

//
// `@GADT` generates the `Leaf`/`Branch` structs (fields, memberwise init, `match`/`fold`/`accept`)
// and declares their conformance to `Induction` — which refines `CasePathOperations`
// (componentKeyPaths, match, isEqual, preview, review). Those operation witnesses, plus the
// standalone `Sendable`/`Equatable`/`Hashable` value semantics (the protocol itself is not
// `Equatable`, so existentials compare via `isEqual`), are supplied here in the same module. A stored
// `CasePath` is not unconditionally `Sendable`, so `Sendable` is an `@unchecked` promise.

// swiftlint:disable:next no_unchecked_sendable
extension InductiveCasePath.Leaf: @unchecked Sendable {}

extension InductiveCasePath.Leaf: Equatable {
    public static func ==(lhs: Self, rhs: Self) -> Bool {
        lhs.casePath == rhs.casePath && lhs.name == rhs.name
    }
}

extension InductiveCasePath.Leaf: Hashable {
    public func hash(into hasher: inout Hasher) {
        name.hashName(into: &hasher)
    }
}

// The leaf hashes its own `StaticString` name directly (heap-free); the branch composes its name
// hash with the tail's. The tail is only bound to `Induction` (not `Hashable`), so a branch cannot
// hash its tail structurally without the `#if !EMBEDDED_SWIFT` `componentKeyPaths` normal form — see
// the branch's `hash(into:)` below.

public extension InductiveCasePath.Leaf {
    #if !EMBEDDED_SWIFT
        /// The leaf's own component name, cut-eliminating an identity (`\.self`) hop.
        var componentKeyPaths: [String] {
            name == "self" ? [] : [name.nameString]
        }
    #endif

    func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool {
        guard let other = other as? Self else { return false }
        return self == other
    }

    func preview(_ root: Root) -> Value? {
        Case<Value>(casePath)._extract(from: root)
    }

    func review(_ value: Value) -> Root {
        // swiftlint:disable:next force_cast
        Case<Value>(casePath)._embed(value) as! Root
    }
}

// MARK: - Branch domain operations & value semantics

// swiftlint:disable:next no_unchecked_sendable
extension InductiveCasePath.Branch: @unchecked Sendable {}

extension InductiveCasePath.Branch: Equatable {
    public static func ==(lhs: Self, rhs: Self) -> Bool {
        lhs.name == rhs.name && lhs.casePath == rhs.casePath && lhs.tail.isEqual(to: rhs.tail)
    }
}

extension InductiveCasePath.Branch: Hashable {
    public func hash(into hasher: inout Hasher) {
        for keyPath in componentKeyPaths {
            hasher.combine(keyPath)
        }
    }
}

public extension InductiveCasePath.Branch {
    #if !EMBEDDED_SWIFT
        /// This branch's own component name (identity-eliminated) followed by the tail's components.
        var componentKeyPaths: [String] {
            (name == "self" ? [] : [name.nameString]) + tail.componentKeyPaths
        }
    #endif

    func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool {
        guard let other = other as? Self else { return false }
        return self == other
    }

    func preview(_ root: Root) -> Value? {
        guard let next = Case<Next>(casePath)._extract(from: root) else { return nil }
        return tail.preview(next)
    }

    func review(_ value: Value) -> Root {
        let next = tail.review(value)
        // swiftlint:disable:next force_cast
        return Case<Next>(casePath)._embed(next) as! Root
    }
}
