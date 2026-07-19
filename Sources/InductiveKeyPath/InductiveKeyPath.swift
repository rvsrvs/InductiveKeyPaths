import TypeFamilies

// MARK: - InductiveKeyPath namespace

/// Caseless namespace enum for GADT key-path constructors.
///
/// Use `InductiveKeyPath.Leaf` and `InductiveKeyPath.Branch` to construct
/// typed inductive key paths without heap allocation.
public enum InductiveKeyPath {
    // MARK: - Match

    /// Exhaustive discriminator for inductive key paths.
    ///
    /// `match` on any `InductiveKeyPathElement` returns one of two cases:
    /// - `.leaf` — the path is a single-hop leaf.
    /// - `.branch` — the path has at least two hops.
    public enum Match: Sendable {
        case leaf
        case branch
    }

    // MARK: - Leaf

    /// A single-hop GADT key-path struct: the leaf constructor of the free category over `KeyPath`.
    ///
    /// `InductiveKeyPath.Leaf<Root, Value>` encodes the base case of an inductive key path —
    /// a single property access from `Root` to `Value`. It carries no existential and
    /// allocates no heap storage.
    ///
    /// `typealias First = Value` marks this as a leaf: there is no intermediate step.
    // swiftlint:disable:next no_unchecked_sendable
    public struct Leaf<Root, Value>: @unchecked Sendable, InductiveKeyPathElement {
        public typealias First = Value
        public let step: KeyPath<Root, Value>
        public let name: String

        public init(step: KeyPath<Root, Value>, name: String) {
            self.step = step
            self.name = name
        }

        public var keyPath: KeyPath<Root, Value> {
            step
        }

        public var componentKeyPaths: [String] {
            name == "self" ? [] : [name]
        }

        /// Returns `.leaf`, identifying this element as a single-hop leaf constructor.
        public var match: InductiveKeyPath.Match {
            .leaf
        }

        /// Catamorphism over this leaf: calls the `leaf` arm with `self`, ignores `branch`.
        public func fold<R>(
            leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R,
            branch _: (Self) -> R
        ) -> R {
            leaf(self)
        }

        /// Dispatches to `visitor.visitLeaf(self)` with static dispatch — no heap allocation.
        public func accept<V: InductiveKeyPathVisitor>(_ visitor: inout V) -> V.Result
            where V.Root == Root, V.Value == Value
        {
            visitor.visitLeaf(self)
        }
    }

    // MARK: - Branch

    /// A multi-hop GADT key-path struct: the branch constructor of the free category over `KeyPath`.
    ///
    /// `InductiveKeyPath.Branch<Root, Next, Tail>` encodes the recursive case of an inductive
    /// key path — a first property access from `Root` to `Next`, followed by the remaining path
    /// `Tail` from `Next` to `Value`. No existential is stored; `Tail` is a concrete type
    /// parameter, so the full path is stack-allocated.
    ///
    /// `typealias First = Next` distinguishes a branch from a leaf: the first step leads to
    /// an intermediate type, not directly to `Value`.
    // swiftlint:disable:next no_unchecked_sendable
    public struct Branch<Root, Next, Tail: InductiveKeyPathElement>: @unchecked Sendable, InductiveKeyPathElement
        where Tail.Root == Next
    {
        public typealias Value = Tail.Value
        public typealias First = Next
        public let step: KeyPath<Root, Next>
        public let name: String
        public let tail: Tail

        public init(step: KeyPath<Root, Next>, name: String, tail: Tail) {
            self.step = step
            self.name = name
            self.tail = tail
        }

        public var keyPath: KeyPath<Root, Tail.Value> {
            step.appending(path: tail.keyPath)
        }

        public var componentKeyPaths: [String] {
            (name == "self" ? [] : [name]) + tail.componentKeyPaths
        }

        /// Returns `.branch`, identifying this element as a multi-hop branch constructor.
        public var match: InductiveKeyPath.Match {
            .branch
        }

        /// Catamorphism over this branch: calls the `branch` arm with `self`, ignores `leaf`.
        public func fold<R>(
            leaf _: (InductiveKeyPath.Leaf<Root, Value>) -> R,
            branch: (Self) -> R
        ) -> R {
            branch(self)
        }

        /// Dispatches to `visitor.visitBranch(self)` with static dispatch — no heap allocation.
        /// The compiler monomorphizes one copy per `(V, Next, Tail)` triple.
        public func accept<V: InductiveKeyPathVisitor>(_ visitor: inout V) -> V.Result
            where V.Root == Root, V.Value == Value
        {
            visitor.visitBranch(self)
        }
    }
}
