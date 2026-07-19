import TypeFamilies

// MARK: - InductiveCasePath namespace

/// Caseless namespace enum for GADT case-path constructors.
///
/// Use `InductiveCasePath.Leaf` and `InductiveCasePath.Branch` to construct
/// typed inductive case paths without heap allocation.
public enum InductiveCasePath {
    // MARK: - Match

    /// Exhaustive discriminator for inductive case paths.
    ///
    /// `match` on any `InductiveCasePathElement` returns one of two cases:
    /// - `.leaf` — the path is a single-hop leaf.
    /// - `.branch` — the path has at least two hops.
    public enum Match: Sendable {
        case leaf
        case branch
    }

    // MARK: - Leaf

    /// A single-hop GADT case-path struct: the leaf constructor of the free Kleisli category.
    ///
    /// `InductiveCasePath.Leaf<Root, Value>` encodes the base case of an inductive case path —
    /// a single enum case projection from `Root` to `Value`. It carries no existential and
    /// allocates no heap storage.
    ///
    /// `@unchecked Sendable` is required because `CasePath` storage is not unconditionally Sendable.
    // swiftlint:disable:next no_unchecked_sendable
    public struct Leaf<Root, Value>: @unchecked Sendable, Equatable, Hashable, InductiveCasePathElement {
        public typealias First = Value

        public let casePath: CasePath<Root, Value>
        public let name: String

        public init(casePath: CasePath<Root, Value>, name: String) {
            self.casePath = casePath
            self.name = name
        }

        public var componentKeyPaths: [String] {
            name == "self" ? [] : [name]
        }

        public func hash(into hasher: inout Hasher) {
            for kp in componentKeyPaths {
                hasher.combine(kp)
            }
        }

        public func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool {
            guard let other = other as? Self else { return false }
            return self == other
        }

        public func preview(_ root: Root) -> Value? {
            Case<Value>(casePath)._extract(from: root)
        }

        public func review(_ value: Value) -> Root {
            // swiftlint:disable:next force_cast
            Case<Value>(casePath)._embed(value) as! Root
        }

        /// Returns `.leaf`, identifying this element as a single-hop leaf constructor.
        public var match: InductiveCasePath.Match {
            .leaf
        }

        /// Catamorphism over this leaf: calls the `leaf` arm with `self`, ignores `branch`.
        public func fold<R>(
            leaf: (InductiveCasePath.Leaf<Root, Value>) -> R,
            branch _: (Self) -> R
        ) -> R {
            leaf(self)
        }

        /// Dispatches to `visitor.visitLeaf(self)` with static dispatch — no heap allocation.
        public func accept<V: InductiveCasePathVisitor>(_ visitor: inout V) -> V.Result
            where V.Root == Root, V.Value == Value
        {
            visitor.visitLeaf(self)
        }
    }

    // MARK: - Branch

    /// A multi-hop GADT case-path struct: the branch constructor of the free Kleisli category.
    ///
    /// `InductiveCasePath.Branch<Root, Next, Tail>` encodes the recursive case of an inductive
    /// case path — a first case-hop from `Root` to `Next`, followed by the remaining path
    /// `Tail` from `Next` to `Value`. No existential is stored; `Tail` is a concrete type
    /// parameter, giving stack-allocation with no heap cost.
    ///
    /// `@unchecked Sendable` is required because `CasePath` storage is not unconditionally Sendable.
    // swiftlint:disable:next no_unchecked_sendable
    public struct Branch<Root, Next, Tail: InductiveCasePathElement>: @unchecked Sendable, Equatable, Hashable, InductiveCasePathElement
        where Tail.Root == Next
    {
        public typealias Value = Tail.Value
        public typealias First = Next

        public let casePath: CasePath<Root, Next>
        public let name: String
        public let tail: Tail

        public init(casePath: CasePath<Root, Next>, name: String, tail: Tail) {
            self.casePath = casePath
            self.name = name
            self.tail = tail
        }

        public var componentKeyPaths: [String] {
            (name == "self" ? [] : [name]) + tail.componentKeyPaths
        }

        public static func ==(lhs: Self, rhs: Self) -> Bool {
            lhs.name == rhs.name && lhs.casePath == rhs.casePath && lhs.tail.isEqual(to: rhs.tail)
        }

        public func hash(into hasher: inout Hasher) {
            for kp in componentKeyPaths {
                hasher.combine(kp)
            }
        }

        public func isEqual(to other: any InductiveCasePathElement<Root, Value>) -> Bool {
            guard let other = other as? Self else { return false }
            return self == other
        }

        public func preview(_ root: Root) -> Value? {
            guard let next = Case<Next>(casePath)._extract(from: root) else { return nil }
            return tail.preview(next)
        }

        public func review(_ value: Value) -> Root {
            let next = tail.review(value)
            // swiftlint:disable:next force_cast
            return Case<Next>(casePath)._embed(next) as! Root
        }

        /// Returns `.branch`, identifying this element as a multi-hop branch constructor.
        public var match: InductiveCasePath.Match {
            .branch
        }

        /// Catamorphism over this branch: calls the `branch` arm with `self`, ignores `leaf`.
        public func fold<R>(
            leaf _: (InductiveCasePath.Leaf<Root, Value>) -> R,
            branch: (Self) -> R
        ) -> R {
            branch(self)
        }

        /// Dispatches to `visitor.visitBranch(self)` with static dispatch — no heap allocation.
        /// The compiler monomorphizes one copy per `(V, Next, Tail)` triple.
        public func accept<V: InductiveCasePathVisitor>(_ visitor: inout V) -> V.Result
            where V.Root == Root, V.Value == Value
        {
            visitor.visitBranch(self)
        }
    }
}
