import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main
struct InductiveKeyPathPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        InductiveMacro.self,
        InductiveDeclMacro.self,
        InductiveAttachedMacro.self,
        PrismAttachedMacro.self,
    ]
}
