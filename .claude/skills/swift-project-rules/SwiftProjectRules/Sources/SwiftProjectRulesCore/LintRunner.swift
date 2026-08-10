import Foundation
import SwiftParser
import SwiftSyntax

public struct LintRunner {
    /// Store rules as closures to avoid existential `any LintRule` in the stored property.
    private let ruleRunners: [(SourceFileSyntax, String, SourceLocationConverter) -> [Violation]]

    public typealias RuleRunner = (SourceFileSyntax, String, SourceLocationConverter) -> [Violation]

    public init(rules: [RuleRunner]) {
        self.ruleRunners = rules
    }

    public func run(on paths: [String]) -> [Violation] {
        var allViolations: [Violation] = []
        for path in paths {
            guard let source = try? String(contentsOfFile: path, encoding: .utf8) else {
                fputs("warning: could not read \(path)\n", stderr)
                continue
            }
            let tree = Parser.parse(source: source)
            let converter = SourceLocationConverter(fileName: path, tree: tree)
            for runner in ruleRunners {
                allViolations += runner(tree, path, converter)
            }
        }
        return allViolations.sorted { lhs, rhs in
            if lhs.file != rhs.file {
                return lhs.file < rhs.file
            }
            if lhs.line != rhs.line {
                return lhs.line < rhs.line
            }
            return lhs.column < rhs.column
        }
    }
}

extension LintRunner {
    public static func collectSwiftFiles(at paths: [String]) -> [String] {
        var result: [String] = []
        let fm = FileManager.default
        for path in paths {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: path, isDirectory: &isDir) else { continue }
            if isDir.boolValue {
                guard let enumerator = fm.enumerator(atPath: path) else { continue }
                for case let name as String in enumerator where name.hasSuffix(".swift") {
                    result.append(URL(fileURLWithPath: path).appendingPathComponent(name).path)
                }
            } else if path.hasSuffix(".swift") {
                result.append(path)
            }
        }
        return result.sorted()
    }
}
