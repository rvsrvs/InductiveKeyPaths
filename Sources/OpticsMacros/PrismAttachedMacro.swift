import GADTMacroPasses
import InductiveCasePathSyntax
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

// MARK: - PrismAttachedDiagnostic

enum PrismAttachedDiagnostic: DiagnosticMessage {
    case mustBeAttachedToEnum

    var message: String {
        switch self {
            case .mustBeAttachedToEnum:
                "@Prism can only be applied to an enum"
        }
    }

    var diagnosticID: MessageID {
        switch self {
            case .mustBeAttachedToEnum:
                MessageID(domain: "PrismAttachedMacro", id: "mustBeAttachedToEnum")
        }
    }

    var severity: DiagnosticSeverity {
        .error
    }
}

// MARK: - PrismAttachedMacro

public struct PrismAttachedMacro: ExtensionMacro, MemberMacro {
    // MARK: ExtensionMacro — Layer 1: CasePathable conformance

    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo _: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        // P1 — attachment validation
        let validationPass = PrismAttachmentValidationPass()
        let validationInput = PrismAttachmentValidationInput(attribute: node, declaration: declaration)
        let validationOutput: PrismAttachmentValidationOutput
        do {
            validationOutput = try validationPass.run(validationInput)
        } catch {
            context.diagnose(Diagnostic(node: node, message: PrismAttachedDiagnostic.mustBeAttachedToEnum))
            return []
        }

        // P2 — case collection (never throws in practice; the typed-throws signature is
        // a protocol requirement; errors are fatal/unexpected, so re-throw is acceptable here)
        let casePass = PrismCaseCollectionPass()
        let caseOutput: PrismCaseCollectionOutput
        do {
            caseOutput = try casePass.run(PrismCaseCollectionInput(enumDecl: validationOutput.enumDecl))
        } catch {
            context.diagnose(Diagnostic(node: node, message: PrismPassError(error)))
            return []
        }

        // P3 — CasePathable extension emission
        let extPass = PrismCasePathableExtensionEmissionPass()
        let extInput = PrismCasePathableExtensionEmissionInput(
            cases: caseOutput.cases,
            extendedType: TypeSyntax(type.trimmed)
        )
        let extOutput: PrismCasePathableExtensionEmissionOutput
        do {
            extOutput = try extPass.run(extInput)
        } catch {
            context.diagnose(Diagnostic(node: node, message: PrismPassError(error)))
            return []
        }

        return [extOutput.extensionDecl]
    }

    // MARK: MemberMacro — Layer 2: {CaseName}Hop enums + {CaseName}Path structs + _{CaseName}Prism witnesses

    // swiftlint:disable:next function_body_length
    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo _: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        // P1 — attachment validation
        let validationPass = PrismAttachmentValidationPass()
        let validationInput = PrismAttachmentValidationInput(attribute: node, declaration: declaration)
        let validationOutput: PrismAttachmentValidationOutput
        do {
            validationOutput = try validationPass.run(validationInput)
        } catch {
            context.diagnose(Diagnostic(node: node, message: PrismAttachedDiagnostic.mustBeAttachedToEnum))
            return []
        }

        let typeName = validationOutput.enumDecl.name.text

        // P2 — case collection
        let casePass = PrismCaseCollectionPass()
        let caseOutput: PrismCaseCollectionOutput
        do {
            caseOutput = try casePass.run(PrismCaseCollectionInput(enumDecl: validationOutput.enumDecl))
        } catch {
            context.diagnose(Diagnostic(node: node, message: PrismPassError(error)))
            return []
        }

        // P4, P5, P6 — emit hop enums, path structs, and PrismExtract witnesses per case
        let hopPass = PrismHopEnumEmissionPass()
        let pathPass = PrismCasePathStructEmissionPass()
        let witnessPass = PrismExtractWitnessEmissionPass()

        var result: [DeclSyntax] = []
        for c in caseOutput.cases {
            // P4 — zero-byte hop token enum: `public enum {CaseName}Hop {}`
            let hopOutput: PrismHopEnumEmissionOutput
            do {
                hopOutput = try hopPass.run(PrismHopEnumEmissionInput(caseInfo: c))
            } catch {
                context.diagnose(Diagnostic(node: node, message: PrismPassError(error)))
                return []
            }
            result.append(DeclSyntax(hopOutput.hopDecl))

            // P5 — DependentTypes-conforming path struct: `public struct {CaseName}Path: DependentTypes`
            let pathOutput: PrismCasePathStructEmissionOutput
            do {
                pathOutput = try pathPass.run(PrismCasePathStructEmissionInput(caseInfo: c, typeName: typeName))
            } catch {
                context.diagnose(Diagnostic(node: node, message: PrismPassError(error)))
                return []
            }
            result.append(DeclSyntax(pathOutput.structDecl))

            // P6 — PrismExtract static witness: `public enum _{CaseName}Prism: PrismExtract { ... }`
            let witnessOutput: PrismExtractWitnessEmissionOutput
            do {
                witnessOutput = try witnessPass.run(PrismExtractWitnessEmissionInput(caseInfo: c, typeName: typeName))
            } catch {
                context.diagnose(Diagnostic(node: node, message: PrismPassError(error)))
                return []
            }
            result.append(DeclSyntax(witnessOutput.witnessDecl))
        }
        return result
    }
}

// MARK: - PrismPassError

/// Wraps a `GADTPassError` as a `DiagnosticMessage` for pass errors that do not
/// have a dedicated `PrismAttachedDiagnostic` case.
private struct PrismPassError: DiagnosticMessage {
    let error: GADTPassError

    init(_ error: GADTPassError) {
        self.error = error
    }

    var message: String {
        error.description
    }

    var diagnosticID: MessageID {
        MessageID(domain: "PrismAttachedMacro", id: "passError")
    }

    var severity: DiagnosticSeverity {
        .error
    }
}
