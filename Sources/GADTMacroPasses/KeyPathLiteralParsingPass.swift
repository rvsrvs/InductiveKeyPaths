import SwiftSyntax

// MARK: - KeyPathLiteralParsingInput

/// Input to the I1 (KeyPathLiteralParsing) pass for `#inductive` and `#inductiveWritable`.
///
/// Carries the freestanding macro expansion node. The pass validates that exactly
/// one key-path literal argument is present, that it has an explicit root type,
/// and that all components are stored-property accesses.
public struct KeyPathLiteralParsingInput: GADTPassInput {
    /// The freestanding macro expansion node (e.g. `#inductive(\Root.a.b)`).
    public let node: FreestandingMacroExpansionSyntax

    public init(node: FreestandingMacroExpansionSyntax) {
        self.node = node
    }
}

// MARK: - KeyPathLiteralParsingOutput

/// Output of the I1 pass.
///
/// Carries the validated root type string and ordered component list that the I2
/// (InductiveKeyPathExprBuild) pass uses to emit the GADT spine expression.
public struct KeyPathLiteralParsingOutput: GADTPassOutput {
    /// The explicit root type name (e.g. `"GrandParent"`).
    public let rootType: String
    /// The ordered stored-property component list (e.g. `["parent1", "base1", "i"]`).
    public let components: [String]

    public init(rootType: String, components: [String]) {
        self.rootType = rootType
        self.components = components
    }
}

// MARK: - KeyPathLiteralParsingPass

/// I1 — validates and parses the single key-path literal argument of a freestanding
/// `#inductive` or `#inductiveWritable` macro invocation.
///
/// Errors:
/// - `.missingArgument("KeyPathLiteralParsingPass", "key-path literal")` — no/wrong argument
/// - `.unexpectedShape("KeyPathLiteralParsingPass", "explicit root type required")` — no root
/// - `.unexpectedShape("KeyPathLiteralParsingPass", "unsupported component …")` — non-property component
public struct KeyPathLiteralParsingPass: GADTPass {
    public typealias Input = KeyPathLiteralParsingInput
    public typealias Output = KeyPathLiteralParsingOutput

    public init() {}

    public func run(_ input: borrowing KeyPathLiteralParsingInput) throws(GADTPassError) -> KeyPathLiteralParsingOutput {
        let kpExpr = try Self.keyPathExpr(from: input)
        return try KeyPathLiteralParsingOutput(
            rootType: Self.rootType(in: kpExpr),
            components: Self.components(in: kpExpr)
        )
    }

    private static let passName = "KeyPathLiteralParsingPass"

    private static func keyPathExpr(
        from input: borrowing KeyPathLiteralParsingInput
    ) throws(GADTPassError) -> KeyPathExprSyntax {
        guard input.node.arguments.count == 1,
              let kpExpr = input.node.arguments.first?.expression.as(KeyPathExprSyntax.self) else
        {
            throw GADTPassError.missingArgument(pass: passName, argument: "key-path literal")
        }
        return kpExpr
    }

    private static func rootType(in kpExpr: KeyPathExprSyntax) throws(GADTPassError) -> String {
        guard let rootSyntax = kpExpr.root else {
            throw GADTPassError.unexpectedShape(pass: passName, detail: "explicit root type required")
        }
        return rootSyntax.trimmedDescription
    }

    private static func components(in kpExpr: KeyPathExprSyntax) throws(GADTPassError) -> [String] {
        var names: [String] = []
        for comp in kpExpr.components {
            guard let prop = comp.component.as(KeyPathPropertyComponentSyntax.self) else {
                throw GADTPassError.unexpectedShape(
                    pass: passName,
                    detail: "unsupported component '\(comp.component.trimmedDescription)'"
                )
            }
            names.append(prop.declName.baseName.text)
        }
        guard !names.isEmpty else {
            throw GADTPassError.missingArgument(pass: passName, argument: "key-path literal")
        }
        return names
    }
}
