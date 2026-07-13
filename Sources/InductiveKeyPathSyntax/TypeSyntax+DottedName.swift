import SwiftSyntax

public extension TypeSyntax {
    /// Builds a `TypeSyntax` node for a dot-separated type name such as `A.B.C`.
    init(dottedName name: String) {
        let parts = name.split(separator: ".").map(String.init)
        precondition(!parts.isEmpty)
        var result = TypeSyntax(IdentifierTypeSyntax(name: .identifier(parts[0])))
        for part in parts.dropFirst() {
            result = TypeSyntax(MemberTypeSyntax(baseType: result, name: .identifier(part)))
        }
        self = result
    }
}
