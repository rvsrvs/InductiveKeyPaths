import InductiveCasePathSyntax
import SwiftSyntax

// MARK: - Code generation

extension BorrowedWitnessMacro.GenerationContext {
    private func cap(_ s: String) -> String {
        guard let first = s.first else { return s }
        return first.uppercased() + s.dropFirst()
    }

    // MARK: Immutable VTable

    func makeVTableDecl() -> String {
        var entries: [String] = []
        for p in requirements.properties {
            entries.append("    \(access)let \(p.name): (UnsafeRawPointer) -> \(p.returnType)")
        }
        for f in requirements.functions {
            entries.append("    \(access)let \(f.name): \(f.vtableSlotType)")
        }
        for s in requirements.subscripts {
            let extra = s.params.isEmpty ? "" : ", " + s.params.map(\.type).joined(separator: ", ")
            entries.append("    \(access)let \(s.slotName): (UnsafeRawPointer\(extra)) -> \(s.returnType)")
        }
        let body = entries.isEmpty ? "" : "\n" + entries.joined(separator: "\n") + "\n"
        return "\(access)struct \(protoName)VTable\(genericParamDecls)\(structWhereSuffix) {\(body)}"
    }

    // MARK: BorrowedP

    func makeBorrowedDecl() -> String {
        let members = borrowedMemberLines.isEmpty ? "" : "\n" + borrowedMemberLines.joined(separator: "\n") + "\n"
        return """
        \(access)struct Borrowed\(protoName)\(genericParamDecls): ~Copyable, ~Escapable\(structWhereSuffix) {
            private let _ptr: UnsafeRawPointer
            private let _vtable: \(protoName)VTable\(genericParamUsage)

            @_lifetime(borrow _ptr)
            \(access)init(_ptr: UnsafeRawPointer, _vtable: \(protoName)VTable\(genericParamUsage)) {
                self._ptr = _ptr
                self._vtable = _vtable
            }
        \(members)}
        """
    }

    private var borrowedMemberLines: [String] {
        var lines: [String] = []
        for p in requirements.properties {
            lines.append("    \(access)var \(p.name): \(p.returnType) { _vtable.\(p.name)(_ptr) }")
        }
        for f in requirements.functions {
            lines.append("    \(access)\(f.forwardingMethodDecl)")
        }
        for s in requirements.subscripts {
            let paramDecls = s.params.map(\.forwardingParamDecl).joined(separator: ", ")
            let extra = s.params.isEmpty ? "" : ", " + s.params.map(\.internalName).joined(separator: ", ")
            lines.append(
                "    \(access)subscript(\(paramDecls)) -> \(s.returnType) { _vtable.\(s.slotName)(_ptr\(extra)) }"
            )
        }
        return lines
    }

    // MARK: withBorrowedWitness extension

    func makeWithBorrowedWitnessExtension() -> String {
        let vtableInit = immutableVTableEntries.joined(separator: ",\n")
        return """
        extension \(protoName) {
            \(access)func withBorrowedWitness<R>(_ body: (borrowing Borrowed\(protoName)\(genericParamUsage)) -> R) -> R {
                withUnsafePointer(to: self) { ptr in
                    let vtable = \(protoName)VTable\(genericParamUsage)(
        \(vtableInit)
                    )
                    let bw = Borrowed\(protoName)(
                        _ptr: UnsafeRawPointer(ptr),
                        _vtable: vtable
                    )
                    return body(bw)
                }
            }
        }
        """
    }

    private var immutableVTableEntries: [String] {
        var vtableEntries: [String] = []
        for p in requirements.properties {
            vtableEntries.append("            \(p.name): { UnsafePointer<Self>(OpaquePointer($0)).pointee.\(p.name) }")
        }
        for f in requirements.functions {
            vtableEntries.append("            \(f.name): \(f.vtableClosureBody)")
        }
        for s in requirements.subscripts {
            vtableEntries.append("            \(s.slotName): \(s.getterClosureBody)")
        }
        return vtableEntries
    }

    // MARK: Mutable VTable

    func makeMutableVTableDecl() -> String {
        var entries: [String] = []
        for p in requirements.mutableProperties {
            entries.append("    \(access)let get\(cap(p.name)): (UnsafeMutableRawPointer) -> \(p.returnType)")
            entries.append("    \(access)let set\(cap(p.name)): (UnsafeMutableRawPointer, \(p.returnType)) -> Void")
        }
        for s in requirements.mutableSubscripts {
            let extra = s.params.isEmpty ? "" : ", " + s.params.map(\.type).joined(separator: ", ")
            entries.append("    \(access)let \(s.slotName)_get: (UnsafeMutableRawPointer\(extra)) -> \(s.returnType)")
            entries.append(
                "    \(access)let \(s.slotName)_set: (UnsafeMutableRawPointer\(extra), \(s.returnType)) -> Void"
            )
        }
        let body = entries.isEmpty ? "" : "\n" + entries.joined(separator: "\n") + "\n"
        return "\(access)struct \(protoName)MutableVTable\(genericParamDecls)\(structWhereSuffix) {\(body)}"
    }

    // MARK: MutableBorrowedP

    func makeMutableBorrowedDecl() -> String {
        let members = mutableBorrowedMemberLines.isEmpty
            ? ""
            : "\n" + mutableBorrowedMemberLines.joined(separator: "\n") + "\n"
        return """
        \(access)struct MutableBorrowed\(protoName)\(genericParamDecls): ~Copyable, ~Escapable\(structWhereSuffix) {
            private let _ptr: UnsafeMutableRawPointer
            private let _vtable: \(protoName)MutableVTable\(genericParamUsage)

            @_lifetime(borrow _ptr)
            \(access)init(_ptr: UnsafeMutableRawPointer, _vtable: \(protoName)MutableVTable\(genericParamUsage)) {
                self._ptr = _ptr
                self._vtable = _vtable
            }
        \(members)}
        """
    }

    private var mutableBorrowedMemberLines: [String] {
        var lines: [String] = []
        for p in requirements.mutableProperties {
            // `nonmutating set`: the setter mutates through the `let` `_ptr`, not the witness's own
            // storage, so it is callable on a `borrowing` witness — the shape
            // `withMutableBorrowedWitness` hands to its closure (SE-0519 `MutableRef` semantics).
            lines.append("""
                \(access)var \(p.name): \(p.returnType) {
                    get { _vtable.get\(cap(p.name))(_ptr) }
                    nonmutating set { _vtable.set\(cap(p.name))(_ptr, newValue) }
                }
            """)
        }
        for s in requirements.mutableSubscripts {
            let paramDecls = s.params.map(\.forwardingParamDecl).joined(separator: ", ")
            let extra = s.params.isEmpty ? "" : ", " + s.params.map(\.internalName).joined(separator: ", ")
            lines.append("""
                \(access)subscript(\(paramDecls)) -> \(s.returnType) {
                    get { _vtable.\(s.slotName)_get(_ptr\(extra)) }
                    nonmutating set { _vtable.\(s.slotName)_set(_ptr\(extra), newValue) }
                }
            """)
        }
        return lines
    }

    // MARK: withMutableBorrowedWitness extension

    func makeWithMutableBorrowedWitnessExtension() -> String {
        let vtableInit = mutableVTableEntries.joined(separator: ",\n")
        return """
        extension \(protoName) {
            \(access)mutating func withMutableBorrowedWitness<R>(_ body: (borrowing MutableBorrowed\(protoName)\(
                genericParamUsage
            )) -> R) -> R {
                withUnsafeMutablePointer(to: &self) { ptr in
                    let vtable = \(protoName)MutableVTable\(genericParamUsage)(
        \(vtableInit)
                    )
                    let mbw = MutableBorrowed\(protoName)(
                        _ptr: UnsafeMutableRawPointer(ptr),
                        _vtable: vtable
                    )
                    return body(mbw)
                }
            }
        }
        """
    }

    private var mutableVTableEntries: [String] {
        var vtableEntries: [String] = []
        for p in requirements.mutableProperties {
            vtableEntries.append(
                "            get\(cap(p.name)): { UnsafeMutablePointer<Self>(OpaquePointer($0)).pointee.\(p.name) }"
            )
            vtableEntries.append(
                "            set\(cap(p.name)): { UnsafeMutablePointer<Self>(OpaquePointer($0)).pointee.\(p.name) = $1 }"
            )
        }
        for s in requirements.mutableSubscripts {
            vtableEntries.append("            \(s.slotName)_get: \(s.mutableGetterClosureBody)")
            vtableEntries.append("            \(s.slotName)_set: \(s.mutableSetterClosureBody)")
        }
        return vtableEntries
    }
}
