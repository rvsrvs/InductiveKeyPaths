import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main
struct InductiveKeyPathPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        InductiveMacro.self,
        InductiveWritableMacro.self,
        InductiveTraversalMacro.self,
        InductiveCasePathMacro.self,
        LensAttachedMacro.self,
        PrismAttachedMacro.self,
        PrismCasePathAttachedMacro.self,
        TraversalMacro.self,
        BorrowedWitnessMacro.self,
        GADTMacro.self,
    ]
}
