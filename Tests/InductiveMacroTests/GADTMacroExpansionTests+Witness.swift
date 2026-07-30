// swiftlint:disable function_body_length file_length
import MacroTesting
import MacroTestUtils
import OpticsMacros
import Testing

// MARK: - GADTMacro witness-mode expansion (Plan 2.14 Phase 2)

/// Snapshot + diagnostic coverage for the `@GADT(witness:)` parameter: the `.borrowed` split
/// generation (reused `InductionVTable`/`BorrowedInduction` peers + `BorrowedWitnessProviding`
/// refinement + per-struct `_makeBorrowedWitness`), for both the linear and multi-recursive shapes,
/// and the reserved `.copyable` `notYetImplemented` diagnostic.
extension GADTMacroExpansionTests {
    /// `witness: .borrowed` additionally emits the reused `InductionVTable`/`BorrowedInduction`
    /// peers and a `_BorrowedWitnessFactory` helper, refines the generated `Induction` on
    /// `BorrowedWitnessProviding` (binding `BorrowedWitness` to `BorrowedInduction`), and gives each
    /// case struct a `_makeBorrowedWitness(_:)` primitive (Plan 2.14 D1).
    @Test
    func gadt_borrowedWitness_generatesWitnessPeers() {
        assertMacro {
            """
            @GADT(namespace: InductiveKeyPath.self, operations: KeyPathAccessing.self, witness: .borrowed)
            enum Signature<Root, Next, Value> {
                case leaf(step: KeyPath<Root, Value>)
                case branch(step: KeyPath<Root, Next>, tail: Inductive<Next, Value>)
            }
            """
        } expansion: {
            """
            enum Signature<Root, Next, Value> {
                case leaf(step: KeyPath<Root, Value>)
                case branch(step: KeyPath<Root, Next>, tail: Inductive<Next, Value>)
            }

            protocol Induction<Root, Value>: KeyPathAccessing, InductiveElement, ~Copyable, BorrowedWitnessProviding where BorrowedWitness == InductiveKeyPath.BorrowedInduction<Root, Value> {
                associatedtype Root
                associatedtype Value

                var match: InductiveKeyPath.Match {
                    get
                }
                func fold<R>(
                    leaf: (borrowing InductiveKeyPath.Leaf<Root, Value>) -> R,
                    branch: (borrowing Self) -> R
                ) -> R
                func accept<V: InductiveKeyPath.Visitor>(_ visitor: inout V) -> V.Result
                    where V.Root == Root, V.Value == Value
            }

            enum Match: Sendable {
                case leaf
                case branch
            }

            protocol Visitor: ~Copyable {
                associatedtype Root
                associatedtype Value
                associatedtype Result
                mutating func visitLeaf(_ leaf: borrowing InductiveKeyPath.Leaf<Root, Value>) -> Result
                mutating func visitBranch<Next, Tail: InductiveKeyPath.Induction & ~Copyable>(_ branch: borrowing InductiveKeyPath.Branch<Root, Next, Tail>) -> Result where Tail.Root == Next, Tail.Value == Value
            }

            struct Leaf<Root, Value>: ~Copyable, Induction {
                let step: KeyPath<Root, Value>
                init(step: KeyPath<Root, Value>) {
                    self.step = step
                }
                var match: InductiveKeyPath.Match {
                    .leaf
                }
                func fold<R>(
                    leaf: (borrowing InductiveKeyPath.Leaf<Root, Value>) -> R,
                    branch: (borrowing Self) -> R
                ) -> R {
                    leaf(self)
                }
                func accept<V: InductiveKeyPath.Visitor>(_ visitor: inout V) -> V.Result where V.Root == Root, V.Value == Value {
                    visitor.visitLeaf(self)
                }
                @_lifetime(borrow ptr)
                borrowing func _makeBorrowedWitness(_ ptr: UnsafeRawPointer) -> InductiveKeyPath.BorrowedInduction<Root, Value> {
                    InductiveKeyPath._BorrowedWitnessFactory._makeBorrowedInduction(Self.self, at: ptr)
                }
            }

            struct Branch<Root, Next, Tail: InductiveKeyPath.Induction & ~Copyable>: ~Copyable, Induction where Tail.Root == Next {
                typealias Value = Tail.Value
                let step: KeyPath<Root, Next>
                let tail: Tail
                init(step: KeyPath<Root, Next>, tail: consuming Tail) {
                    self.step = step
                    self.tail = tail
                }
                var match: InductiveKeyPath.Match {
                    .branch
                }
                func fold<R>(
                    leaf: (borrowing InductiveKeyPath.Leaf<Root, Value>) -> R,
                    branch: (borrowing Self) -> R
                ) -> R {
                    branch(self)
                }
                func accept<V: InductiveKeyPath.Visitor>(_ visitor: inout V) -> V.Result where V.Root == Root, V.Value == Value {
                    visitor.visitBranch(self)
                }
                @_lifetime(borrow ptr)
                borrowing func _makeBorrowedWitness(_ ptr: UnsafeRawPointer) -> InductiveKeyPath.BorrowedInduction<Root, Value> {
                    InductiveKeyPath._BorrowedWitnessFactory._makeBorrowedInduction(Self.self, at: ptr)
                }
            }

            struct InductionVTable<Root, Value> {
                let match: (UnsafeRawPointer) -> InductiveKeyPath.Match
            }

            struct BorrowedInduction<Root, Value>: ~Copyable, ~Escapable {
                private let _ptr: UnsafeRawPointer
                private let _vtable: InductionVTable<Root, Value>

                @_lifetime(borrow _ptr)
                init(_ptr: UnsafeRawPointer, _vtable: InductionVTable<Root, Value>) {
                    self._ptr = _ptr
                    self._vtable = _vtable
                }

                var match: InductiveKeyPath.Match {
                    _vtable.match(_ptr)
                }
            }

            enum _BorrowedWitnessFactory {
                @_lifetime(borrow ptr)
                static func _makeBorrowedInduction<E: InductiveKeyPath.Induction & ~Copyable>(
                    _: E.Type,
                    at ptr: UnsafeRawPointer
                ) -> InductiveKeyPath.BorrowedInduction<E.Root, E.Value> {
                    let vtable = InductiveKeyPath.InductionVTable<E.Root, E.Value>(
                    match: {
                        UnsafePointer<E>(OpaquePointer($0)).pointee.match
                    }
                )
                    return InductiveKeyPath.BorrowedInduction(_ptr: ptr, _vtable: vtable)
                }
            }
            """
        }
    }

    /// The multi-recursive `Tree` shape under `witness: .borrowed` delivers the witness peers on two
    /// independent constrained tails.
    @Test
    func gadt_borrowedWitness_multiRecursiveTreeShape() {
        assertMacro {
            """
            @GADT(namespace: Tree.self, operations: TreeReducible.self, witness: .borrowed)
            enum Signature<Value> {
                case leaf(Value)
                case node(left: Inductive<Value>, right: Inductive<Value>)
            }
            """
        } expansion: {
            """
            enum Signature<Value> {
                case leaf(Value)
                case node(left: Inductive<Value>, right: Inductive<Value>)
            }

            protocol Induction<Value>: TreeReducible, InductiveElement, ~Copyable, BorrowedWitnessProviding where BorrowedWitness == Tree.BorrowedInduction<Value> {
                associatedtype Value

                var match: Tree.Match {
                    get
                }
                func fold<R>(
                    leaf: (borrowing Tree.Leaf<Value>) -> R,
                    node: (borrowing Self) -> R
                ) -> R
                func accept<V: Tree.Visitor>(_ visitor: inout V) -> V.Result
                    where V.Value == Value
            }

            enum Match: Sendable {
                case leaf
                case node
            }

            protocol Visitor: ~Copyable {
                associatedtype Value
                associatedtype Result
                mutating func visitLeaf(_ leaf: borrowing Tree.Leaf<Value>) -> Result
                mutating func visitNode<Left: Tree.Induction & ~Copyable, Right: Tree.Induction & ~Copyable>(_ node: borrowing Tree.Node<Value, Left, Right>) -> Result where Left.Value == Value, Right.Value == Value
            }

            struct Leaf<Value>: ~Copyable, Induction {
                let value: Value
                init(value: Value) {
                    self.value = value
                }
                var match: Tree.Match {
                    .leaf
                }
                func fold<R>(
                    leaf: (borrowing Tree.Leaf<Value>) -> R,
                    node: (borrowing Self) -> R
                ) -> R {
                    leaf(self)
                }
                func accept<V: Tree.Visitor>(_ visitor: inout V) -> V.Result where V.Value == Value {
                    visitor.visitLeaf(self)
                }
                @_lifetime(borrow ptr)
                borrowing func _makeBorrowedWitness(_ ptr: UnsafeRawPointer) -> Tree.BorrowedInduction<Value> {
                    Tree._BorrowedWitnessFactory._makeBorrowedInduction(Self.self, at: ptr)
                }
            }

            struct Node<Value, Left: Tree.Induction & ~Copyable, Right: Tree.Induction & ~Copyable>: ~Copyable, Induction where Left.Value == Value, Right.Value == Value {
                let left: Left
                let right: Right
                init(left: consuming Left, right: consuming Right) {
                    self.left = left
                    self.right = right
                }
                var match: Tree.Match {
                    .node
                }
                func fold<R>(
                    leaf: (borrowing Tree.Leaf<Value>) -> R,
                    node: (borrowing Self) -> R
                ) -> R {
                    node(self)
                }
                func accept<V: Tree.Visitor>(_ visitor: inout V) -> V.Result where V.Value == Value {
                    visitor.visitNode(self)
                }
                @_lifetime(borrow ptr)
                borrowing func _makeBorrowedWitness(_ ptr: UnsafeRawPointer) -> Tree.BorrowedInduction<Value> {
                    Tree._BorrowedWitnessFactory._makeBorrowedInduction(Self.self, at: ptr)
                }
            }

            struct InductionVTable<Value> {
                let match: (UnsafeRawPointer) -> Tree.Match
            }

            struct BorrowedInduction<Value>: ~Copyable, ~Escapable {
                private let _ptr: UnsafeRawPointer
                private let _vtable: InductionVTable<Value>

                @_lifetime(borrow _ptr)
                init(_ptr: UnsafeRawPointer, _vtable: InductionVTable<Value>) {
                    self._ptr = _ptr
                    self._vtable = _vtable
                }

                var match: Tree.Match {
                    _vtable.match(_ptr)
                }
            }

            enum _BorrowedWitnessFactory {
                @_lifetime(borrow ptr)
                static func _makeBorrowedInduction<E: Tree.Induction & ~Copyable>(
                    _: E.Type,
                    at ptr: UnsafeRawPointer
                ) -> Tree.BorrowedInduction<E.Value> {
                    let vtable = Tree.InductionVTable<E.Value>(
                    match: {
                        UnsafePointer<E>(OpaquePointer($0)).pointee.match
                    }
                )
                    return Tree.BorrowedInduction(_ptr: ptr, _vtable: vtable)
                }
            }
            """
        }
    }

    /// `witness: .borrowed` with `settable:` (the writable role, Plan 3.1 D6) additionally inlines a
    /// `var value: Int { get set }` requirement on the generated `Induction`, refines
    /// `MutableBorrowedWitnessProviding` (binding `MutableBorrowedWitness` to `MutableBorrowedInduction`),
    /// emits the `InductionMutableVTable`/`MutableBorrowedInduction` peers and a
    /// `_makeMutableBorrowedInduction` factory, gives each case a `static _makeMutableBorrowedWitness`
    /// primitive, and emits the settable field as a `var`. The case structs stay `~Copyable`.
    @Test
    func gadt_borrowedWitness_settable_generatesMutablePeers() {
        assertMacro {
            """
            @GADT(namespace: WChain.self, operations: WChainAccessing.self, witness: .borrowed, settable: "value")
            enum Signature<Root, Next, Value> {
                case leaf(root: Root, value: Int)
                case branch(head: Root, value: Int, tail: Inductive<Next, Value>)
            }
            """
        } expansion: {
            """
            enum Signature<Root, Next, Value> {
                case leaf(root: Root, value: Int)
                case branch(head: Root, value: Int, tail: Inductive<Next, Value>)
            }

            protocol Induction<Root>: WChainAccessing, InductiveElement, ~Copyable, BorrowedWitnessProviding, MutableBorrowedWitnessProviding where BorrowedWitness == WChain.BorrowedInduction<Root>, MutableBorrowedWitness == WChain.MutableBorrowedInduction<Root> {
                associatedtype Root

                var value: Int {
                    get
                    set
                }
                var match: WChain.Match {
                    get
                }
                func fold<R>(
                    leaf: (borrowing WChain.Leaf<Root>) -> R,
                    branch: (borrowing Self) -> R
                ) -> R
                func accept<V: WChain.Visitor>(_ visitor: inout V) -> V.Result
                    where V.Root == Root
            }

            enum Match: Sendable {
                case leaf
                case branch
            }

            protocol Visitor: ~Copyable {
                associatedtype Root
                associatedtype Result
                mutating func visitLeaf(_ leaf: borrowing WChain.Leaf<Root>) -> Result
                mutating func visitBranch<Next, Value, Tail: WChain.Induction & ~Copyable>(_ branch: borrowing WChain.Branch<Root, Next, Value, Tail>) -> Result where Tail.Root == Next
            }

            struct Leaf<Root>: ~Copyable, Induction {
                let root: Root
                var value: Int
                init(root: Root, value: Int) {
                    self.root = root
                    self.value = value
                }
                var match: WChain.Match {
                    .leaf
                }
                func fold<R>(
                    leaf: (borrowing WChain.Leaf<Root>) -> R,
                    branch: (borrowing Self) -> R
                ) -> R {
                    leaf(self)
                }
                func accept<V: WChain.Visitor>(_ visitor: inout V) -> V.Result where V.Root == Root {
                    visitor.visitLeaf(self)
                }
                @_lifetime(borrow ptr)
                borrowing func _makeBorrowedWitness(_ ptr: UnsafeRawPointer) -> WChain.BorrowedInduction<Root> {
                    WChain._BorrowedWitnessFactory._makeBorrowedInduction(Self.self, at: ptr)
                }
                @_lifetime(borrow ptr)
                static func _makeMutableBorrowedWitness(
                    _ ptr: UnsafeMutableRawPointer
                ) -> WChain.MutableBorrowedInduction<Root> {
                    WChain._BorrowedWitnessFactory._makeMutableBorrowedInduction(Self.self, at: ptr)
                }
            }

            struct Branch<Root, Next, Value, Tail: WChain.Induction & ~Copyable>: ~Copyable, Induction where Tail.Root == Next {
                let head: Root
                var value: Int
                let tail: Tail
                init(head: Root, value: Int, tail: consuming Tail) {
                    self.head = head
                    self.value = value
                    self.tail = tail
                }
                var match: WChain.Match {
                    .branch
                }
                func fold<R>(
                    leaf: (borrowing WChain.Leaf<Root>) -> R,
                    branch: (borrowing Self) -> R
                ) -> R {
                    branch(self)
                }
                func accept<V: WChain.Visitor>(_ visitor: inout V) -> V.Result where V.Root == Root {
                    visitor.visitBranch(self)
                }
                @_lifetime(borrow ptr)
                borrowing func _makeBorrowedWitness(_ ptr: UnsafeRawPointer) -> WChain.BorrowedInduction<Root> {
                    WChain._BorrowedWitnessFactory._makeBorrowedInduction(Self.self, at: ptr)
                }
                @_lifetime(borrow ptr)
                static func _makeMutableBorrowedWitness(
                    _ ptr: UnsafeMutableRawPointer
                ) -> WChain.MutableBorrowedInduction<Root> {
                    WChain._BorrowedWitnessFactory._makeMutableBorrowedInduction(Self.self, at: ptr)
                }
            }

            struct InductionVTable<Root> {
                let value: (UnsafeRawPointer) -> Int
                let match: (UnsafeRawPointer) -> WChain.Match
            }

            struct BorrowedInduction<Root>: ~Copyable, ~Escapable {
                private let _ptr: UnsafeRawPointer
                private let _vtable: InductionVTable<Root>

                @_lifetime(borrow _ptr)
                init(_ptr: UnsafeRawPointer, _vtable: InductionVTable<Root>) {
                    self._ptr = _ptr
                    self._vtable = _vtable
                }

                var value: Int {
                    _vtable.value(_ptr)
                }
                var match: WChain.Match {
                    _vtable.match(_ptr)
                }
            }

            struct InductionMutableVTable<Root> {
                let getValue: (UnsafeMutableRawPointer) -> Int
                let setValue: (UnsafeMutableRawPointer, Int) -> Void
            }

            struct MutableBorrowedInduction<Root>: ~Copyable, ~Escapable {
                private let _ptr: UnsafeMutableRawPointer
                private let _vtable: InductionMutableVTable<Root>

                @_lifetime(borrow _ptr)
                init(_ptr: UnsafeMutableRawPointer, _vtable: InductionMutableVTable<Root>) {
                    self._ptr = _ptr
                    self._vtable = _vtable
                }

                var value: Int {
                    get {
                        _vtable.getValue(_ptr)
                    }
                    nonmutating set {
                        _vtable.setValue(_ptr, newValue)
                    }
                }
            }

            enum _BorrowedWitnessFactory {
                @_lifetime(borrow ptr)
                static func _makeBorrowedInduction<E: WChain.Induction & ~Copyable>(
                    _: E.Type,
                    at ptr: UnsafeRawPointer
                ) -> WChain.BorrowedInduction<E.Root> {
                    let vtable = WChain.InductionVTable<E.Root>(
                    value: {
                        UnsafePointer<E>(OpaquePointer($0)).pointee.value
                    },
                    match: {
                        UnsafePointer<E>(OpaquePointer($0)).pointee.match
                    }
                )
                    return WChain.BorrowedInduction(_ptr: ptr, _vtable: vtable)
                }
                @_lifetime(borrow ptr)
                static func _makeMutableBorrowedInduction<E: WChain.Induction & ~Copyable>(
                    _: E.Type,
                    at ptr: UnsafeMutableRawPointer
                ) -> WChain.MutableBorrowedInduction<E.Root> {
                    let vtable = WChain.InductionMutableVTable<E.Root>(
                        getValue: {
                            UnsafeMutablePointer<E>(OpaquePointer($0)).pointee.value
                        },
                        setValue: {
                            UnsafeMutablePointer<E>(OpaquePointer($0)).pointee.value = $1
                        }
                    )
                    return WChain.MutableBorrowedInduction(_ptr: ptr, _vtable: vtable)
                }
            }
            """
        }
    }

    /// `witness: .copyable` is reserved: it emits a `notYetImplemented` error and no peers (D2).
    @Test
    func gadt_copyableWitness_emitsNotYetImplemented() {
        assertMacro {
            """
            @GADT(namespace: NS.self, witness: .copyable)
            enum Signature<Value>: DomainProtocol {
                case only(Value)
            }
            """
        } diagnostics: {
            """
            @GADT(namespace: NS.self, witness: .copyable)
            ┬────────────────────────────────────────────
            ╰─ 🛑 @GADT(witness: .copyable) is not yet implemented; use witness: .borrowed or omit the argument (witness: .none)
            enum Signature<Value>: DomainProtocol {
                case only(Value)
            }
            """
        }
    }
}

// swiftlint:enable function_body_length file_length
