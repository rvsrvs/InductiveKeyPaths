import Foundation

/// What a `Path` root denotes in the *emitted* file. The grammar checker has already proved every
/// root is bound; this is only about how each host spells the binding.
enum RootKind {
    /// A declared `args` entry. Both hosts bind it to a local of the same name.
    case argument
    /// A step whose host value is an agent result. Rhai wraps those in `#{ success, output }`,
    /// so a field read goes through `.output`; the Claude host returns the value directly.
    case agentResult
    /// A `foreach` binding, or a step result that is not an agent call.
    case plain
}

/// The roots in scope at the point a printer is rendering. Built once by the walker.
struct NameScope {
    private var kinds: [String: RootKind] = [:]

    mutating func declare(_ name: String, as kind: RootKind) {
        kinds[name] = kind
    }

    func kind(of root: String) -> RootKind {
        kinds[root] ?? .plain
    }
}

extension String {
    /// `writeLabel` → `write_label`; an already-snake id is unchanged. Used for the Rhai schema
    /// binding names, and (upper-cased) for the JavaScript ones.
    var snakeCased: String {
        var result = ""
        for character in self {
            if character.isUppercase, !result.isEmpty, result.last != "_" {
                result.append("_")
            }
            result.append(contentsOf: character.lowercased())
        }
        return result
    }
}

/// Indent a block by one level of the given unit, leaving blank lines blank.
func indented(_ lines: [String], by unit: String) -> [String] {
    lines.map { $0.isEmpty ? $0 : unit + $0 }
}
