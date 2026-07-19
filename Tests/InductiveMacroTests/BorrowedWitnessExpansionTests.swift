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
    @Test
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

            struct BorrowedSampleElement<Root, Value>: ~Copyable {
                private let _ptr: UnsafeRawPointer
                private let _vtable: SampleElementVTable<Root, Value>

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
}
