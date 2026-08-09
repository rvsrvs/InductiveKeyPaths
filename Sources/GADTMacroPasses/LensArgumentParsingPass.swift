import SwiftSyntax

// MARK: - LensArgumentParsingInput

/// Input to the L2 (ArgumentParsing) pass for `@Lens`.
///
/// Contains the attribute node. The pass extracts the `keyPath:` argument,
/// validates the root type, decomposes property components, and resolves the
/// `readOnly:` boolean to a namespace string.
public struct LensArgumentParsingInput: GADTPassInput {
    /// The `@Lens(...)` attribute node.
    public let attribute: AttributeSyntax

    public init(attribute: AttributeSyntax) {
        self.attribute = attribute
    }
}

// MARK: - LensArgumentParsingOutput

/// Output of the L2 pass.
///
/// Carries the fully-parsed, validated argument bundle that downstream passes
/// (L3, L4, L5) use to generate the expansion without re-parsing the syntax.
public struct LensArgumentParsingOutput: GADTPassOutput {
    /// The resolved root type name, e.g. `"Company"`.
    public let rootType: String
    /// The ordered key-path components, e.g. `["division", "region"]`.
    public let components: [String]
    /// `"InductiveKeyPath"` (read-only) or `"InductiveWritableKeyPath"` (writable).
    public let namespace: String

    public init(rootType: String, components: [String], namespace: String) {
        self.rootType = rootType
        self.components = components
        self.namespace = namespace
    }
}

// MARK: - LensArgumentParsingPass

/// L2 — parses and validates the arguments of `@Lens(keyPath:readOnly:)`.
///
/// Errors:
/// - `.missingArgument("LensArgumentParsingPass", "keyPath:")` — no `keyPath:` argument
/// - `.unexpectedShape("LensArgumentParsingPass", "root type")` — no explicit root type
/// - `.unexpectedShape("LensArgumentParsingPass", "unsupported component …")` — non-property component
/// - `.unexpectedShape("LensArgumentParsingPass", "readOnly: must be a boolean literal")` — non-literal
public struct LensArgumentParsingPass: GADTPass {
    public typealias Input = LensArgumentParsingInput
    public typealias Output = LensArgumentParsingOutput

    public init() {}

    // swiftlint:disable:next function_body_length
    public func run(_ input: borrowing LensArgumentParsingInput) throws(GADTPassError) -> LensArgumentParsingOutput {
        let pass = "LensArgumentParsingPass"
        guard let args = input.attribute.arguments?.as(LabeledExprListSyntax.self) else {
            throw GADTPassError.missingArgument(pass: pass, argument: "keyPath:")
        }

        guard let kpArg = args.first(where: { $0.label?.text == "keyPath" }),
              let kpExpr = kpArg.expression.as(KeyPathExprSyntax.self) else
        {
            throw GADTPassError.missingArgument(pass: pass, argument: "keyPath:")
        }

        guard let rootType = Self.rootType(from: input.attribute, keyPath: kpExpr) else {
            throw GADTPassError.unexpectedShape(
                pass: pass,
                detail: "@Lens requires an explicit root type"
            )
        }

        var components: [String] = []
        for comp in kpExpr.components {
            guard let prop = comp.component.as(KeyPathPropertyComponentSyntax.self) else {
                throw GADTPassError.unexpectedShape(
                    pass: pass,
                    detail: "unsupported component '\(comp.component.trimmedDescription)'"
                )
            }
            components.append(prop.declName.baseName.text)
        }
        guard !components.isEmpty else {
            throw GADTPassError.missingArgument(pass: pass, argument: "keyPath:")
        }

        // `readOnly: true` → read-only InductiveKeyPath; default (absent / false) → writable
        let namespace: String
        if let readOnlyArg = args.first(where: { $0.label?.text == "readOnly" }) {
            guard let literal = readOnlyArg.expression.as(BooleanLiteralExprSyntax.self) else {
                throw GADTPassError.unexpectedShape(
                    pass: pass,
                    detail: "readOnly: must be a boolean literal (true or false)"
                )
            }
            namespace = literal.literal.tokenKind == .keyword(.true)
                ? "InductiveKeyPath"
                : "InductiveWritableKeyPath"
        } else {
            namespace = "InductiveWritableKeyPath"
        }

        return LensArgumentParsingOutput(
            rootType: rootType,
            components: components,
            namespace: namespace
        )
    }
}

// MARK: - Root-type extraction helper

extension LensArgumentParsingPass {
    /// Resolves the root type from `\Root.foo` syntax or from `@Lens<Root>` generic arg.
    static func rootType(from attribute: AttributeSyntax, keyPath kpExpr: KeyPathExprSyntax) -> String? {
        if let root = kpExpr.root {
            return root.trimmedDescription
        }
        if let identType = attribute.attributeName.as(IdentifierTypeSyntax.self),
           let genericArgs = identType.genericArgumentClause,
           let firstArg = genericArgs.arguments.first
        {
            return firstArg.argument.trimmedDescription
        }
        return nil
    }
}
