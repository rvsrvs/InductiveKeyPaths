import InductiveCasePathSyntax
import SwiftSyntax
import SwiftSyntaxMacros

// MARK: - GADT borrowed-witness assembly

/// Assembles the borrowed-witness peers a `@GADT(witness: .borrowed)` spec enum generates, reusing
/// the `@BorrowedWitness` generator (`GenerationContext` + `make*`) on the *generated* `Induction`
/// protocol.
///
/// A peer macro cannot emit an `extension`, so the `withBorrowedWitness` entry point the retired
/// `@BorrowedWitness` extension role used to deliver is instead carried by the hand-written
/// `BorrowedWitnessProviding` base default (Plan 2.14 D1). This assembly therefore emits, as legal
/// peers: the `InductionVTable`/`BorrowedInduction` structs (`make*` output on the generated
/// `Induction`), a free `_makeBorrowedInduction` helper transcribing the vtable-init the extension
/// role used to inline, and augments the generated `Induction`/case-struct source so the protocol
/// refines the base and each struct supplies the `_makeBorrowedWitness(_:)` primitive.
///
/// The assembly runs **inside `GADTMacro` (module `OpticsMacros`)** so the cross-module
/// `GenerationContext`/`make*` calls stay within `OpticsMacros`; `GADTGeneration` (in
/// `InductiveCasePathSyntax`) cannot reach them without inverting the dependency.
struct GADTWitnessAssembly {
    let namespace: String
    let access: String
    let familyAssoc: [String]
    /// The parsed generated `Induction` protocol, used to reuse `make*`.
    let context: BorrowedWitnessMacro.GenerationContext

    /// The family-assoc argument list the witness peers are spelled with, e.g. `<Root, Value>`.
    private var familyArgs: String {
        familyAssoc.isEmpty ? "" : "<\(familyAssoc.joined(separator: ", "))>"
    }

    /// The fully-qualified `BorrowedInduction` witness type, e.g. `InductiveKeyPath.BorrowedInduction<Root, Value>`.
    private var borrowedWitnessType: String {
        "\(namespace).BorrowedInduction\(familyArgs)"
    }

    // MARK: Peer decls

    /// The `InductionVTable` + `BorrowedInduction` peer source strings (reused `make*` output).
    var witnessPeerDecls: [String] {
        [context.makeVTableDecl(), context.makeBorrowedDecl(), makeBorrowedInductionHelper()]
    }

    /// A `static` generic helper building a `BorrowedInduction` from an already-pinned pointer.
    ///
    /// This is the extension role's vtable-init assembly (`makeWithBorrowedWitnessExtension`),
    /// lifted to a `static` generic function over `E: <NS>.Induction` and binding the *passed*
    /// pointer (the base default has already pinned `self`) rather than pinning `self` here. It is
    /// emitted as a peer into the namespace enum, so the generated case structs call it as
    /// `<NS>._makeBorrowedInduction(Self.self, at:)`.
    private func makeBorrowedInductionHelper() -> String {
        let vtableEntries = context.requirements.properties.map { prop in
            "        \(prop.name): { UnsafePointer<E>(OpaquePointer($0)).pointee.\(prop.name) }"
        }.joined(separator: ",\n")
        let vtableInit = vtableEntries.isEmpty ? "" : "\n\(vtableEntries)\n    "
        let familyArgsE = "E.\(familyAssoc.joined(separator: ", E."))"
        return """
        \(access)enum _BorrowedWitnessFactory {
            @_lifetime(borrow ptr)
            \(access)static func _makeBorrowedInduction<E: \(namespace).Induction>(
                _: E.Type,
                at ptr: UnsafeRawPointer
            ) -> \(namespace).BorrowedInduction<\(familyArgsE)> {
                let vtable = \(namespace).InductionVTable<\(familyArgsE)>(\(vtableInit))
                return \(namespace).BorrowedInduction(_ptr: ptr, _vtable: vtable)
            }
        }
        """
    }

    // MARK: Source augmentation

    /// Rewrites the generated `Induction` protocol header so it refines `BorrowedWitnessProviding`
    /// and binds `BorrowedWitness` to the generated `BorrowedInduction`.
    func augmentInduction(_ inductionSource: String, inheritedClause: String) -> String {
        let oldHeader = ": \(inheritedClause) {"
        let newHeader = ": \(inheritedClause), BorrowedWitnessProviding "
            + "where BorrowedWitness == \(borrowedWitnessType) {"
        return inductionSource.replacingFirst(oldHeader, with: newHeader)
    }

    /// Appends the `_makeBorrowedWitness(_:)` primitive to a generated case-struct source.
    ///
    /// The struct source ends with a bare closing brace on its own line; the primitive is inserted
    /// just before it. The primitive forwards to the free `_makeBorrowedInduction` helper, binding
    /// the pointer the base default supplies.
    func augmentStruct(_ structSource: String) -> String {
        let primitive = """
            @_lifetime(borrow ptr)
            \(access)func _makeBorrowedWitness(_ ptr: UnsafeRawPointer) -> \(borrowedWitnessType) {
                \(namespace)._BorrowedWitnessFactory._makeBorrowedInduction(Self.self, at: ptr)
            }
        """
        // The generated struct source always ends with a bare `}`; splice the primitive in front of
        // that final brace.
        guard structSource.hasSuffix("}") else { return structSource }
        let withoutLast = structSource.dropLast()
        return "\(withoutLast)\(primitive)\n}"
    }
}

// MARK: - Foundation-free string helper

private extension String {
    /// Replaces the first occurrence of `target` with `replacement`, or returns `self` unchanged
    /// when `target` is absent. Avoids importing Foundation into the macro target.
    func replacingFirst(_ target: String, with replacement: String) -> String {
        guard let r = firstRange(of: target) else { return self }
        var copy = self
        copy.replaceSubrange(r, with: replacement)
        return copy
    }
}
