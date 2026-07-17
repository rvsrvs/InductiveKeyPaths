import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main
struct InductiveKeyPathPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        InductiveMacro.self,
        AnyInductiveKeyPathMacro.self,
        InductiveDeclMacro.self,
        InductiveAttachedMacro.self,
        PrismAttachedMacro.self,
    ]
}
