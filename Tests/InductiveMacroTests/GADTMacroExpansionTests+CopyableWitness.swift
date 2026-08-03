// swiftlint:disable function_body_length
import MacroTesting
import MacroTestUtils
import OpticsMacros
import Testing

// MARK: - GADTMacro copyable-witness expansion (Plan 2026-08-02 Phase 2)

/// Snapshot + diagnostic coverage for `@GADT(witness: .copyable)`.
///
/// Phase 2: `CopyableWitnessAssembly` is fully implemented. Records the generated
/// `CopyableInduction` snapshot struct and `var copyableWitness` property for a minimal
/// single-recursive Chain shape (`leaf` / `branch`) and verifies the `settable:` + `.copyable`
/// warning path.
extension GADTMacroExpansionTests {
    /// `witness: .copyable` generates a `CopyableInduction` snapshot struct peer and inlines
    /// a `var copyableWitness` property into each case struct (Plan 2026-08-02 Phase 2 D1).
    @Test
    func gadt_copyableWitness_singleRecursive_baseline() {
        assertMacro {
            """
            @GADT(namespace: Chain.self, operations: ChainReducible.self, witness: .copyable)
            enum Signature<Root, Value> {
                case leaf(step: Int)
                case branch(head: Int, tail: Inductive<Root, Value>)
            }
            """
        } expansion: {
            """
            enum Signature<Root, Value> {
                case leaf(step: Int)
                case branch(head: Int, tail: Inductive<Root, Value>)
            }

            protocol Induction: ChainReducible, InductiveElement {
                var match: Chain.Match {
                    get
                }
                func fold<R>(
                    leaf: (Chain.Leaf) -> R,
                    branch: (Self) -> R
                ) -> R
                func accept<V: Chain.Visitor>(_ visitor: inout V) -> V.Result
            }

            enum Match: Sendable {
                case leaf
                case branch
            }

            protocol Visitor {
                associatedtype Result
                mutating func visitLeaf(_ leaf: Chain.Leaf) -> Result
                mutating func visitBranch<Root, Value, Tail: Chain.Induction>(_ branch: Chain.Branch<Root, Value, Tail>) -> Result
            }

            struct CopyableInduction: Copyable, Equatable, Hashable, Sendable {
                let match: Chain.Match
                init(match: Chain.Match) {
                    self.match = match
                }
            }

            struct Leaf: Induction {
                let step: Int
                init(step: Int) {
                    self.step = step
                }
                var match: Chain.Match {
                    .leaf
                }
                func fold<R>(
                    leaf: (Chain.Leaf) -> R,
                    branch: (Self) -> R
                ) -> R {
                    leaf(self)
                }
                func accept<V: Chain.Visitor>(_ visitor: inout V) -> V.Result {
                    visitor.visitLeaf(self)
                }
                var copyableWitness: Chain.CopyableInduction {
                    .init(match: self.match)
                }
            }

            struct Branch<Root, Value, Tail: Chain.Induction>: Induction {
                let head: Int
                let tail: Tail
                init(head: Int, tail: Tail) {
                    self.head = head
                    self.tail = tail
                }
                var match: Chain.Match {
                    .branch
                }
                func fold<R>(
                    leaf: (Chain.Leaf) -> R,
                    branch: (Self) -> R
                ) -> R {
                    branch(self)
                }
                func accept<V: Chain.Visitor>(_ visitor: inout V) -> V.Result {
                    visitor.visitBranch(self)
                }
                var copyableWitness: Chain.CopyableInduction {
                    .init(match: self.match)
                }
            }
            """
        }
    }

    /// `witness: .copyable` with `settable: "x"` emits a warning (not an error) and proceeds with
    /// read-only `.copyable` generation — mutable copyable witnesses are not supported (D1).
    @Test
    func gadt_copyableWitness_settable_warning() {
        assertMacro {
            """
            @GADT(namespace: NS.self, witness: .copyable, settable: "x")
            enum Signature<Value> {
                case only(Value)
            }
            """
        } diagnostics: {
            """
            @GADT(namespace: NS.self, witness: .copyable, settable: "x")
            ┬───────────────────────────────────────────────────────────
            ╰─ ⚠️ @GADT(witness: .copyable) does not support mutable witnesses; settable: "x" is ignored. Use witness: .borrowed for writable families.
            enum Signature<Value> {
                case only(Value)
            }
            """
        } expansion: {
            """
            enum Signature<Value> {
                case only(Value)
            }

            protocol Induction<Value>: InductiveElement {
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

            enum Match: Sendable {
                case only
            }

            protocol Visitor {
                associatedtype Value
                associatedtype Result
                mutating func visitOnly(_ only: NS.Only<Value>) -> Result
            }

            struct CopyableInduction<Value>: Copyable, Equatable, Hashable, Sendable {
                let match: NS.Match
                init(match: NS.Match) {
                    self.match = match
                }
            }

            struct Only<Value>: Induction {
                let value: Value
                init(value: Value) {
                    self.value = value
                }
                var match: NS.Match {
                    .only
                }
                func fold<R>(
                    only: (NS.Only<Value>) -> R
                ) -> R {
                    only(self)
                }
                func accept<V: NS.Visitor>(_ visitor: inout V) -> V.Result where V.Value == Value {
                    visitor.visitOnly(self)
                }
                var copyableWitness: NS.CopyableInduction<Value> {
                    .init(match: self.match)
                }
            }
            """
        }
    }
}

// swiftlint:enable function_body_length
