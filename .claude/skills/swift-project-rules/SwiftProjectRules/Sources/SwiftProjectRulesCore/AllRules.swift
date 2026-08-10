public let allRules: [LintRunner.RuleRunner] = [
    { NoBareAnyRule().violations(in: $0, file: $1, converter: $2) },
    { NoExistentialAnyRule().violations(in: $0, file: $1, converter: $2) },
    { NoEscapingRule().violations(in: $0, file: $1, converter: $2) },
    { NoUntypedThrowsRule().violations(in: $0, file: $1, converter: $2) },
    { NoObjcAttributeRule().violations(in: $0, file: $1, converter: $2) },
    { NoRuntimeReflectionRule().violations(in: $0, file: $1, converter: $2) },
    { NoDispatchQueueRule().violations(in: $0, file: $1, converter: $2) },
    { NoTopLevelFuncRule().violations(in: $0, file: $1, converter: $2) },
    { NoZeroParamFuncRule().violations(in: $0, file: $1, converter: $2) },
]
