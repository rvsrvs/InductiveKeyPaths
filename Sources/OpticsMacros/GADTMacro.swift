import InductiveCasePathSyntax
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxMacros

// MARK: - GADTDiagnostic

enum GADTDiagnostic: DiagnosticMessage {
    case mustBeAttachedToEnum
    case missingNamespaceArgument
    case recurInNegativePosition
    case settableIgnoredForCopyable(field: String)
    case settableFieldNotFound(field: String)
    case settableFieldTypeConflict(field: String, types: [String])

    var message: String {
        switch self {
            case .mustBeAttachedToEnum:
                "@GADT can only be applied to an enum"
            case .missingNamespaceArgument:
                "@GADT requires a 'namespace:' argument naming the enclosing namespace, e.g. @GADT(namespace: InductiveKeyPath.self)"
            case .recurInNegativePosition:
                "@GADT: 'Inductive' may not appear in a function-argument (negative) position; inductive positions must be strictly positive."
            case let .settableIgnoredForCopyable(field):
                "@GADT(witness: .copyable) does not support mutable witnesses; settable: \"\(field)\" is ignored. Use witness: .borrowed for writable families."
            case let .settableFieldNotFound(field):
                "@GADT(settable: \"\(field)\") names a field that no case carries as a direct stored value — check the spelling. The writable role emits no mutable peers otherwise."
            case let .settableFieldTypeConflict(field, types):
                "@GADT(settable: \"\(field)\") must have one type across all cases, but the cases carry it as \(types.joined(separator: ", "))."
        }
    }

    var diagnosticID: MessageID {
        switch self {
            case .mustBeAttachedToEnum:
                MessageID(domain: "GADTMacro", id: "mustBeAttachedToEnum")
            case .missingNamespaceArgument:
                MessageID(domain: "GADTMacro", id: "missingNamespaceArgument")
            case .recurInNegativePosition:
                MessageID(domain: "GADTMacro", id: "recurInNegativePosition")
            case .settableIgnoredForCopyable:
                MessageID(domain: "GADTMacro", id: "settableIgnoredForCopyable")
            case .settableFieldNotFound:
                MessageID(domain: "GADTMacro", id: "settableFieldNotFound")
            case .settableFieldTypeConflict:
                MessageID(domain: "GADTMacro", id: "settableFieldTypeConflict")
        }
    }

    var severity: DiagnosticSeverity {
        switch self {
            case .settableIgnoredForCopyable:
                .warning
            default:
                .error
        }
    }
}

// MARK: - GADTMacro

/// Generates the full induction scaffolding from an ADT `Signature` enum.
///
/// From a readable spec enum whose recursive slots are marked with `Inductive`, `@GADT` emits, as
/// peers into the `namespace:` namespace: the family-bound `Induction` protocol (refining the
/// user's domain protocol and `InductiveElement`), the `Match` discriminator, the `Visitor`
/// protocol, and one struct per case with each `Inductive` slot lifted to a constrained generic
/// tail and its `match`/`fold`/`accept` wired.
///
/// The macro also validates the attachment, the required `namespace:` argument, and strict
/// positivity of `Inductive` slots, emitting an error and no peers on any violation.
public struct GADTMacro: PeerMacro {
    // swiftlint:disable:next function_body_length
    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let enumDecl = declaration.as(EnumDeclSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: GADTDiagnostic.mustBeAttachedToEnum))
            return []
        }
        // The `namespace:` argument is a metatype value (`namespace: InductiveKeyPath`); we read
        // the written identifier from the attribute syntax and never evaluate the metatype. A
        // peer macro cannot see the enclosing type's name, so this argument supplies it.
        guard let namespace = node.gadtNamespaceArgument else {
            context.diagnose(Diagnostic(node: node, message: GADTDiagnostic.missingNamespaceArgument))
            return []
        }
        // Strict positivity (D6): an `Inductive` marker in a function-argument position breaks
        // totality. Diagnose each offending case-parameter type against its own source range and
        // emit no peers.
        let offenders = enumDecl.gadtNegativePositionInductiveTypes
        for offender in offenders {
            context.diagnose(Diagnostic(node: offender, message: GADTDiagnostic.recurInNegativePosition))
        }
        guard offenders.isEmpty else { return [] }

        // The optional `operations:` argument names the protocol the generated `Induction` refines
        // (in place of the retired inheritance-clause domain protocol). The bare spec enum carries
        // only its cases; the observable family requirements — and any `@BorrowedWitness` witness —
        // live on this operations protocol, which `Induction` and each case struct inherit.
        let operations = node.gadtOperationsArgument

        // Generation follows the established codebase pattern (see @BorrowedWitness): assemble
        // source text with the syntax-target string builders, then re-parse into DeclSyntax here.
        let generation = GADTGeneration(namespace: namespace, operations: operations, enumDecl: enumDecl)

        switch node.gadtWitnessArgument {
            case .none:
                return generation.peerDeclarations.map { "\(raw: $0)" }
            case .copyable:
                // The `.copyable` mode emits a `CopyableInduction` snapshot struct and a
                // `var copyableWitness` property on each case struct (Plan 2026-08-02 Phase 2).
                // `settable:` is silently ignored with a warning: mutable copyable witnesses are
                // not supported (a closure vtable would be required, defeating Copyable+Sendable).
                if let field = node.gadtSettableArgument {
                    context.diagnose(
                        Diagnostic(
                            node: node,
                            message: GADTDiagnostic.settableIgnoredForCopyable(field: field)
                        )
                    )
                }
                return copyablePeerDeclarations(for: generation)
            case .borrowed:
                // The `.borrowed` path emits `~Copyable` scaffolding (Plan 3.1 D2): rebuild the
                // generation in borrowed-witness mode so tail bounds admit `~Copyable` conformers and
                // `fold`/`accept`/`visit` case parameters borrow. A `settable:` argument selects the
                // writable role (Plan 3.1 D6): the generated `Induction` gains a `var … { get set }`
                // requirement and the assembly emits the mutable witness peers.
                let borrowedGeneration = GADTGeneration(
                    namespace: namespace,
                    operations: operations,
                    enumDecl: enumDecl,
                    borrowedWitness: true,
                    settableField: node.gadtSettableArgument
                )
                // A `settable:` field that names nothing, or names a field with divergent types
                // across cases, must be a hard error — otherwise the writable role silently emits a
                // non-mutable family (bug `82866e2`). `.unset`/`.resolved` proceed normally.
                switch borrowedGeneration.settableResolution {
                    case let .notFound(field):
                        context.diagnose(
                            Diagnostic(node: node, message: GADTDiagnostic.settableFieldNotFound(field: field))
                        )
                        return []
                    case let .typeConflict(field, types):
                        context.diagnose(
                            Diagnostic(
                                node: node,
                                message: GADTDiagnostic.settableFieldTypeConflict(field: field, types: types)
                            )
                        )
                        return []
                    case .unset, .resolved:
                        return borrowedPeerDeclarations(for: borrowedGeneration)
                }
        }
    }

    /// The peer declarations for `witness: .copyable`: the plain scaffolding (unchanged from the
    /// `.none` path — case structs stay `Copyable`), augmented with the `CopyableInduction` snapshot
    /// struct and a `var copyableWitness` property inlined into each case struct (Plan 2026-08-02 D1).
    ///
    /// This path emits no peer-level diagnostics; any `settable:` warning is emitted by the caller
    /// (the expansion function) before this helper is invoked.
    private static func copyablePeerDeclarations(for generation: GADTGeneration) -> [DeclSyntax] {
        let assembly = CopyableWitnessAssembly(generation: generation)
        var decls: [String] = [
            generation.inductionProtocol,
            generation.matchEnum,
            generation.visitorProtocol,
            assembly.copyableInductionStruct,
        ]
        decls.append(contentsOf: generation.cases.map {
            assembly.augmentStruct(generation.structDeclaration(for: $0))
        })
        return decls.map { "\(raw: $0)" }
    }

    /// The peer declarations for `witness: .borrowed`: the plain scaffolding with the `Induction`
    /// protocol and each case struct augmented to carry `BorrowedWitnessProviding`, plus the
    /// reused `InductionVTable`/`BorrowedInduction` witness peers (Plan 2.14 D1).
    ///
    /// This path emits no diagnostics (the generic `fold`/`accept` exclusions are expected — see the
    /// comment below), so it takes neither the attribute node nor the expansion context.
    private static func borrowedPeerDeclarations(for generation: GADTGeneration) -> [DeclSyntax] {
        // Parse the generated `Induction` protocol so the borrowed-witness generator can reuse its
        // `make*` output; this keeps the cross-module GenerationContext/make* calls inside
        // OpticsMacros (GADTGeneration cannot reach them without a dependency cycle).
        let inductionSource = generation.inductionProtocol
        guard let inductionDecl = DeclSyntax("\(raw: inductionSource)").as(ProtocolDeclSyntax.self) else {
            return generation.peerDeclarations.map { "\(raw: $0)" }
        }
        // The GenerationContext is built from the *generated* `Induction` protocol, whose only
        // non-generic requirement is `match`; `fold`/`accept` are generic by construction and are
        // always excluded from the vtable — that exclusion is expected, so (unlike the user-facing
        // `@BorrowedWitness` path) no note is emitted for them. The `@GADT`-driven witness path
        // therefore never surfaces the async/inout/mustBeProtocol witness diagnostics: those apply
        // to a user-written protocol, and here the user writes a spec enum. Re-homing under the
        // `GADTMacro` domain (D3) is realised by keeping witness-generation diagnostics silent on
        // this path (`emitDiagnostics: false`) so no `@BorrowedWitness`-domain message leaks; the
        // async/inout/mustBeProtocol coverage the bug tracks stays on the `@BorrowedWitness` macro
        // itself (see BorrowedWitnessExpansionTests, extended in this phase to close b9ca46b).
        return Self.borrowedPeers(generation: generation, inductionSource: inductionSource, inductionDecl: inductionDecl)
    }

    private static func borrowedPeers(
        generation: GADTGeneration,
        inductionSource: String,
        inductionDecl: ProtocolDeclSyntax
    ) -> [DeclSyntax] {
        let assembly = GADTWitnessAssembly(
            namespace: generation.namespace,
            access: generation.access,
            familyAssoc: generation.familyAssoc,
            context: BorrowedWitnessMacro.GenerationContext(
                from: inductionDecl, emitDiagnostics: false, context: nil, node: nil
            )
        )
        let inheritedClause = generation.domainProtocol.isEmpty
            ? "InductiveElement"
            : "\(generation.domainProtocol), InductiveElement"
        var decls: [String] = [
            assembly.augmentInduction(inductionSource, inheritedClause: inheritedClause),
            generation.matchEnum,
            assembly.augmentVisitor(generation.visitorProtocol),
        ]
        decls.append(contentsOf: generation.cases.map { assembly.augmentStruct(generation.structDeclaration(for: $0)) })
        decls.append(contentsOf: assembly.witnessPeerDecls)
        return decls.map { "\(raw: $0)" }
    }
}
