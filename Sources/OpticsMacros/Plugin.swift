import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main
struct InductiveKeyPathPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        InductiveMacro.self,
        InductiveWritableMacro.self,
        InductiveCasePathMacro.self,
        LensAttachedMacro.self,
        PrismAttachedMacro.self,
        PrismCasePathAttachedMacro.self,
        BorrowedWitnessMacro.self,
        GADTMacro.self,
    ]
}
