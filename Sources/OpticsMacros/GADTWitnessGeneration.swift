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

    /// The fully-qualified `MutableBorrowedInduction` witness type, e.g.
    /// `InductiveKeyPath.MutableBorrowedInduction<Root, Value>` — the writable role's witness.
    private var mutableBorrowedWitnessType: String {
        "\(namespace).MutableBorrowedInduction\(familyArgs)"
    }

    /// `true` when the generated `Induction` carries a settable requirement — the writable
    /// `.borrowed` role (Plan 3.1 D6). Drives the mutable-peer emission and source augmentation.
    private var hasMutableWitness: Bool {
        context.requirements.hasMutableRequirements
    }

    // MARK: Peer decls

    /// The witness peer source strings: always the read peers (reused `make*` output), plus the
    /// mutable peers (`InductionMutableVTable`/`MutableBorrowedInduction` + factory) when the
    /// writable role declared a settable requirement (Plan 3.1 D6).
    var witnessPeerDecls: [String] {
        guard hasMutableWitness else {
            return [context.makeVTableDecl(), context.makeBorrowedDecl(), makeBorrowedInductionHelper]
        }
        return [
            context.makeVTableDecl(),
            context.makeBorrowedDecl(),
            context.makeMutableVTableDecl(),
            context.makeMutableBorrowedDecl(),
            makeBorrowedInductionHelper,
        ]
    }

    /// A `static` generic helper building a `BorrowedInduction` from an already-pinned pointer.
    ///
    /// This is the extension role's vtable-init assembly (`makeWithBorrowedWitnessExtension`),
    /// lifted to a `static` generic function over `E: <NS>.Induction & ~Copyable` and binding the
    /// *passed* pointer (the base default has already pinned `self`) rather than pinning `self` here.
    /// It is emitted as a peer into the namespace enum, so the generated case structs call it as
    /// `<NS>._makeBorrowedInduction(Self.self, at:)`.
    ///
    /// `E: ~Copyable` (Plan 3.1 D2): the generated case structs that call this are now `~Copyable`,
    /// so the type parameter must admit them; the default `Copyable` bound would reject them.
    ///
    /// When the writable role declared a settable requirement (Plan 3.1 D6) the same enum also
    /// carries `_makeMutableBorrowedInduction` (see ``mutableFactoryMethod``), so the generated case
    /// structs' mutable primitive can reach it as `<NS>._BorrowedWitnessFactory
    /// ._makeMutableBorrowedInduction(Self.self, at:)`.
    private var makeBorrowedInductionHelper: String {
        let vtableEntries = context.requirements.properties.map { prop in
            "        \(prop.name): { UnsafePointer<E>(OpaquePointer($0)).pointee.\(prop.name) }"
        }.joined(separator: ",\n")
        let vtableInit = vtableEntries.isEmpty ? "" : "\n\(vtableEntries)\n    "
        let familyArgsE = "E.\(familyAssoc.joined(separator: ", E."))"
        let mutableMethod = hasMutableWitness ? "\n\(mutableFactoryMethod(familyArgsE: familyArgsE))" : ""
        return """
        \(access)enum _BorrowedWitnessFactory {
            @_lifetime(borrow ptr)
            \(access)static func _makeBorrowedInduction<E: \(namespace).Induction & ~Copyable>(
                _: E.Type,
                at ptr: UnsafeRawPointer
            ) -> \(namespace).BorrowedInduction<\(familyArgsE)> {
                let vtable = \(namespace).InductionVTable<\(familyArgsE)>(\(vtableInit))
                return \(namespace).BorrowedInduction(_ptr: ptr, _vtable: vtable)
            }\(mutableMethod)
        }
        """
    }

    /// The `_makeMutableBorrowedInduction` static factory method — the writable-role mirror of the
    /// read factory (Plan 3.1 D6), emitted as a member of `_BorrowedWitnessFactory`.
    ///
    /// Binds the *passed* mutable pointer (the `MutableBorrowedWitnessProviding` base default has
    /// already pinned `&self`). The mutable vtable slots follow the reused `makeMutableVTableDecl`
    /// naming (`get<Name>`/`set<Name>` per settable property); the closures round-trip the raw
    /// pointer to a typed `UnsafeMutablePointer<E>`, matching `makeWithMutableBorrowedWitnessExtension`
    /// with `E` substituted for `Self`.
    private func mutableFactoryMethod(familyArgsE: String) -> String {
        let vtableEntries = context.requirements.mutableProperties.flatMap { prop -> [String] in
            let cap = prop.name.first.map { $0.uppercased() + prop.name.dropFirst() } ?? prop.name
            return [
                "            get\(cap): { UnsafeMutablePointer<E>(OpaquePointer($0)).pointee.\(prop.name) }",
                "            set\(cap): { UnsafeMutablePointer<E>(OpaquePointer($0)).pointee.\(prop.name) = $1 }",
            ]
        }.joined(separator: ",\n")
        let vtableInit = vtableEntries.isEmpty ? "" : "\n\(vtableEntries)\n        "
        return """
            @_lifetime(borrow ptr)
            \(access)static func _makeMutableBorrowedInduction<E: \(namespace).Induction & ~Copyable>(
                _: E.Type,
                at ptr: UnsafeMutableRawPointer
            ) -> \(namespace).MutableBorrowedInduction<\(familyArgsE)> {
                let vtable = \(namespace).InductionMutableVTable<\(familyArgsE)>(\(vtableInit))
                return \(namespace).MutableBorrowedInduction(_ptr: ptr, _vtable: vtable)
            }
        """
    }

    // MARK: Source augmentation

    /// Rewrites the generated `Induction` protocol header so it is `~Copyable`, refines
    /// `BorrowedWitnessProviding`, and binds `BorrowedWitness` to the generated `BorrowedInduction`.
    ///
    /// The `~Copyable` suppression (Plan 3.1 D2) is injected here — on the `.borrowed` path only —
    /// so a long inductive chain is never required to be passed by copy; the `.none`/`.copyable`
    /// paths never reach this augmentation and stay byte-for-byte `Copyable`.
    ///
    /// When the writable role declared a settable requirement (Plan 3.1 D6) the header also refines
    /// `MutableBorrowedWitnessProviding` and binds `MutableBorrowedWitness` to the generated
    /// `MutableBorrowedInduction`, so `withMutableBorrowedWitness` reaches the GADT path.
    func augmentInduction(_ inductionSource: String, inheritedClause: String) -> String {
        let oldHeader = ": \(inheritedClause) {"
        let mutableRefinement = hasMutableWitness
            ? ", MutableBorrowedWitnessProviding"
            : ""
        let mutableBinding = hasMutableWitness
            ? ", MutableBorrowedWitness == \(mutableBorrowedWitnessType)"
            : ""
        let newHeader = ": \(inheritedClause), ~Copyable, BorrowedWitnessProviding\(mutableRefinement) "
            + "where BorrowedWitness == \(borrowedWitnessType)\(mutableBinding) {"
        return inductionSource.replacingFirst(oldHeader, with: newHeader)
    }

    /// Stamps `~Copyable` on a generated case-struct header and appends the `_makeBorrowedWitness(_:)`
    /// primitive.
    ///
    /// `~Copyable` (Plan 3.1 D2) is injected as the first conformance-clause token — on the
    /// `.borrowed` path only — so a case value is never required to be passed by copy; the
    /// `.none`/`.copyable` paths never reach this augmentation and stay byte-for-byte `Copyable`.
    /// The struct source ends with a bare closing brace on its own line; the primitive is inserted
    /// just before it. The primitive forwards to the free `_makeBorrowedInduction` helper, binding
    /// the pointer the base default supplies.
    func augmentStruct(_ structSource: String) -> String {
        // The writable-role mutable primitive (Plan 3.1 D6) is `static` — the base default's
        // `withUnsafeMutablePointer(to: &self)` already holds exclusive access to `self`, so an
        // instance primitive would overlap that borrow. It forwards through the passed pointer only.
        let mutablePrimitive = hasMutableWitness ? """

            @_lifetime(borrow ptr)
            \(access)static func _makeMutableBorrowedWitness(
                _ ptr: UnsafeMutableRawPointer
            ) -> \(mutableBorrowedWitnessType) {
                \(namespace)._BorrowedWitnessFactory._makeMutableBorrowedInduction(Self.self, at: ptr)
            }
        """ : ""
        let primitive = """
            @_lifetime(borrow ptr)
            \(access)borrowing func _makeBorrowedWitness(_ ptr: UnsafeRawPointer) -> \(borrowedWitnessType) {
                \(namespace)._BorrowedWitnessFactory._makeBorrowedInduction(Self.self, at: ptr)
            }\(mutablePrimitive)
        """
        // The generated struct source always ends with a bare `}`; splice the primitive in front of
        // that final brace.
        guard structSource.hasSuffix("}") else { return structSource }
        let withoutLast = structSource.dropLast()
        return "\(suppressingCopyableOnHeader(structSource: structSource, body: withoutLast))\(primitive)\n}"
    }

    /// Stamps `~Copyable` on the generated `Visitor` protocol header (`.borrowed` path only).
    ///
    /// The `Visitor` visits `~Copyable` case structs, so it must itself be `~Copyable` (Plan 3.1 D2);
    /// the `.none`/`.copyable` paths never reach this augmentation and keep a `Copyable` `Visitor`.
    /// The generated header is `\(access)protocol Visitor {`; `~Copyable` is inserted as its sole
    /// inheritance-clause entry.
    func augmentVisitor(_ visitorSource: String) -> String {
        visitorSource.replacingFirst("protocol Visitor {", with: "protocol Visitor: ~Copyable {")
    }

    /// Inserts `~Copyable, ` as the first token of a generated case struct's conformance clause.
    ///
    /// The conformance clause is on the struct's first line, which begins `\(access)struct <name>…: `.
    /// A generic-parameter clause may itself contain a `: ` (e.g. `<Tail: NS.Induction>`), so the
    /// conformance colon is located as the first `: ` that follows the struct's generic clause — i.e.
    /// the first `: ` after the first `>` if a generic clause is present, else the first `: ` at all.
    /// The `body` is the source with its trailing `}` already dropped.
    private func suppressingCopyableOnHeader(structSource: String, body: Substring) -> String {
        guard let newlineIndex = structSource.firstIndex(of: "\n") else { return String(body) }
        let header = structSource[..<newlineIndex]
        let searchStart = header.firstIndex(of: ">").map { header.index(after: $0) } ?? header.startIndex
        guard let colonRange = header[searchStart...].firstRange(of: ": ") else {
            return String(body)
        }
        // Offset the colon range into the `body` (a prefix of `structSource`) and splice `~Copyable, `.
        let insertAt = body.index(
            body.startIndex,
            offsetBy: header.distance(from: header.startIndex, to: colonRange.upperBound)
        )
        return body[..<insertAt] + "~Copyable, " + body[insertAt...]
    }
}

// MARK: - GADT copyable-witness assembly

/// Assembles the copyable-witness peers a `@GADT(witness: .copyable)` spec enum generates.
///
/// Unlike the borrowed path, `.copyable` families are `Copyable` and `Sendable`: no raw pointers,
/// no closure vtables, no `~Copyable` suppression. A `CopyableInduction` snapshot struct is emitted
/// with `var match: Match` as the sole stored property (the macro cannot inspect the operations
/// protocol's members — only its name — so opaque requirements are excluded by construction). A
/// `var copyableWitness` property is inlined into each generated case struct, building the snapshot
/// from `self` at the call site (D1 — snapshot struct, no heap, no closures, `Sendable` for free).
///
/// The assembly runs **inside `GADTMacro` (module `OpticsMacros`)** for the same reason as
/// `GADTWitnessAssembly`: cross-module `GADTGeneration` access stays within `OpticsMacros`.
struct CopyableWitnessAssembly {
    let generation: GADTGeneration

    // MARK: Private helpers

    /// The family-assoc argument list spelled with angle brackets, e.g. `<Root, Value>` or `""`.
    private var familyArgs: String {
        generation.familyAssoc.isEmpty ? "" : "<\(generation.familyAssoc.joined(separator: ", "))>"
    }

    /// The fully-qualified `CopyableInduction` type, e.g. `Chain.CopyableInduction<Root, Value>`.
    private var copyableInductionType: String {
        "\(generation.namespace).CopyableInduction\(familyArgs)"
    }

    // MARK: Peer decls

    /// Returns String source text for the `CopyableInduction` snapshot struct peer.
    ///
    /// The struct carries `var match: Match` as its sole stored property. The operations protocol is
    /// known only by name at macro-expansion time, so its requirements are not reflected here; a
    /// `Copyable + Sendable` value snapshot of the discriminant is still sufficient to branch on
    /// `match` across call boundaries without copying the `~Copyable`-capable case struct.
    ///
    /// (Caller converts to `DeclSyntax` via `"\(raw: …)"`)
    var copyableInductionStruct: String {
        let access = generation.access
        let primary = familyArgs
        let matchType = "\(generation.namespace).Match"
        return """
        \(access)struct CopyableInduction\(primary): Copyable, Equatable, Hashable, Sendable {
            \(access)let match: \(matchType)
            \(access)init(match: \(matchType)) {
                self.match = match
            }
        }
        """
    }

    /// Augments a generated case struct's source to inline a `var copyableWitness` property.
    ///
    /// The property returns a `CopyableInduction` snapshot initialised from `self.match`, giving
    /// every case struct a stored-value snapshot it can hand to a `Copyable`-requiring context.
    /// The struct source is expected to end with a bare `}` on its own line; the property is
    /// spliced in just before that final brace, consistent with ``GADTWitnessAssembly/augmentStruct``.
    ///
    /// (Caller passes the raw struct source string; the augmented string is later converted to
    /// `DeclSyntax` via `"\(raw: …)"`)
    func augmentStruct(_ structSource: String) -> String {
        let property = """
            \(generation.access)var copyableWitness: \(copyableInductionType) {
                .init(match: self.match)
            }
        """
        guard structSource.hasSuffix("}") else { return structSource }
        let withoutLast = structSource.dropLast()
        return "\(withoutLast)\(property)\n}"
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
