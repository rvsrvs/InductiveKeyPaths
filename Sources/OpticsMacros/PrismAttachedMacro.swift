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
        guard let enumDecl = validatedEnum(node: node, declaration: declaration, context: context) else {
            return []
        }
        guard let cases = Self.prismCases(enumDecl: enumDecl, node: node, context: context) else {
            return []
        }
        return Self.casePathableExtensions(cases: cases, type: type, node: node, context: context)
    }

    private static func validatedEnum(
        node: AttributeSyntax,
        declaration: some DeclGroupSyntax,
        context: some MacroExpansionContext
    ) -> EnumDeclSyntax? {
        do {
            return try PrismAttachmentValidationPass()
                .run(PrismAttachmentValidationInput(attribute: node, declaration: declaration))
                .enumDecl
        } catch {
            context.diagnose(Diagnostic(node: node, message: PrismAttachedDiagnostic.mustBeAttachedToEnum))
            return nil
        }
    }

    private static func prismCases(
        enumDecl: EnumDeclSyntax,
        node: AttributeSyntax,
        context: some MacroExpansionContext
    ) -> [CaseInfo]? {
        do throws(GADTPassError) {
            return try PrismCaseCollectionPass().run(PrismCaseCollectionInput(enumDecl: enumDecl)).cases
        } catch {
            context.diagnose(Diagnostic(node: node, message: PrismPassError(error)))
            return nil
        }
    }

    private static func casePathableExtensions(
        cases: [CaseInfo],
        type: some TypeSyntaxProtocol,
        node: AttributeSyntax,
        context: some MacroExpansionContext
    ) -> [ExtensionDeclSyntax] {
        do throws(GADTPassError) {
            let extInput = PrismCasePathableExtensionEmissionInput(
                cases: cases,
                extendedType: TypeSyntax(type.trimmed)
            )
            return try [PrismCasePathableExtensionEmissionPass().run(extInput).extensionDecl]
        } catch {
            context.diagnose(Diagnostic(node: node, message: PrismPassError(error)))
            return []
        }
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
