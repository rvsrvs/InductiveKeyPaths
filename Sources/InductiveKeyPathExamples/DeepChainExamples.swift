import ExampleModels
import InductiveKeyPath
import KeyPathAlgebra

/// A namespace struct that collects deep-chain path constants using #inductiveDecl.
///
/// #inductiveDecl works at type-member scope — the only context where Swift 6's
/// @freestanding(declaration, names: arbitrary) resolves introduced names.
/// In function bodies or at global scope, use `let x = #inductive(...)` instead.
private struct DeepChainPaths {
    let hubCity = #inductive(\Company.division.region.hub.city)
    let deptName = #inductive(\Company.division.region.hub.department.name)
    let headcount = #inductive(\Company.division.region.hub.department.team.headcount)
    let division = #inductive(\Company.division)
    let region = #inductive(\Company.division.region)
    let teamName = #inductive(\Company.division.region.hub.department.team.name)
}

/// Demonstrates #inductiveDecl and #inductive on paths with 5 and 6 components.
///
/// The macro's code generator uses a uniform recursive strategy: for chains of
/// 1 component it emits a leaf call; for 2 components a direct 2-arg call; for
/// 3 or more it prepends the first key path around a recursively nested
/// InductiveKeyPath tail.  These examples confirm that componentKeyPaths and
/// the partial order work correctly at any depth.
public func runDeepChainExamples() {
    print("=== Deep Chain Examples ===")
    print()

    let company = Company(
        name: "Acme Corp",
        division: Division(
            name: "Engineering",
            region: Region(
                name: "APAC",
                hub: Hub(
                    city: "Singapore",
                    department: Department(
                        name: "Platform",
                        team: Team(name: "Core", headcount: 12)
                    )
                )
            )
        )
    )

    let p = DeepChainPaths()

    // 4-hop path — Company → Division → Region → Hub → String
    print("4-hop  \\Company.division.region.hub.city")
    print("  Value: \(company[keyPath: p.hubCity.keyPath])")
    print("  Components: \(p.hubCity.componentKeyPaths.count)")
    print()

    // 5-hop path — Company → Division → Region → Hub → Department → String
    print("5-hop  \\Company.division.region.hub.department.name")
    print("  Value: \(company[keyPath: p.deptName.keyPath])")
    print("  Components: \(p.deptName.componentKeyPaths.count)")
    print()

    // 6-hop path — six nested levels, the innermost a 2-arg call.
    print("6-hop  \\Company.division.region.hub.department.team.headcount")
    print("  Value: \(company[keyPath: p.headcount.keyPath])")
    print("  Components: \(p.headcount.componentKeyPaths.count)")
    print()

    // componentKeyPaths for the 6-hop path — full structural breakdown.
    print("componentKeyPaths breakdown for the 6-hop path:")
    for (i, kp) in p.headcount.componentKeyPaths.enumerated() {
        print("  [\(i)]: \(kp)")
    }
    print()

    // Partial order works correctly across all depths.
    print("Partial order on deep chains:")
    print("  division >= headcount:  \(p.division >= p.headcount)") // true — ancestor
    print("  region   >= headcount:  \(p.region >= p.headcount)") // true — ancestor
    print("  headcount >= division:  \(p.headcount >= p.division)") // false — descendant
    print("  teamName >= headcount:  \(p.teamName >= p.headcount)") // false — sibling
    print("  headcount >= teamName:  \(p.headcount >= p.teamName)") // false — sibling
    print("  division >= teamName:   \(p.division >= p.teamName)") // true — common ancestor
    print()

    // Equality — same component sequence means equal, regardless of how constructed.
    let headcountManual = InductiveKeyPath(
        \Company.division, name: "division",
        InductiveKeyPath(
            \Division.region, name: "region",
            InductiveKeyPath(
                \Region.hub, name: "hub",
                InductiveKeyPath(
                    \Hub.department, name: "department",
                    InductiveKeyPath(\Department.team, name: "team", \Team.headcount, name: "headcount")
                )
            )
        )
    )
    print("Manual construction equals #inductiveDecl expansion:")
    print("  headcount == headcountManual: \(p.headcount == headcountManual)")
    print()
}
