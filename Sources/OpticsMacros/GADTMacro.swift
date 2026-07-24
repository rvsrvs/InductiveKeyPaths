import InductiveCasePathSyntax
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxMacros

// MARK: - GADTDiagnostic

enum GADTDiagnostic: DiagnosticMessage {
    case mustBeAttachedToEnum
    case noTargetProtocol
    case missingNamespaceArgument
    case recurInNegativePosition

    var message: String {
        switch self {
            case .mustBeAttachedToEnum:
                "@GADT can only be applied to an enum"
            case .noTargetProtocol:
                "@GADT: the enum's inheritance clause must contain at least one non-system protocol"
            case .missingNamespaceArgument:
                "@GADT requires a 'namespace:' argument naming the enclosing namespace, e.g. @GADT(namespace: InductiveKeyPath.self)"
            case .recurInNegativePosition:
                "@GADT: 'Inductive' may not appear in a function-argument (negative) position; inductive positions must be strictly positive."
        }
    }

    var diagnosticID: MessageID {
        switch self {
            case .mustBeAttachedToEnum:
                MessageID(domain: "GADTMacro", id: "mustBeAttachedToEnum")
            case .noTargetProtocol:
                MessageID(domain: "GADTMacro", id: "noTargetProtocol")
            case .missingNamespaceArgument:
                MessageID(domain: "GADTMacro", id: "missingNamespaceArgument")
            case .recurInNegativePosition:
                MessageID(domain: "GADTMacro", id: "recurInNegativePosition")
        }
    }

    var severity: DiagnosticSeverity {
        .error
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
    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let enumDecl = declaration.as(EnumDeclSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: GADTDiagnostic.mustBeAttachedToEnum))
            return []
        }
        guard enumDecl.gadtTargetProtocol != nil else {
            context.diagnose(Diagnostic(node: node, message: GADTDiagnostic.noTargetProtocol))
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

        // Generation follows the established codebase pattern (see @BorrowedWitness): assemble
        // source text with the syntax-target string builders, then re-parse into DeclSyntax here.
        let generation = GADTGeneration(namespace: namespace, enumDecl: enumDecl)
        return generation.peerDeclarations.map { "\(raw: $0)" }
    }
}
