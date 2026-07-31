import MacroTesting
import MacroTestUtils
import OpticsMacros
import Testing

@Suite(
    "BorrowedWitnessMacro expansion",
    .macros(["BorrowedWitness": BorrowedWitnessMacro.self], record: RecordingUtilities.recordMode)
)
struct BorrowedWitnessExpansionTests {
    /// Verifies that @BorrowedWitness generates the vtable struct, borrowed witness struct,
    /// and withBorrowedWitness extension for a protocol with two associated types and
    /// three non-generic property requirements (keyPath, componentKeyPaths, match).
    /// Generic requirements (fold, accept) are excluded and a note is emitted for each.
    /// The protocol is internal — generated declarations carry no explicit access modifier.
    @Test
    // swiftlint:disable:next function_body_length
    func borrowedWitness_generatesVTableBorrowedAndExtension() {
        assertMacro {
            """
            @BorrowedWitness
            protocol SampleElement<Root, Value> {
                associatedtype Root
                associatedtype Value
                var keyPath: Int { get }
                var name: String { get }
                func fold<R>(leaf: () -> R) -> R
            }
            """
        } diagnostics: {
            """
            @BorrowedWitness
            protocol SampleElement<Root, Value> {
                associatedtype Root
                associatedtype Value
                var keyPath: Int { get }
                var name: String { get }
                func fold<R>(leaf: () -> R) -> R
                ┬───────────────────────────────
                ╰─ ℹ️ @BorrowedWitness: 'fold' is generic — excluded from vtable (use fold/accept directly)
            }
            """
        } expansion: {
            """
            protocol SampleElement<Root, Value> {
                associatedtype Root
                associatedtype Value
                var keyPath: Int { get }
                var name: String { get }
                func fold<R>(leaf: () -> R) -> R
            }

            struct SampleElementVTable<Root, Value> {
                let keyPath: (UnsafeRawPointer) -> Int
                let name: (UnsafeRawPointer) -> String
            }

            struct BorrowedSampleElement<Root, Value>: ~Copyable, ~Escapable {
                private let _ptr: UnsafeRawPointer
                private let _vtable: SampleElementVTable<Root, Value>

                @_lifetime(borrow _ptr)
                init(_ptr: UnsafeRawPointer, _vtable: SampleElementVTable<Root, Value>) {
                    self._ptr = _ptr
                    self._vtable = _vtable
                }

                var keyPath: Int {
                    _vtable.keyPath(_ptr)
                }
                var name: String {
                    _vtable.name(_ptr)
                }
            }

            extension SampleElement {
                func withBorrowedWitness<R>(_ body: (borrowing BorrowedSampleElement<Root, Value>) -> R) -> R {
                    withUnsafePointer(to: self) { ptr in
                        let vtable = SampleElementVTable<Root, Value>(
                        keyPath: {
                            UnsafePointer<Self>(OpaquePointer($0)).pointee.keyPath
                        },
                        name: {
                            UnsafePointer<Self>(OpaquePointer($0)).pointee.name
                        }
                        )
                        let bw = BorrowedSampleElement(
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

    /// Verifies that a non-generic function requirement is included in the vtable and
    /// generates a forwarding method with the correct parameter labels.
    @Test
    // swiftlint:disable:next function_body_length
    func borrowedWitness_nonGenericFunction_includedInVTable() {
        assertMacro {
            """
            @BorrowedWitness
            protocol HasFunction {
                func isEqual(to other: Int) -> Bool
            }
            """
        } diagnostics: {
            """
            @BorrowedWitness
            protocol HasFunction {
                func isEqual(to other: Int) -> Bool
                ┬──────────────────────────────────
                ╰─ ℹ️ @BorrowedWitness: 'isEqual' is a non-generic function — included in vtable
            }
            """
        } expansion: {
            """
            protocol HasFunction {
                func isEqual(to other: Int) -> Bool
            }

            struct HasFunctionVTable {
                let isEqual: (UnsafeRawPointer, Int) -> Bool
            }

            struct BorrowedHasFunction: ~Copyable, ~Escapable {
                private let _ptr: UnsafeRawPointer
                private let _vtable: HasFunctionVTable

                @_lifetime(borrow _ptr)
                init(_ptr: UnsafeRawPointer, _vtable: HasFunctionVTable) {
                    self._ptr = _ptr
                    self._vtable = _vtable
                }

                func isEqual(to other: Int) -> Bool {
                    _vtable.isEqual(_ptr, other)
                }
            }

            extension HasFunction {
                func withBorrowedWitness<R>(_ body: (borrowing BorrowedHasFunction) -> R) -> R {
                    withUnsafePointer(to: self) { ptr in
                        let vtable = HasFunctionVTable(
                        isEqual: { ptr, other in
                            UnsafePointer<Self>(OpaquePointer(ptr)).pointee.isEqual(to: other)
                        }
                        )
                        let bw = BorrowedHasFunction(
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

    /// Verifies that a `throws` function requirement generates a slot typed
    /// `(UnsafeRawPointer) throws -> Int` and a `try`-prefixed forwarding method.
    @Test
    // swiftlint:disable:next function_body_length
    func borrowedWitness_throwsFunction_includedInVTable() {
        assertMacro {
            """
            @BorrowedWitness
            protocol CanThrow {
                func risky() throws -> Int
            }
            """
        } diagnostics: {
            """
            @BorrowedWitness
            protocol CanThrow {
                func risky() throws -> Int
                ┬─────────────────────────
                ╰─ ℹ️ @BorrowedWitness: 'risky' is a non-generic function — included in vtable
            }
            """
        } expansion: {
            """
            protocol CanThrow {
                func risky() throws -> Int
            }

            struct CanThrowVTable {
                let risky: (UnsafeRawPointer) throws -> Int
            }

            struct BorrowedCanThrow: ~Copyable, ~Escapable {
                private let _ptr: UnsafeRawPointer
                private let _vtable: CanThrowVTable

                @_lifetime(borrow _ptr)
                init(_ptr: UnsafeRawPointer, _vtable: CanThrowVTable) {
                    self._ptr = _ptr
                    self._vtable = _vtable
                }

                func risky() throws -> Int {
                    try _vtable.risky(_ptr)
                }
            }

            extension CanThrow {
                func withBorrowedWitness<R>(_ body: (borrowing BorrowedCanThrow) -> R) -> R {
                    withUnsafePointer(to: self) { ptr in
                        let vtable = CanThrowVTable(
                        risky: { ptr in
                            try UnsafePointer<Self>(OpaquePointer(ptr)).pointee.risky()
                        }
                        )
                        let bw = BorrowedCanThrow(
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

    /// Verifies that @BorrowedWitness propagates the protocol's access level to all
    /// generated declarations. A public protocol produces public struct, public init,
    /// public var, and public func withBorrowedWitness.
    @Test
    // swiftlint:disable:next function_body_length
    func borrowedWitness_publicProtocol_propagatesPublicAccessLevel() {
        assertMacro {
            """
            @BorrowedWitness
            public protocol PublicElement<Root, Value> {
                associatedtype Root
                associatedtype Value
                var name: String { get }
            }
            """
        } expansion: {
            """
            public protocol PublicElement<Root, Value> {
                associatedtype Root
                associatedtype Value
                var name: String { get }
            }

            public struct PublicElementVTable<Root, Value> {
                public let name: (UnsafeRawPointer) -> String
            }

            public struct BorrowedPublicElement<Root, Value>: ~Copyable, ~Escapable {
                private let _ptr: UnsafeRawPointer
                private let _vtable: PublicElementVTable<Root, Value>

                @_lifetime(borrow _ptr)
                public init(_ptr: UnsafeRawPointer, _vtable: PublicElementVTable<Root, Value>) {
                    self._ptr = _ptr
                    self._vtable = _vtable
                }

                public var name: String {
                    _vtable.name(_ptr)
                }
            }

            extension PublicElement {
                public func withBorrowedWitness<R>(_ body: (borrowing BorrowedPublicElement<Root, Value>) -> R) -> R {
                    withUnsafePointer(to: self) { ptr in
                        let vtable = PublicElementVTable<Root, Value>(
                        name: {
                            UnsafePointer<Self>(OpaquePointer($0)).pointee.name
                        }
                        )
                        let bw = BorrowedPublicElement(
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

    /// Default-unset expansion: `#if false` members absent; `#if !EMBEDDED_SWIFT` members present.
    @Test
    // swiftlint:disable:next function_body_length
    func borrowedWitness_ifConfig_defaultUnset_filtersInactiveArms() {
        assertMacro {
            """
            @BorrowedWitness
            protocol GatedMembers {
            #if false
                var hidden: Int { get }
            #endif
            #if !EMBEDDED_SWIFT
                var componentKeyPaths: [String] { get }
            #endif
                var name: String { get }
            }
            """
        } expansion: {
            """
            protocol GatedMembers {
            #if false
                var hidden: Int { get }
            #endif
            #if !EMBEDDED_SWIFT
                var componentKeyPaths: [String] { get }
            #endif
                var name: String { get }
            }

            struct GatedMembersVTable {
                let componentKeyPaths: (UnsafeRawPointer) -> [String]
                let name: (UnsafeRawPointer) -> String
            }

            struct BorrowedGatedMembers: ~Copyable, ~Escapable {
                private let _ptr: UnsafeRawPointer
                private let _vtable: GatedMembersVTable

                @_lifetime(borrow _ptr)
                init(_ptr: UnsafeRawPointer, _vtable: GatedMembersVTable) {
                    self._ptr = _ptr
                    self._vtable = _vtable
                }

                var componentKeyPaths: [String] {
                    _vtable.componentKeyPaths(_ptr)
                }
                var name: String {
                    _vtable.name(_ptr)
                }
            }

            extension GatedMembers {
                func withBorrowedWitness<R>(_ body: (borrowing BorrowedGatedMembers) -> R) -> R {
                    withUnsafePointer(to: self) { ptr in
                        let vtable = GatedMembersVTable(
                        componentKeyPaths: {
                            UnsafePointer<Self>(OpaquePointer($0)).pointee.componentKeyPaths
                        },
                        name: {
                            UnsafePointer<Self>(OpaquePointer($0)).pointee.name
                        }
                        )
                        let bw = BorrowedGatedMembers(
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
}
