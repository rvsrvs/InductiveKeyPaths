import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

// MARK: - BorrowedWitnessDiagnostic

enum BorrowedWitnessDiagnostic: DiagnosticMessage {
    case mustBeAttachedToProtocol
    case genericRequirementSkipped(String)

    var message: String {
        switch self {
            case .mustBeAttachedToProtocol:
                "@BorrowedWitness can only be applied to a protocol"
            case let .genericRequirementSkipped(name):
                "@BorrowedWitness: '\(name)' is generic — excluded from vtable (use fold/accept directly)"
        }
    }

    var diagnosticID: MessageID {
        switch self {
            case .mustBeAttachedToProtocol:
                MessageID(domain: "BorrowedWitnessMacro", id: "mustBeAttachedToProtocol")
            case let .genericRequirementSkipped(name):
                MessageID(domain: "BorrowedWitnessMacro", id: "genericRequirementSkipped.\(name)")
        }
    }

    var severity: DiagnosticSeverity {
        switch self {
            case .mustBeAttachedToProtocol:
                .error
            case .genericRequirementSkipped:
                .note
        }
    }
}

// MARK: - BorrowedWitnessMacro

/// Generates borrowed-existential infrastructure for a protocol.
///
/// For a protocol `P` with associated types and non-generic property requirements,
/// `@BorrowedWitness` generates:
/// - `PVTable<...>` — a vtable of `(UnsafeRawPointer) -> ReturnType` closures for non-generic requirements
/// - `BorrowedP<...>: ~Copyable` — a borrowed witness that wraps an `UnsafeRawPointer` and vtable
/// - `extension P { func withBorrowedWitness<R>(...) -> R }` — scoped entry point
///
/// Generic requirements (`fold<R>`, `accept<V>`) are excluded from the vtable;
/// a compile-time note is emitted for each one skipped.
///
/// `UnsafeRawPointer` in vtable entries is an approved exception — see Plan 2.9 Global Constraints.
/// Note: Swift 6.4 does not support `@convention(thin)` closures with non-trivial return types
/// in generic contexts; plain closures are used instead.
public struct BorrowedWitnessMacro: PeerMacro, ExtensionMacro {
    // MARK: - PeerMacro: generate _VTable and Borrowed structs

    public static func expansion(
        of node: AttributeSyntax,
        providingPeersOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        guard let proto = declaration.as(ProtocolDeclSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: BorrowedWitnessDiagnostic.mustBeAttachedToProtocol))
            return []
        }

        let protoName = proto.name.text
        let access = accessPrefix(for: proto)
        let assocTypes = collectAssociatedTypes(from: proto)
        let requirements = collectPropertyRequirements(from: proto, emitDiagnostics: true, context: context, node: node)

        let genericParams = assocTypes.isEmpty ? "" : "<\(assocTypes.joined(separator: ", "))>"

        let vtableDecl = makeVTableDecl(
            protoName: protoName,
            genericParams: genericParams,
            access: access,
            requirements: requirements
        )

        let borrowedDecl = makeBorrowedDecl(
            protoName: protoName,
            genericParams: genericParams,
            access: access,
            assocTypes: assocTypes,
            requirements: requirements
        )

        return ["\(raw: vtableDecl)", "\(raw: borrowedDecl)"]
    }

    // MARK: - ExtensionMacro: generate withBorrowedWitness extension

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

        let protoName = proto.name.text
        let access = accessPrefix(for: proto)
        let assocTypes = collectAssociatedTypes(from: proto)
        let requirements = collectPropertyRequirements(from: proto)

        let genericParams = assocTypes.isEmpty ? "" : "<\(assocTypes.joined(separator: ", "))>"

        let extensionSrc = makeWithBorrowedWitnessExtension(
            protoName: protoName,
            genericParams: genericParams,
            access: access,
            assocTypes: assocTypes,
            requirements: requirements
        )

        let extensionDecl: DeclSyntax = "\(raw: extensionSrc)"
        guard let extDecl = extensionDecl.as(ExtensionDeclSyntax.self) else { return [] }
        return [extDecl]
    }
}

// MARK: - Requirement collection

extension BorrowedWitnessMacro {
    struct PropertyRequirement {
        let name: String
        let returnType: String
    }

    static func accessPrefix(for proto: ProtocolDeclSyntax) -> String {
        let keyword = proto.modifiers.first { mod in
            let t = mod.name.text
            return t == "public" || t == "open" || t == "package"
        }?.name.text
        return keyword.map { $0 + " " } ?? ""
    }

    static func collectAssociatedTypes(from proto: ProtocolDeclSyntax) -> [String] {
        proto.memberBlock.members.compactMap { member in
            member.decl.as(AssociatedTypeDeclSyntax.self)?.name.text
        }
    }

    static func collectPropertyRequirements(from proto: ProtocolDeclSyntax) -> [PropertyRequirement] {
        collectPropertyRequirements(from: proto, emitDiagnostics: false, context: nil, node: nil)
    }

    static func collectPropertyRequirements(
        from proto: ProtocolDeclSyntax,
        emitDiagnostics: Bool,
        context: (any MacroExpansionContext)?,
        node _: AttributeSyntax?
    ) -> [PropertyRequirement] {
        var result: [PropertyRequirement] = []
        for member in proto.memberBlock.members {
            if let varDecl = member.decl.as(VariableDeclSyntax.self) {
                for binding in varDecl.bindings {
                    guard let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                          let typeAnnotation = binding.typeAnnotation else { continue }
                    let returnType = typeAnnotation.type.trimmedDescription
                    result.append(PropertyRequirement(name: name, returnType: returnType))
                }
                continue
            }
            // Emit a note for generic function requirements (fold<R>, accept<V>)
            if emitDiagnostics, let context, let funcDecl = member.decl.as(FunctionDeclSyntax.self) {
                if funcDecl.genericParameterClause != nil {
                    context.diagnose(Diagnostic(
                        node: member.decl,
                        message: BorrowedWitnessDiagnostic.genericRequirementSkipped(funcDecl.name.text)
                    ))
                }
            }
        }
        return result
    }
}

// MARK: - Code generation

extension BorrowedWitnessMacro {
    static func makeVTableDecl(
        protoName: String,
        genericParams: String,
        access: String,
        requirements: [PropertyRequirement]
    ) -> String {
        let entries = requirements.map { req in
            "    \(access)let \(req.name): (UnsafeRawPointer) -> \(req.returnType)"
        }.joined(separator: "\n")

        return """
        \(access)struct \(protoName)VTable\(genericParams) {
        \(entries)
        }
        """
    }

    static func makeBorrowedDecl(
        protoName: String,
        genericParams: String,
        access: String,
        assocTypes _: [String],
        requirements: [PropertyRequirement]
    ) -> String {
        let properties = requirements.map { req in
            "    \(access)var \(req.name): \(req.returnType) { _vtable.\(req.name)(_ptr) }"
        }.joined(separator: "\n")

        return """
        \(access)struct Borrowed\(protoName)\(genericParams): ~Copyable {
            private let _ptr: UnsafeRawPointer
            private let _vtable: \(protoName)VTable\(genericParams)

            \(access)init(_ptr: UnsafeRawPointer, _vtable: \(protoName)VTable\(genericParams)) {
                self._ptr = _ptr
                self._vtable = _vtable
            }

        \(properties)
        }
        """
    }

    static func makeWithBorrowedWitnessExtension(
        protoName: String,
        genericParams: String,
        access: String,
        assocTypes _: [String],
        requirements: [PropertyRequirement]
    ) -> String {
        let vtableInit = requirements.map { req in
            "            \(req.name): { UnsafePointer<Self>(OpaquePointer($0)).pointee.\(req.name) }"
        }.joined(separator: ",\n")

        return """
        extension \(protoName) {
            \(access)func withBorrowedWitness<R>(_ body: (borrowing Borrowed\(protoName)\(genericParams)) -> R) -> R {
                withUnsafePointer(to: self) { ptr in
                    let vtable = \(protoName)VTable\(genericParams)(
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
}
