import InductiveCasePathSyntax
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxMacros

// MARK: - BorrowedWitnessDiagnostic

enum BorrowedWitnessDiagnostic: DiagnosticMessage {
    case mustBeAttachedToProtocol
    case genericRequirementSkipped(String)
    case staticRequirementSkipped(String)
    case initRequirementError
    case inheritanceNote(proto: String, parent: String)
    case nonGenericFunctionIncluded(String)
    case asyncFunctionError(String)
    case inoutParameterError(String)
    case subscriptIncluded(String)
    case getSetPropertyNote(String)
    case untranslatableSelfConstraint(String)

    var message: String {
        switch self {
            case .mustBeAttachedToProtocol:
                "@BorrowedWitness can only be applied to a protocol"
            case let .genericRequirementSkipped(name):
                "@BorrowedWitness: '\(name)' is generic — excluded from vtable (use fold/accept directly)"
            case let .staticRequirementSkipped(name):
                "@BorrowedWitness: '\(name)' is static — excluded from vtable; redeclare as an instance computed property or use a separate StaticVTable companion"
            case .initRequirementError:
                "@BorrowedWitness: 'init(...)' is an initializer requirement and cannot be represented in the vtable — remove @BorrowedWitness or remove the initializer requirement"
            case let .inheritanceNote(proto, parent):
                "@BorrowedWitness: '\(proto)' inherits from '\(parent)' — requirements declared in '\(parent)' are not collected; apply @BorrowedWitness to '\(parent)' separately or redeclare needed requirements in '\(proto)'"
            case let .nonGenericFunctionIncluded(name):
                "@BorrowedWitness: '\(name)' is a non-generic function — included in vtable"
            case let .asyncFunctionError(name):
                "@BorrowedWitness: '\(name)' is async — async requirements cannot be represented in a synchronous vtable; remove @BorrowedWitness or convert the requirement"
            case let .inoutParameterError(name):
                "@BorrowedWitness: '\(name)' has inout parameters — inout requirements cannot be represented in the vtable"
            case let .subscriptIncluded(label):
                "@BorrowedWitness: 'subscript(\(label):)' — included in vtable"
            case let .getSetPropertyNote(name):
                "@BorrowedWitness: '\(name)' has a setter — only the getter is represented in BorrowedP; use withMutableBorrowedWitness for mutable access"
            case let .untranslatableSelfConstraint(req):
                "@BorrowedWitness: where clause '\(req)' is Self-based and cannot be translated to a struct constraint — omitted from generated types"
        }
    }

    var diagnosticID: MessageID {
        switch self {
            case .mustBeAttachedToProtocol:
                MessageID(domain: "BorrowedWitnessMacro", id: "mustBeAttachedToProtocol")
            case let .genericRequirementSkipped(name):
                MessageID(domain: "BorrowedWitnessMacro", id: "genericRequirementSkipped.\(name)")
            case let .staticRequirementSkipped(name):
                MessageID(domain: "BorrowedWitnessMacro", id: "staticRequirementSkipped.\(name)")
            case .initRequirementError:
                MessageID(domain: "BorrowedWitnessMacro", id: "initRequirementError")
            case let .inheritanceNote(proto, parent):
                MessageID(domain: "BorrowedWitnessMacro", id: "inheritanceNote.\(proto).\(parent)")
            case let .nonGenericFunctionIncluded(name):
                MessageID(domain: "BorrowedWitnessMacro", id: "nonGenericFunctionIncluded.\(name)")
            case let .asyncFunctionError(name):
                MessageID(domain: "BorrowedWitnessMacro", id: "asyncFunctionError.\(name)")
            case let .inoutParameterError(name):
                MessageID(domain: "BorrowedWitnessMacro", id: "inoutParameterError.\(name)")
            case let .subscriptIncluded(label):
                MessageID(domain: "BorrowedWitnessMacro", id: "subscriptIncluded.\(label)")
            case let .getSetPropertyNote(name):
                MessageID(domain: "BorrowedWitnessMacro", id: "getSetPropertyNote.\(name)")
            case let .untranslatableSelfConstraint(req):
                MessageID(domain: "BorrowedWitnessMacro", id: "untranslatableSelfConstraint.\(req)")
        }
    }

    var severity: DiagnosticSeverity {
        switch self {
            case .mustBeAttachedToProtocol, .initRequirementError, .asyncFunctionError, .inoutParameterError:
                .error
            case .genericRequirementSkipped, .staticRequirementSkipped, .inheritanceNote,
                 .nonGenericFunctionIncluded, .subscriptIncluded, .getSetPropertyNote,
                 .untranslatableSelfConstraint:
                .note
        }
    }
}

// MARK: - BorrowedWitnessMacro

/// Generates borrowed-existential infrastructure for a protocol.
///
/// For a protocol `P` with associated types and requirements, `@BorrowedWitness` generates:
/// - `PVTable<...>` — vtable of closure slots for non-generic requirements
/// - `BorrowedP<...>: ~Copyable, ~Escapable` — a ~Escapable borrowed witness struct
/// - `extension P { func withBorrowedWitness<R>(...) -> R }` — scoped read-only entry point
/// - `PMutableVTable<...>` + `MutableBorrowedP<...>` — mutable peer (when get set properties exist)
/// - `extension P { mutating func withMutableBorrowedWitness<R>(...) -> R }` — mutable entry point
///
/// `UnsafeRawPointer` in vtable entries is an approved exception — see Plan 2.9 Global Constraints.
/// `OpaquePointer` round-trips in mutable vtable closures are an approved exception — same scope.
/// SE-0519 `MutableRef`/`Ref` (confirmed available in Swift 6.4) cannot be used in vtable slot
/// signatures: type-erased `UnsafeRawPointer` slots have no path to a `~Escapable` typed reference.
/// `MutableBorrowedP: ~Escapable` provides the equivalent lifetime safety via the compiler's own
/// lifetime checker — the witness is structurally prevented from outliving its creation scope.
public struct BorrowedWitnessMacro: PeerMacro, ExtensionMacro {
    // MARK: PeerMacro

    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let proto = declaration.as(ProtocolDeclSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: BorrowedWitnessDiagnostic.mustBeAttachedToProtocol))
            return []
        }
        let ctx = GenCtx(from: proto, emitDiagnostics: true, context: context, node: node)
        var decls: [DeclSyntax] = [
            "\(raw: ctx.makeVTableDecl())",
            "\(raw: ctx.makeBorrowedDecl())",
        ]
        if ctx.requirements.hasMutableRequirements {
            decls.append("\(raw: ctx.makeMutableVTableDecl())")
            decls.append("\(raw: ctx.makeMutableBorrowedDecl())")
        }
        return decls
    }

    // MARK: ExtensionMacro

    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf _: some TypeSyntaxProtocol,
        conformingTo _: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard let proto = declaration.as(ProtocolDeclSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: BorrowedWitnessDiagnostic.mustBeAttachedToProtocol))
            return []
        }
        let ctx = GenCtx(from: proto, emitDiagnostics: false, context: nil, node: nil)

        var extensions: [ExtensionDeclSyntax] = []
        let extSrc: DeclSyntax = "\(raw: ctx.makeWithBorrowedWitnessExtension())"
        if let e = extSrc.as(ExtensionDeclSyntax.self) {
            extensions.append(e)
        }

        if ctx.requirements.hasMutableRequirements {
            let mutableSrc: DeclSyntax = "\(raw: ctx.makeWithMutableBorrowedWitnessExtension())"
            if let e = mutableSrc.as(ExtensionDeclSyntax.self) {
                extensions.append(e)
            }
        }
        return extensions
    }
}

// MARK: - Generation context

extension BorrowedWitnessMacro {
    typealias GenCtx = GenerationContext

    struct GenerationContext {
        let protoName: String
        let access: String
        let assocTypes: [AssociatedTypeInfo]
        let requirements: CollectedRequirements
        let whereInfo: WhereClauseInfo

        var genericParamDecls: String {
            assocTypes.isEmpty ? "" : "<\(assocTypes.map(\.paramDecl).joined(separator: ", "))>"
        }

        var genericParamUsage: String {
            assocTypes.isEmpty ? "" : "<\(assocTypes.map(\.name).joined(separator: ", "))>"
        }

        var structWhereSuffix: String {
            whereInfo.structWhere.isEmpty ? "" : " \(whereInfo.structWhere)"
        }

        /// - Parameter activeFlags: Expansion-unit compilation flags for `#if` evaluation.
        ///   Preferred production path: derive from `MacroExpansionContext` / SwiftIfConfig
        ///   `buildConfiguration` when available. Full-Swift package targets use `[]`
        ///   (`EMBEDDED_SWIFT` unset). Unit tests inject `["EMBEDDED_SWIFT"]` for flag-set proof.
        init(
            from proto: ProtocolDeclSyntax,
            emitDiagnostics: Bool,
            context: (any MacroExpansionContext)?,
            node: AttributeSyntax?,
            activeFlags: Set<String> = []
        ) {
            protoName = proto.name.text
            access = proto.borrowedWitnessAccessPrefix
            assocTypes = proto.borrowedWitnessAssociatedTypes
            // Production default: empty flags (EMBEDDED_SWIFT unset). Wire buildConfiguration
            // into activeFlags when the toolchain surfaces it for Embedded expansions.
            requirements = proto.borrowedWitnessRequirements(activeFlags: activeFlags)
            whereInfo = proto.borrowedWitnessWhereClause()
            if emitDiagnostics, let context, let node {
                BorrowedWitnessMacro.emitAllDiagnostics(
                    for: requirements,
                    whereInfo: whereInfo,
                    proto: proto,
                    context: context,
                    node: node
                )
            }
        }
    }
}

// MARK: - Diagnostic emission

extension BorrowedWitnessMacro {
    // swiftlint:disable:next function_body_length
    static func emitAllDiagnostics(
        for requirements: CollectedRequirements,
        whereInfo: WhereClauseInfo,
        proto: ProtocolDeclSyntax,
        context: some MacroExpansionContext,
        node: AttributeSyntax
    ) {
        let protoName = proto.name.text
        let parents = proto.borrowedWitnessNonSystemParents
        for initDecl in requirements.initRequirements {
            context.diagnose(Diagnostic(node: initDecl, message: BorrowedWitnessDiagnostic.initRequirementError))
        }
        for (name, varDecl) in requirements.skippedStatics {
            context.diagnose(
                Diagnostic(node: varDecl, message: BorrowedWitnessDiagnostic.staticRequirementSkipped(name))
            )
        }
        for prop in requirements.properties where prop.isMutable {
            context.diagnose(
                Diagnostic(node: prop.node, message: BorrowedWitnessDiagnostic.getSetPropertyNote(prop.name))
            )
        }
        for (name, funcDecl) in requirements.skippedGenerics {
            context.diagnose(
                Diagnostic(node: funcDecl, message: BorrowedWitnessDiagnostic.genericRequirementSkipped(name))
            )
        }
        for (name, funcDecl) in requirements.asyncFunctions {
            context.diagnose(Diagnostic(node: funcDecl, message: BorrowedWitnessDiagnostic.asyncFunctionError(name)))
        }
        for (name, funcDecl) in requirements.inoutFunctions {
            context.diagnose(Diagnostic(node: funcDecl, message: BorrowedWitnessDiagnostic.inoutParameterError(name)))
        }
        for f in requirements.functions {
            context.diagnose(
                Diagnostic(node: f.node, message: BorrowedWitnessDiagnostic.nonGenericFunctionIncluded(f.name))
            )
        }
        for sub in requirements.subscripts {
            context.diagnose(
                Diagnostic(node: sub.node, message: BorrowedWitnessDiagnostic.subscriptIncluded(sub.labelSuffix))
            )
        }
        for constraint in whereInfo.selfConstraints {
            context.diagnose(
                Diagnostic(node: node, message: BorrowedWitnessDiagnostic.untranslatableSelfConstraint(constraint))
            )
        }
        for parentName in parents {
            context.diagnose(
                Diagnostic(
                    node: node,
                    message: BorrowedWitnessDiagnostic.inheritanceNote(proto: protoName, parent: parentName)
                )
            )
        }
    }
}
