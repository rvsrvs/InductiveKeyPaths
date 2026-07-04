import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

// MARK: - InductiveAttachedDiagnostic

enum InductiveAttachedDiagnostic: DiagnosticMessage {
    case requiresKeyPathArgument
    case requiresExplicitRootType
    case mustBeAttachedToStruct
    case unsupportedComponent(String)
    case wrongNamesCount(expected: Int, got: Int)

    var message: String {
        switch self {
        case .requiresKeyPathArgument:
            return #"@Inductive requires a keyPath: argument, e.g. @Inductive(keyPath: \Root.property)"#
        case .requiresExplicitRootType:
            return #"@Inductive requires an explicit root type — use \Root.property or @Inductive<Root>(rootKeyPath: \.property)"#
        case .mustBeAttachedToStruct:
            return "@Inductive can only be applied to a struct"
        case .unsupportedComponent(let raw):
            return "@Inductive does not support '\(raw)' — only stored-property access is supported in v1"
        case .wrongNamesCount(let expected, let got):
            return "@Inductive(rootKeyPath:names:) requires exactly \(expected) name(s) — one per key path hop — but got \(got)"
        }
    }

    var diagnosticID: MessageID {
        switch self {
        case .requiresKeyPathArgument:
            return MessageID(domain: "InductiveAttachedMacro", id: "requiresKeyPathArgument")
        case .requiresExplicitRootType:
            return MessageID(domain: "InductiveAttachedMacro", id: "requiresExplicitRootType")
        case .mustBeAttachedToStruct:
            return MessageID(domain: "InductiveAttachedMacro", id: "mustBeAttachedToStruct")
        case .unsupportedComponent:
            return MessageID(domain: "InductiveAttachedMacro", id: "unsupportedComponent")
        case .wrongNamesCount:
            return MessageID(domain: "InductiveAttachedMacro", id: "wrongNamesCount")
        }
    }

    var severity: DiagnosticSeverity { .error }
}

// MARK: - InductiveAttachedMacro

public struct InductiveAttachedMacro: ExtensionMacro, MemberMacro {

    // MARK: ExtensionMacro

    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard declaration.as(StructDeclSyntax.self) != nil else {
            context.diagnose(Diagnostic(node: node, message: InductiveAttachedDiagnostic.mustBeAttachedToStruct))
            return []
        }

        guard let args = node.arguments?.as(LabeledExprListSyntax.self) else {
            context.diagnose(Diagnostic(node: node, message: InductiveAttachedDiagnostic.requiresKeyPathArgument))
            return []
        }

        guard let kpArg = args.first(where: {
                  $0.label?.text == "keyPath" || $0.label?.text == "rootKeyPath"
              }),
              let kpExpr = kpArg.expression.as(KeyPathExprSyntax.self)
        else {
            context.diagnose(Diagnostic(node: node, message: InductiveAttachedDiagnostic.requiresKeyPathArgument))
            return []
        }

        guard let rootType = Self.rootType(from: node, keyPath: kpExpr) else {
            context.diagnose(Diagnostic(node: node, message: InductiveAttachedDiagnostic.requiresExplicitRootType))
            return []
        }

        let isRootKeyPath = kpArg.label?.text == "rootKeyPath"

        // For rootKeyPath:, derive the first nested struct name so the extension
        // can emit `typealias Next = <FirstStruct>.Value`.
        let firstChildStructName: String?
        if isRootKeyPath {
            if let namesArg = args.first(where: { $0.label?.text == "names" }),
               let arrayExpr = namesArg.expression.as(ArrayExprSyntax.self),
               let firstElem = arrayExpr.elements.first,
               let lit = firstElem.expression.as(StringLiteralExprSyntax.self),
               let seg = lit.segments.first?.as(StringSegmentSyntax.self) {
                firstChildStructName = seg.content.text
            } else {
                firstChildStructName = kpExpr.components
                    .first?
                    .component.as(KeyPathPropertyComponentSyntax.self)?
                    .declName.baseName.text
                    .upperCamelCased
            }
        } else {
            firstChildStructName = nil
        }

        return try [ExtensionDeclSyntax](
            dependentTypesConformance: kpExpr,
            rootType: rootType,
            rootAlias: isRootKeyPath ? "Root" : nil,
            firstChildStructName: firstChildStructName,
            providingExtensionsOf: type
        )
    }

    // MARK: MemberMacro

    public static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        // Only handle rootKeyPath: — keyPath: needs no member generation.
        guard let args = node.arguments?.as(LabeledExprListSyntax.self),
              args.first(where: { $0.label?.text == "rootKeyPath" }) != nil
        else {
            return []
        }

        // Non-struct and missing-root errors are diagnosed by ExtensionMacro (single source
        // of truth). MemberMacro silently returns [] for those cases to avoid duplicates.
        guard declaration.as(StructDeclSyntax.self) != nil else { return [] }

        guard let kpArg = args.first(where: { $0.label?.text == "rootKeyPath" }),
              let kpExpr = kpArg.expression.as(KeyPathExprSyntax.self)
        else {
            return []
        }
        guard let rootType = Self.rootType(from: node, keyPath: kpExpr) else {
            return []
        }

        var components: [String] = []
        for comp in kpExpr.components {
            guard let prop = comp.component.as(KeyPathPropertyComponentSyntax.self) else {
                context.diagnose(Diagnostic(
                    node: Syntax(comp),
                    message: InductiveAttachedDiagnostic.unsupportedComponent(comp.component.trimmedDescription)
                ))
                return []
            }
            components.append(prop.declName.baseName.text)
        }
        guard !components.isEmpty else {
            context.diagnose(Diagnostic(node: node, message: InductiveAttachedDiagnostic.requiresKeyPathArgument))
            return []
        }

        let structNames: [String]
        if let namesArg = args.first(where: { $0.label?.text == "names" }),
           let arrayExpr = namesArg.expression.as(ArrayExprSyntax.self) {
            let parsed = arrayExpr.elements.compactMap { el -> String? in
                guard let lit = el.expression.as(StringLiteralExprSyntax.self),
                      let seg = lit.segments.first?.as(StringSegmentSyntax.self)
                else { return nil }
                return seg.content.text
            }
            guard parsed.count == components.count else {
                context.diagnose(Diagnostic(
                    node: node,
                    message: InductiveAttachedDiagnostic.wrongNamesCount(
                        expected: components.count,
                        got: parsed.count
                    )
                ))
                return []
            }
            structNames = parsed
        } else {
            structNames = components.map(\.upperCamelCased)
        }

        let aliasDecl: DeclSyntax = "public typealias Root = \(raw: rootType)"
        // Use the outer struct name (e.g. "CompanyToHub") as parentNavStructName so that
        // depth-0 generates \CompanyToHub.Value.division (routes through the nav struct's
        // Value alias) rather than \Company.division (uses the model type name directly).
        let outerStructName = declaration.as(StructDeclSyntax.self)?.name.text ?? rootType
        let structSource = generateNestedStructs(
            root: rootType,
            allComponents: components,
            structNames: structNames,
            depth: 0,
            indent: "",
            parentNavStructName: outerStructName,
            accumulatedComponents: []
        )
        let structDecl: DeclSyntax = "\(raw: structSource)"
        return [aliasDecl, structDecl]
    }
}

// MARK: - Nested struct hierarchy code generation

// Phase 4 — Expansion pattern (mirrors hand-written CompanyToHubPath exactly)
//
// For @Inductive(rootKeyPath: \Company.division.region.hub) on struct CompanyToHub
// (outerStructName = "CompanyToHub"):
//
// Division (depth 0, parentNavStructName = "CompanyToHub"):
//   public struct Division: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
//       public typealias Root        = D.Root                   // abstract; resolved from step
//       public typealias Predecessor = CompanyToHub.Value       // = Company (via Value alias)
//       public typealias Value       = D.Value
//       public typealias Next        = Region.D.Value
//       public static let value      = \Root.division           // 1-hop full path from Root
//       nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \CompanyToHub.Value.division
//       nonisolated(unsafe) public static let components: [AnyKeyPath] = [
//           \CompanyToHub.Value.division,
//       ]
//       // nested Region struct …
//   }
//
// Region (depth 1, parentNavStructName = "Division"):
//   public struct Region: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
//       public typealias Root        = D.Root
//       public typealias Predecessor = Division.Value           // = model Division
//       public typealias Value       = D.Value
//       public typealias Next        = Hub.D.Value
//       public static let value      = \Root.division.region    // 2-hop full path from Root
//       nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Division.Value.region
//       nonisolated(unsafe) public static let components: [AnyKeyPath] = [
//           \CompanyToHub.Value.division,
//           \Division.Value.region,
//       ]
//       // nested Hub struct …
//   }
//
// Hub (depth 2, leaf, parentNavStructName = "Region"):
//   public struct Hub: DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
//       public typealias Root        = D.Root
//       public typealias Predecessor = Region.Value
//       public typealias Value       = D.Value
//       public typealias Next        = Never                    // leaf sentinel
//       public static let value      = \Root.division.region.hub  // 3-hop full path from Root
//       nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \Region.Value.hub
//       nonisolated(unsafe) public static let components: [AnyKeyPath] = [
//           \CompanyToHub.Value.division,
//           \Division.Value.region,
//           \Region.Value.hub,
//       ]
//   }

extension InductiveAttachedMacro {
    /// Recursively builds the source string for the nested struct at `depth`.
    ///
    /// Each struct conforms to `DependentTypes, InductiveTypes, OpticPathTypes, LensTypes`
    /// and carries `step` (single-hop KeyPath from the parent's Value to this node's Value)
    /// and `components` (the accumulated per-hop AnyKeyPath array from Root to here).
    ///
    /// The pattern mirrors the hand-written `CompanyToHubPath` reference exactly:
    ///   - `typealias Root = D.Root` (abstract; resolved from step witness at compile time)
    ///   - `value = \Root.comp0.comp1...compN` (full chain from Root, N = depth)
    ///   - `step = \ParentNavStruct.Value.compN` (single hop via the parent's Value alias)
    ///   - `Predecessor = ParentNavStruct.Value` (routes through the Value typealias)
    ///
    /// Using the abstract `Root = D.Root` alias in the value expression avoids circular
    /// dependency: the step witness provides a concrete `D = KeyPath<root, ValueType>` anchor,
    /// which resolves `D.Root` without requiring a direct concrete name in value's expression.
    static func generateNestedStructs(
        root: String,
        allComponents: [String],
        structNames: [String],
        depth: Int,
        indent: String,
        parentNavStructName: String,
        accumulatedComponents: [String]
    ) -> String {
        let name = structNames[depth]
        let isLeaf = depth == structNames.count - 1
        let inner = indent + "    "

        // Full key path chain from Root: \Root.comp0.comp1...compDepth.
        // Root is resolved to the concrete model root type via the alias chain below.
        let valueComponents = allComponents[0...depth].joined(separator: ".")
        let valueExpr = "\\Root.\(valueComponents)"

        // At depth 0: use the concrete root model type directly for step, Predecessor, and
        // the first component entry.  The outer struct's Value typealias lives in the
        // *extension* macro file (a separate compilation unit from the member macro file that
        // contains the nested structs), so \OuterStruct.Value.comp may not be resolved when
        // the compiler type-checks Division.  Using the concrete root type (\Company.division)
        // anchors D concretely from the step witness without any cross-file dependency.
        //
        // At depth > 0: use the parent nav struct's Value alias.  The parent nav struct is
        // always declared in the same member macro file, so its Value is available.
        let stepBase: String
        let predecessorType: String
        if depth == 0 {
            stepBase = "\\\(root).\(allComponents[0])"
            predecessorType = root
        } else {
            stepBase = "\\\(parentNavStructName).Value.\(allComponents[depth])"
            predecessorType = "\(parentNavStructName).Value"
        }
        let stepExpr = stepBase
        let currentEntry = stepBase

        let thisComponents = accumulatedComponents + [currentEntry]
        let nextType = isLeaf ? "Never" : "\(structNames[depth + 1]).D.Value"

        // Multi-line components array.
        let entries = thisComponents.map { "\(inner)    \($0)," }.joined(separator: "\n")
        let componentsExpr = "[\n\(entries)\n\(inner)]"

        var lines = [
            "\(indent)public struct \(name): DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {",
            // Root is aliased through the parent nav struct's Root, not through D.Root directly.
            // typealias Root = D.Root would be self-referential in the macro context: D is
            // inferred from value, value uses Root, Root = D.Root → cycle.  Chaining through
            // the parent's Root breaks the cycle: at depth 0, CompanyToDept.Root = Company
            // (set by the member macro, same file); at depth > 0, Division.Root = Company
            // (resolved once Division's step witness anchors D concretely).
            "\(inner)public typealias Root = \(parentNavStructName).Root",
            "\(inner)public typealias Predecessor = \(predecessorType)",
            "\(inner)public typealias Value = D.Value",
            "\(inner)public typealias Next = \(nextType)",
            "\(inner)public static let value = \(valueExpr)",
            "\(inner)nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \(stepExpr)",
            "\(inner)nonisolated(unsafe) public static let components: [AnyKeyPath] = \(componentsExpr)",
        ]

        if !isLeaf {
            lines.append(generateNestedStructs(
                root: root,
                allComponents: allComponents,
                structNames: structNames,
                depth: depth + 1,
                indent: inner,
                parentNavStructName: name,
                accumulatedComponents: thisComponents
            ))
        }

        lines.append("\(indent)}")
        return lines.joined(separator: "\n")
    }
}

// MARK: - Root type extraction

extension InductiveAttachedMacro {
    /// Returns the root type name from either the key path's explicit root
    /// (`\Root.foo`) or the attribute's first generic argument (`@Inductive<Root>`).
    static func rootType(from node: AttributeSyntax, keyPath kpExpr: KeyPathExprSyntax) -> String? {
        if let root = kpExpr.root {
            return root.trimmedDescription
        }
        if let identType = node.attributeName.as(IdentifierTypeSyntax.self),
           let genericArgs = identType.genericArgumentClause,
           let firstArg = genericArgs.arguments.first {
            return firstArg.argument.trimmedDescription
        }
        return nil
    }
}

// MARK: - [ExtensionDeclSyntax] builder

extension Array where Element == ExtensionDeclSyntax {
    /// Builds the extension that conforms the attached struct to
    /// `DependentTypes, InductiveTypes, OpticPathTypes, LensTypes`.
    ///
    /// - For `rootKeyPath:` (`rootAlias != nil`): `value = \Root.self` (identity path,
    ///   making the outer struct the root node of the hierarchy); a `keyPath` member with
    ///   the full plain KeyPath; and the new `Predecessor`, `Next`, `Value`, `step`,
    ///   `components` members.
    /// - For `keyPath:` (flat): `value` is the full plain KeyPath; `Root`, `Predecessor`,
    ///   `Next = Never`, `Value`, `step`, `components = [value]` are added.
    init(
        dependentTypesConformance kpExpr: KeyPathExprSyntax,
        rootType: String,
        rootAlias: String? = nil,
        firstChildStructName: String? = nil,
        providingExtensionsOf type: some TypeSyntaxProtocol
    ) throws {
        // Build the full rooted keypath string (e.g., \Company.division.region.hub).
        let fullKp: String
        if kpExpr.root != nil {
            fullKp = kpExpr.trimmedDescription
        } else {
            let rel = kpExpr.trimmedDescription  // "\.foo.bar"
            fullKp = "\\\(rootType)\(rel.dropFirst())"  // "\Root.foo.bar"
        }

        if let alias = rootAlias {
            // rootKeyPath: — outer struct is the root node of the hierarchy.
            // value = \Root.self (identity); keyPath = full path for direct traversal.
            let compParts = kpExpr.components.compactMap { comp -> String? in
                comp.component.as(KeyPathPropertyComponentSyntax.self)?.declName.baseName.text
            }
            let keyPathLine = compParts.isEmpty
                ? ""
                : "\n    public static let keyPath = \\\(alias).\(compParts.joined(separator: "."))"
            let nextTypeName = firstChildStructName.map { "\($0).Value" } ?? "Never"

            self = [
                try ExtensionDeclSyntax("""
                    extension \(type.trimmed): DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                        public static let value = \\\(raw: alias).self\(raw: keyPathLine)
                        public typealias Predecessor = \(raw: alias)
                        public typealias Next = \(raw: nextTypeName)
                        public typealias Value = D.Value
                        nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \\\(raw: alias).self
                        nonisolated(unsafe) public static let components: [AnyKeyPath] = []
                    }
                    """)
            ]
        } else {
            // keyPath: — flat single-struct; full path is both value and step.
            // components is a single-element array (atomic leaf for algebra purposes).
            self = [
                try ExtensionDeclSyntax("""
                    extension \(type.trimmed): DependentTypes, InductiveTypes, OpticPathTypes, LensTypes {
                        public static let value = \(raw: fullKp)
                        public typealias Root = \(raw: rootType)
                        public typealias Predecessor = \(raw: rootType)
                        public typealias Next = Never
                        public typealias Value = D.Value
                        nonisolated(unsafe) public static let step: KeyPath<Predecessor, Value> = \(raw: fullKp)
                        nonisolated(unsafe) public static let components: [AnyKeyPath] = [
                            \(raw: fullKp),
                        ]
                    }
                    """)
            ]
        }
    }
}
