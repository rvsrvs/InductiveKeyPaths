import MacroTesting
import MacroTestUtils
import OpticsMacros
import Testing

// MARK: - GADTMacroExpansionTests

/// Phase 2 (Plan 2.13) contract: `@GADT` generates the full induction scaffolding — the
/// family-bound `Induction` protocol, the `Match` discriminator, the `Visitor` protocol, and one
/// struct per case with `Inductive` slots lifted to constrained generic tails and `match`/`fold`/
/// `accept` wired. These snapshot tests pin the generated output for the single-recursive key-path
/// shape, the multi-recursive `Tree` shape, an all-leaf enum, and access/extra-conformance
/// propagation, alongside the retained error diagnostics.
@Suite(
    "GADTMacro expansion",
    .macros(["GADT": GADTMacro.self], record: RecordingUtilities.recordMode)
)
struct GADTMacroExpansionTests {
    /// The single-recursive key-path shape: `leaf` becomes a leaf struct, `branch` lifts its
    /// `Inductive<Next, Value>` slot to a constrained generic tail (`Value = Tail.Value`).
    @Test
    func gadt_singleRecursiveKeyPathShape_generatesScaffolding() {
        assertMacro {
            """
            @GADT(namespace: InductiveKeyPath.self)
            enum Signature<Root, Next, Value>: KeyPathAccessing {
                case leaf(step: KeyPath<Root, Value>)
                case branch(step: KeyPath<Root, Next>, tail: Inductive<Next, Value>)
            }
            """
        } expansion: {
            """
            enum Signature<Root, Next, Value>: KeyPathAccessing {
                case leaf(step: KeyPath<Root, Value>)
                case branch(step: KeyPath<Root, Next>, tail: Inductive<Next, Value>)
            }

            protocol Induction<Root, Value>: KeyPathAccessing, InductiveElement {
                associatedtype Root
                associatedtype Value

                var match: InductiveKeyPath.Match {
                    get
                }
                func fold<R>(
                    leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R,
                    branch: (Self) -> R
                ) -> R
                func accept<V: InductiveKeyPath.Visitor>(_ visitor: inout V) -> V.Result
                    where V.Root == Root, V.Value == Value
            }

            enum Match: Sendable {
                case leaf
                case branch
            }

            protocol Visitor {
                associatedtype Root
                associatedtype Value
                associatedtype Result
                mutating func visitLeaf(_ leaf: InductiveKeyPath.Leaf<Root, Value>) -> Result
                mutating func visitBranch<Next, Tail: InductiveKeyPath.Induction>(_ branch: InductiveKeyPath.Branch<Root, Next, Tail>) -> Result where Tail.Root == Next, Tail.Value == Value
            }

            struct Leaf<Root, Value>: Induction {
                let step: KeyPath<Root, Value>
                var match: InductiveKeyPath.Match {
                    .leaf
                }
                func fold<R>(
                    leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R,
                    branch: (Self) -> R
                ) -> R {
                    leaf(self)
                }
                func accept<V: InductiveKeyPath.Visitor>(_ visitor: inout V) -> V.Result where V.Root == Root, V.Value == Value {
                    visitor.visitLeaf(self)
                }
            }

            struct Branch<Root, Next, Tail: InductiveKeyPath.Induction>: Induction where Tail.Root == Next {
                typealias Value = Tail.Value
                let step: KeyPath<Root, Next>
                let tail: Tail
                var match: InductiveKeyPath.Match {
                    .branch
                }
                func fold<R>(
                    leaf: (InductiveKeyPath.Leaf<Root, Value>) -> R,
                    branch: (Self) -> R
                ) -> R {
                    branch(self)
                }
                func accept<V: InductiveKeyPath.Visitor>(_ visitor: inout V) -> V.Result where V.Root == Root, V.Value == Value {
                    visitor.visitBranch(self)
                }
            }
            """
        }
    }

    /// The multi-recursive `Tree` shape: `node` has two independent `Inductive<Value>` slots, each
    /// lifted to its own constrained generic tail (`Left`, `Right`) with `.Value == Value`.
    @Test
    func gadt_multiRecursiveTreeShape_generatesScaffolding() {
        assertMacro {
            """
            @GADT(namespace: Tree.self)
            enum Signature<Value>: TreeReducible {
                case leaf(Value)
                case node(left: Inductive<Value>, right: Inductive<Value>)
            }
            """
        } expansion: {
            """
            enum Signature<Value>: TreeReducible {
                case leaf(Value)
                case node(left: Inductive<Value>, right: Inductive<Value>)
            }

            protocol Induction<Value>: TreeReducible, InductiveElement {
                associatedtype Value

                var match: Tree.Match {
                    get
                }
                func fold<R>(
                    leaf: (Tree.Leaf<Value>) -> R,
                    node: (Self) -> R
                ) -> R
                func accept<V: Tree.Visitor>(_ visitor: inout V) -> V.Result
                    where V.Value == Value
            }

            enum Match: Sendable {
                case leaf
                case node
            }

            protocol Visitor {
                associatedtype Value
                associatedtype Result
                mutating func visitLeaf(_ leaf: Tree.Leaf<Value>) -> Result
                mutating func visitNode<Left: Tree.Induction, Right: Tree.Induction>(_ node: Tree.Node<Value, Left, Right>) -> Result where Left.Value == Value, Right.Value == Value
            }

            struct Leaf<Value>: Induction {
                let value: Value
                var match: Tree.Match {
                    .leaf
                }
                func fold<R>(
                    leaf: (Tree.Leaf<Value>) -> R,
                    node: (Self) -> R
                ) -> R {
                    leaf(self)
                }
                func accept<V: Tree.Visitor>(_ visitor: inout V) -> V.Result where V.Value == Value {
                    visitor.visitLeaf(self)
                }
            }

            struct Node<Value, Left: Tree.Induction, Right: Tree.Induction>: Induction where Left.Value == Value, Right.Value == Value {
                let left: Left
                let right: Right
                var match: Tree.Match {
                    .node
                }
                func fold<R>(
                    leaf: (Tree.Leaf<Value>) -> R,
                    node: (Self) -> R
                ) -> R {
                    node(self)
                }
                func accept<V: Tree.Visitor>(_ visitor: inout V) -> V.Result where V.Value == Value {
                    visitor.visitNode(self)
                }
            }
            """
        }
    }

    /// An all-leaf enum (no `Inductive` slot) generates a `Match`/`Visitor`/`Induction` scaffold
    /// with only leaf structs and no lifted tails.
    @Test
    func gadt_allLeafEnum_generatesScaffolding() {
        assertMacro {
            """
            @GADT(namespace: Counter.self)
            enum Signature: CounterProtocol {
                case step(count: Int, label: String)
                case reset
            }
            """
        } expansion: {
            """
            enum Signature: CounterProtocol {
                case step(count: Int, label: String)
                case reset
            }

            protocol Induction: CounterProtocol, InductiveElement {
                var match: Counter.Match {
                    get
                }
                func fold<R>(
                    step: (Counter.Step) -> R,
                    reset: (Counter.Reset) -> R
                ) -> R
                func accept<V: Counter.Visitor>(_ visitor: inout V) -> V.Result
            }

            enum Match: Sendable {
                case step
                case reset
            }

            protocol Visitor {
                associatedtype Result
                mutating func visitStep(_ step: Counter.Step) -> Result
                mutating func visitReset(_ reset: Counter.Reset) -> Result
            }

            struct Step: Induction {
                let count: Int
                let label: String
                var match: Counter.Match {
                    .step
                }
                func fold<R>(
                    step: (Counter.Step) -> R,
                    reset: (Counter.Reset) -> R
                ) -> R {
                    step(self)
                }
                func accept<V: Counter.Visitor>(_ visitor: inout V) -> V.Result {
                    visitor.visitStep(self)
                }
            }

            struct Reset: Induction {
                var match: Counter.Match {
                    .reset
                }
                func fold<R>(
                    step: (Counter.Step) -> R,
                    reset: (Counter.Reset) -> R
                ) -> R {
                    reset(self)
                }
                func accept<V: Counter.Visitor>(_ visitor: inout V) -> V.Result {
                    visitor.visitReset(self)
                }
            }
            """
        }
    }

    /// Access modifier and extra conformances (`@unchecked Sendable`, `Equatable`) propagate from
    /// the spec enum onto each generated struct.
    @Test
    func gadt_propagatesAccessAndExtraConformances() {
        assertMacro {
            """
            @GADT(namespace: NS.self)
            public enum Signature<Value>: @unchecked Sendable, Equatable, DomainProtocol {
                case only(Value)
            }
            """
        } expansion: {
            """
            public enum Signature<Value>: @unchecked Sendable, Equatable, DomainProtocol {
                case only(Value)
            }

            public protocol Induction<Value>: DomainProtocol, InductiveElement {
                associatedtype Value

                var match: NS.Match {
                    get
                }
                func fold<R>(
                    only: (NS.Only<Value>) -> R
                ) -> R
                func accept<V: NS.Visitor>(_ visitor: inout V) -> V.Result
                    where V.Value == Value
            }

            public enum Match: Sendable {
                case only
            }

            public protocol Visitor {
                associatedtype Value
                associatedtype Result
                mutating func visitOnly(_ only: NS.Only<Value>) -> Result
            }

            public struct Only<Value>: @unchecked Sendable, Equatable, Induction {
                public let value: Value
                public var match: NS.Match {
                    .only
                }
                public func fold<R>(
                    only: (NS.Only<Value>) -> R
                ) -> R {
                    only(self)
                }
                public func accept<V: NS.Visitor>(_ visitor: inout V) -> V.Result where V.Value == Value {
                    visitor.visitOnly(self)
                }
            }
            """
        }
    }

    /// @GADT on a non-enum declaration emits an error.
    @Test
    func gadt_notAnEnum_emitsError() {
        assertMacro {
            """
            @GADT(namespace: NS)
            struct NotAnEnum: SomeProtocol {
            }
            """
        } diagnostics: {
            """
            @GADT(namespace: NS)
            ┬───────────────────
            ╰─ 🛑 @GADT can only be applied to an enum
            struct NotAnEnum: SomeProtocol {
            }
            """
        }
    }

    /// @GADT on an enum with no non-system protocol in its inheritance clause emits an error.
    @Test
    func gadt_noTargetProtocol_emitsError() {
        assertMacro {
            """
            @GADT(namespace: NS)
            enum Bare: Hashable {
                case one
            }
            """
        } diagnostics: {
            """
            @GADT(namespace: NS)
            ┬───────────────────
            ╰─ 🛑 @GADT: the enum's inheritance clause must contain at least one non-system protocol
            enum Bare: Hashable {
                case one
            }
            """
        }
    }

    /// @GADT without a `namespace:` argument emits an error — a peer macro cannot read the
    /// enclosing type's name, so the argument is required.
    @Test
    func gadt_missingNamespaceArgument_emitsError() {
        assertMacro {
            """
            @GADT
            enum Signature<Root, Value>: KeyPathAccessing {
                case leaf(KeyPath<Root, Value>)
            }
            """
        } diagnostics: {
            """
            @GADT
            ┬────
            ╰─ 🛑 @GADT requires a 'namespace:' argument naming the enclosing namespace, e.g. @GADT(namespace: InductiveKeyPath.self)
            enum Signature<Root, Value>: KeyPathAccessing {
                case leaf(KeyPath<Root, Value>)
            }
            """
        }
    }

    /// @GADT with an `Inductive` marker in a function-argument (negative) position emits the
    /// strict-positivity error against the offending case-parameter type (D6) and no peers.
    @Test
    func gadt_inductiveInNegativePosition_emitsError() {
        assertMacro {
            """
            @GADT(namespace: NS)
            enum Signature<Value>: DomainProtocol {
                case bad(handler: (Inductive<Value>) -> Void)
            }
            """
        } diagnostics: {
            """
            @GADT(namespace: NS)
            enum Signature<Value>: DomainProtocol {
                case bad(handler: (Inductive<Value>) -> Void)
                                  ┬─────────────────────────
                                  ╰─ 🛑 @GADT: 'Inductive' may not appear in a function-argument (negative) position; inductive positions must be strictly positive.
            }
            """
        }
    }
}
