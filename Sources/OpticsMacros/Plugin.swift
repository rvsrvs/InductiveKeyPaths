import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main
struct InductiveKeyPathPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        InductiveMacro.self,
        AnyInductiveKeyPathMacro.self,
        InductiveCasePathMacro.self,
        AnyInductiveCasePathMacro.self,
        LensAttachedMacro.self,
        PrismAttachedMacro.self,
        PrismCasePathAttachedMacro.self,
    ]
}
