import InductiveKeyPathSyntax
import SwiftSyntax

// MARK: - InductiveKeyPathExprBuildInput

/// Input to the L4 / I2 (InductiveKeyPathExprBuild) pass.
///
/// Carries the root type string (if known), the ordered component list, and the
/// target GADT namespace. This is the same information consumed by
/// `ExprSyntax(inductiveKeyPath:components:namespace:)` in `InductiveKeyPathSyntax`,
/// expressed as a typed input bundle so unit tests can supply values without
/// parsing a macro invocation node.
public struct InductiveKeyPathExprBuildInput: GADTPassInput {
    /// The root type name (e.g. `"Company"`), or `nil` for relative recursive calls.
    public let rootType: String?
    /// Ordered key-path components (e.g. `["division", "region"]`). Must be non-empty.
    public let components: [String]
    /// `"InductiveKeyPath"` or `"InductiveWritableKeyPath"`.
    public let namespace: String
    /// When `true`, emits the IIFE closure form used by freestanding `#inductive` /
    /// `#inductiveWritable` macros (derives hop IDs via `DependentHop` protocol default).
    /// When `false` (default), emits the flat `Leaf`/`Branch` form used by attached
    /// macros (`@Lens`) where hop token types are in scope inside the emitted extension.
    public let isFreestanding: Bool

    public init(rootType: String?, components: [String], namespace: String, isFreestanding: Bool = false) {
        self.rootType = rootType
        self.components = components
        self.namespace = namespace
        self.isFreestanding = isFreestanding
    }
}

// MARK: - InductiveKeyPathExprBuildOutput

/// Output of the L4 / I2 pass.
///
/// Wraps the generated `ExprSyntax` that callers insert as the initialiser of
/// the `public static let value = …` binding.
public struct InductiveKeyPathExprBuildOutput: GADTPassOutput {
    /// The fully-constructed GADT spine expression.
    public let expr: ExprSyntax

    public init(expr: ExprSyntax) {
        self.expr = expr
    }
}

// MARK: - InductiveKeyPathExprBuildPass

/// L4 / I2 — builds the nested `InductiveKeyPath.Leaf`/`Branch` GADT spine expression.
///
/// This pass is shared between the `@Lens` macro expansion (L4) and the
/// `#inductive`/`#inductiveWritable` freestanding macro expansion (I2). When
/// `input.isFreestanding` is `true`, it emits the IIFE closure form (hop IDs
/// derived from `DependentHop.hopID` protocol default); otherwise it emits the flat
/// `Leaf`/`Branch` form where hop token types are in scope.
public struct InductiveKeyPathExprBuildPass: GADTPass {
    public typealias Input = InductiveKeyPathExprBuildInput
    public typealias Output = InductiveKeyPathExprBuildOutput

    public init() {}

    public func run(_ input: borrowing InductiveKeyPathExprBuildInput) throws(GADTPassError) -> InductiveKeyPathExprBuildOutput {
        guard !input.components.isEmpty else {
            throw GADTPassError.unexpectedShape(
                pass: "InductiveKeyPathExprBuildPass",
                detail: "components must be non-empty"
            )
        }
        if input.isFreestanding {
            return try InductiveKeyPathExprBuildOutput(freestanding: input)
        }
        return InductiveKeyPathExprBuildOutput(
            expr: ExprSyntax(inductiveKeyPath: input.rootType, components: input.components, namespace: input.namespace)
        )
    }
}

private extension InductiveKeyPathExprBuildOutput {
    init(freestanding input: borrowing InductiveKeyPathExprBuildInput) throws(GADTPassError) {
        guard let root = input.rootType else {
            throw GADTPassError.unexpectedShape(
                pass: "InductiveKeyPathExprBuildPass",
                detail: "freestanding IIFE form requires a non-nil root type"
            )
        }
        let expr = input.namespace == "InductiveWritableKeyPath"
            ? ExprSyntax(inductiveWritableKeyPathIIFE: root, components: input.components, namespace: input.namespace)
            : ExprSyntax(inductiveKeyPathIIFE: root, components: input.components, namespace: input.namespace)
        self.init(expr: expr)
    }
}
