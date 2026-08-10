import Foundation
import SwiftProjectRulesCore

let args = Array(CommandLine.arguments.dropFirst())
if args.isEmpty || args.first == "--help" {
    print("Usage: SwiftProjectRules <path> [<path> ...]")
    print("Checks Swift files against project-specific coding standards.")
    print("Exits 0 when clean, 1 when violations are found.")
    exit(args.isEmpty ? 1 : 0)
}

let paths = LintRunner.collectSwiftFiles(at: args)
if paths.isEmpty {
    fputs("No Swift files found at the given path(s).\n", stderr)
    exit(0)
}

let runner = LintRunner(rules: allRules)
let violations = runner.run(on: paths)

if violations.isEmpty {
    print("No project-rule violations found.")
    exit(0)
} else {
    for v in violations {
        print(v.reportString)
        print()
    }
    fputs("\(violations.count) violation(s) found.\n", stderr)
    exit(1)
}
