import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main
struct InductiveKeyPathPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        InductiveMacro.self,
        KeypathMacro.self,
        InductiveAttachedMacro.self,
        PrismAttachedMacro.self,
    ]
}
