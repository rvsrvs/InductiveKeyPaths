// swiftlint:disable file_length
import MacroTesting
import MacroTestUtils
import OpticsMacros
import Testing

extension BorrowedWitnessExpansionTests {
    /// Verifies that a `get set` property requirement generates both an immutable
    /// vtable + BorrowedP and a mutable vtable + MutableBorrowedP, plus both
    /// `withBorrowedWitness` and `withMutableBorrowedWitness` extension methods.
    @Test
    // swiftlint:disable:next function_body_length
    func borrowedWitness_getSetProperty_generatesMutableBorrowedStruct() {
        assertMacro {
            """
            @BorrowedWitness
            protocol HasMutableValue {
                var value: Int { get set }
            }
            """
        } diagnostics: {
            """
            @BorrowedWitness
            protocol HasMutableValue {
                var value: Int { get set }
                ┬─────────────────────────
                ╰─ ℹ️ @BorrowedWitness: 'value' has a setter — only the getter is represented in BorrowedP; use withMutableBorrowedWitness for mutable access
            }
            """
        } expansion: {
            """
            protocol HasMutableValue {
                var value: Int { get set }
            }

            struct HasMutableValueVTable {
                let value: (UnsafeRawPointer) -> Int
            }

            struct BorrowedHasMutableValue: ~Copyable, ~Escapable {
                private let _ptr: UnsafeRawPointer
                private let _vtable: HasMutableValueVTable

                @_lifetime(borrow _ptr)
                init(_ptr: UnsafeRawPointer, _vtable: HasMutableValueVTable) {
                    self._ptr = _ptr
                    self._vtable = _vtable
                }

                var value: Int {
                    _vtable.value(_ptr)
                }
            }

            struct HasMutableValueMutableVTable {
                let getValue: (UnsafeMutableRawPointer) -> Int
                let setValue: (UnsafeMutableRawPointer, Int) -> Void
            }

            struct MutableBorrowedHasMutableValue: ~Copyable, ~Escapable {
                private let _ptr: UnsafeMutableRawPointer
                private let _vtable: HasMutableValueMutableVTable

                @_lifetime(borrow _ptr)
                init(_ptr: UnsafeMutableRawPointer, _vtable: HasMutableValueMutableVTable) {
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

            extension HasMutableValue {
                func withBorrowedWitness<R>(_ body: (borrowing BorrowedHasMutableValue) -> R) -> R {
                    withUnsafePointer(to: self) { ptr in
                        let vtable = HasMutableValueVTable(
                        value: {
                            UnsafePointer<Self>(OpaquePointer($0)).pointee.value
                        }
                        )
                        let bw = BorrowedHasMutableValue(
                            _ptr: UnsafeRawPointer(ptr),
                            _vtable: vtable
                        )
                        return body(bw)
                    }
                }
            }

            extension HasMutableValue {
                mutating func withMutableBorrowedWitness<R>(_ body: (borrowing MutableBorrowedHasMutableValue) -> R) -> R {
                    withUnsafeMutablePointer(to: &self) { ptr in
                        let vtable = HasMutableValueMutableVTable(
                        getValue: {
                            UnsafeMutablePointer<Self>(OpaquePointer($0)).pointee.value
                        },
                        setValue: {
                            UnsafeMutablePointer<Self>(OpaquePointer($0)).pointee.value = $1
                        }
                        )
                        let mbw = MutableBorrowedHasMutableValue(
                            _ptr: UnsafeMutableRawPointer(ptr),
                            _vtable: vtable
                        )
                        return body(mbw)
                    }
                }
            }
            """
        }
    }

    /// Verifies that an associated-type constraint (`: Hashable`) is propagated
    /// to the generated VTable and BorrowedP generic parameter list.
    @Test
    // swiftlint:disable:next function_body_length
    func borrowedWitness_associatedTypeConstraint_propagatedToGenericParams() {
        assertMacro {
            """
            @BorrowedWitness
            protocol HasHashableKey {
                associatedtype Key: Hashable
                var key: Key { get }
            }
            """
        } expansion: {
            """
            protocol HasHashableKey {
                associatedtype Key: Hashable
                var key: Key { get }
            }

            struct HasHashableKeyVTable<Key: Hashable> {
                let key: (UnsafeRawPointer) -> Key
            }

            struct BorrowedHasHashableKey<Key: Hashable>: ~Copyable, ~Escapable {
                private let _ptr: UnsafeRawPointer
                private let _vtable: HasHashableKeyVTable<Key>

                @_lifetime(borrow _ptr)
                init(_ptr: UnsafeRawPointer, _vtable: HasHashableKeyVTable<Key>) {
                    self._ptr = _ptr
                    self._vtable = _vtable
                }

                var key: Key {
                    _vtable.key(_ptr)
                }
            }

            extension HasHashableKey {
                func withBorrowedWitness<R>(_ body: (borrowing BorrowedHasHashableKey<Key>) -> R) -> R {
                    withUnsafePointer(to: self) { ptr in
                        let vtable = HasHashableKeyVTable<Key>(
                        key: {
                            UnsafePointer<Self>(OpaquePointer($0)).pointee.key
                        }
                        )
                        let bw = BorrowedHasHashableKey(
                            _ptr: UnsafeRawPointer(ptr),
                            _vtable: vtable
                        )
                        return body(bw)
                    }
                }
            }
            """
        }
    }

    /// Verifies that a non-Self `where` clause on the protocol is forwarded to
    /// the generated struct as a `where` constraint.
    @Test
    // swiftlint:disable:next function_body_length
    func borrowedWitness_nonSelfWhereClause_propagatedToStructConstraint() {
        assertMacro {
            """
            @BorrowedWitness
            protocol HasComparableValue where Value: Comparable {
                associatedtype Value
                var value: Value { get }
            }
            """
        } expansion: {
            """
            protocol HasComparableValue where Value: Comparable {
                associatedtype Value
                var value: Value { get }
            }

            struct HasComparableValueVTable<Value> where Value: Comparable {
                let value: (UnsafeRawPointer) -> Value
            }

            struct BorrowedHasComparableValue<Value>: ~Copyable, ~Escapable where Value: Comparable {
                private let _ptr: UnsafeRawPointer
                private let _vtable: HasComparableValueVTable<Value>

                @_lifetime(borrow _ptr)
                init(_ptr: UnsafeRawPointer, _vtable: HasComparableValueVTable<Value>) {
                    self._ptr = _ptr
                    self._vtable = _vtable
                }

                var value: Value {
                    _vtable.value(_ptr)
                }
            }

            extension HasComparableValue {
                func withBorrowedWitness<R>(_ body: (borrowing BorrowedHasComparableValue<Value>) -> R) -> R {
                    withUnsafePointer(to: self) { ptr in
                        let vtable = HasComparableValueVTable<Value>(
                        value: {
                            UnsafePointer<Self>(OpaquePointer($0)).pointee.value
                        }
                        )
                        let bw = BorrowedHasComparableValue(
                            _ptr: UnsafeRawPointer(ptr),
                            _vtable: vtable
                        )
                        return body(bw)
                    }
                }
            }
            """
        }
    }

    /// Verifies that a static var requirement emits a note and is excluded from
    /// the vtable (the generated VTable and BorrowedP have no corresponding slot).
    @Test
    // swiftlint:disable:next function_body_length
    func borrowedWitness_staticVarRequirement_emitsNoteAndExcludes() {
        assertMacro {
            """
            @BorrowedWitness
            protocol HasStaticVar {
                static var shared: Int { get }
            }
            """
        } diagnostics: {
            """
            @BorrowedWitness
            protocol HasStaticVar {
                static var shared: Int { get }
                ┬─────────────────────────────
                ╰─ ℹ️ @BorrowedWitness: 'shared' is static — excluded from vtable; redeclare as an instance computed property or use a separate StaticVTable companion
            }
            """
        } expansion: {
            """
            protocol HasStaticVar {
                static var shared: Int { get }
            }

            struct HasStaticVarVTable {
            }

            struct BorrowedHasStaticVar: ~Copyable, ~Escapable {
                private let _ptr: UnsafeRawPointer
                private let _vtable: HasStaticVarVTable

                @_lifetime(borrow _ptr)
                init(_ptr: UnsafeRawPointer, _vtable: HasStaticVarVTable) {
                    self._ptr = _ptr
                    self._vtable = _vtable
                }
            }

            extension HasStaticVar {
                func withBorrowedWitness<R>(_ body: (borrowing BorrowedHasStaticVar) -> R) -> R {
                    withUnsafePointer(to: self) { ptr in
                        let vtable = HasStaticVarVTable(

                        )
                        let bw = BorrowedHasStaticVar(
                            _ptr: UnsafeRawPointer(ptr),
                            _vtable: vtable
                        )
                        return body(bw)
                    }
                }
            }
            """
        }
    }

    /// Verifies that an `init` requirement emits an error diagnostic.
    @Test
    func borrowedWitness_initRequirement_emitsError() {
        assertMacro {
            """
            @BorrowedWitness
            protocol HasInit {
                init()
            }
            """
        } diagnostics: {
            """
            @BorrowedWitness
            protocol HasInit {
                init()
                ┬─────
                ╰─ 🛑 @BorrowedWitness: 'init(...)' is an initializer requirement and cannot be represented in the vtable — remove @BorrowedWitness or remove the initializer requirement
            }
            """
        }
    }

    /// Verifies that protocol inheritance emits an informational note pointing
    /// callers to apply @BorrowedWitness to the parent separately.
    @Test
    // swiftlint:disable:next function_body_length
    func borrowedWitness_protocolInheritance_emitsInheritanceNote() {
        assertMacro {
            """
            @BorrowedWitness
            protocol Child: Parent {
                var own: Int { get }
            }
            """
        } diagnostics: {
            """
            @BorrowedWitness
            ┬───────────────
            ╰─ ℹ️ @BorrowedWitness: 'Child' inherits from 'Parent' — requirements declared in 'Parent' are not collected; apply @BorrowedWitness to 'Parent' separately or redeclare needed requirements in 'Child'
            protocol Child: Parent {
                var own: Int { get }
            }
            """
        } expansion: {
            """
            protocol Child: Parent {
                var own: Int { get }
            }

            struct ChildVTable {
                let own: (UnsafeRawPointer) -> Int
            }

            struct BorrowedChild: ~Copyable, ~Escapable {
                private let _ptr: UnsafeRawPointer
                private let _vtable: ChildVTable

                @_lifetime(borrow _ptr)
                init(_ptr: UnsafeRawPointer, _vtable: ChildVTable) {
                    self._ptr = _ptr
                    self._vtable = _vtable
                }

                var own: Int {
                    _vtable.own(_ptr)
                }
            }

            extension Child {
                func withBorrowedWitness<R>(_ body: (borrowing BorrowedChild) -> R) -> R {
                    withUnsafePointer(to: self) { ptr in
                        let vtable = ChildVTable(
                        own: {
                            UnsafePointer<Self>(OpaquePointer($0)).pointee.own
                        }
                        )
                        let bw = BorrowedChild(
                            _ptr: UnsafeRawPointer(ptr),
                            _vtable: vtable
                        )
                        return body(bw)
                    }
                }
            }
            """
        }
    }

    // MARK: - b9ca46b coverage — async / inout / mustBeProtocol

    /// An `async` function requirement emits an error — `withBorrowedWitness` is synchronous, so an
    /// async requirement cannot be represented in the vtable (closes b9ca46b).
    @Test
    func borrowedWitness_asyncFunction_emitsError() {
        assertMacro {
            """
            @BorrowedWitness
            protocol HasAsync {
                func load() async -> Int
            }
            """
        } diagnostics: {
            """
            @BorrowedWitness
            protocol HasAsync {
                func load() async -> Int
                ┬───────────────────────
                ╰─ 🛑 @BorrowedWitness: 'load' is async — async requirements cannot be represented in a synchronous vtable; remove @BorrowedWitness or convert the requirement
            }
            """
        }
    }

    /// An `inout`-parameter function requirement emits an error — an `inout` parameter cannot be
    /// carried through a type-erased vtable slot (closes b9ca46b).
    @Test
    func borrowedWitness_inoutParameter_emitsError() {
        assertMacro {
            """
            @BorrowedWitness
            protocol HasInout {
                func mutate(_ value: inout Int)
            }
            """
        } diagnostics: {
            """
            @BorrowedWitness
            protocol HasInout {
                func mutate(_ value: inout Int)
                ┬──────────────────────────────
                ╰─ 🛑 @BorrowedWitness: 'mutate' has inout parameters — inout requirements cannot be represented in the vtable
            }
            """
        }
    }

    /// `@BorrowedWitness` on a non-protocol declaration emits an error — the macro applies only to a
    /// protocol (closes b9ca46b).
    @Test
    func borrowedWitness_nonProtocol_emitsError() {
        assertMacro {
            """
            @BorrowedWitness
            struct NotAProtocol {
                var value: Int
            }
            """
        } diagnostics: {
            """
            @BorrowedWitness
            ┬───────────────
            ├─ 🛑 @BorrowedWitness can only be applied to a protocol
            ╰─ 🛑 @BorrowedWitness can only be applied to a protocol
            struct NotAProtocol {
                var value: Int
            }
            """
        }
    }
}

// swiftlint:enable file_length
