import ExampleModels
import InductiveKeyPath
import KeyPathAlgebra

private struct DeepChainPaths {
    let hubCity = #inductive(\Company.division.region.hub.city)
    let deptName = #inductive(\Company.division.region.hub.department.name)
    let headcount = #inductive(\Company.division.region.hub.department.team.headcount)
    let division = #inductive(\Company.division)
    let region = #inductive(\Company.division.region)
    let teamName = #inductive(\Company.division.region.hub.department.team.name)
}

/// Demonstrates #inductive on paths with 5 and 6 components.
///
/// The macro's code generator uses a uniform recursive strategy: for chains of
/// 1 component it emits a leaf call; for 2 or more components it prepends the
/// first key path around a recursively nested InductiveKeyPath.Branch tail.
/// These examples confirm that componentKeyPaths and the partial order work
/// correctly at any depth.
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

    // 6-hop path — six nested levels.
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

    // Extensional equality — same component sequence means ~=, regardless of how constructed.
    let headcountManual = InductiveKeyPath.Branch(
        step: \Company.division, name: "division",
        tail: InductiveKeyPath.Branch(
            step: \Division.region, name: "region",
            tail: InductiveKeyPath.Branch(
                step: \Region.hub, name: "hub",
                tail: InductiveKeyPath.Branch(
                    step: \Hub.department, name: "department",
                    tail: InductiveKeyPath.Branch(
                        step: \Department.team, name: "team",
                        tail: InductiveKeyPath.Leaf(step: \Team.headcount, name: "headcount")
                    )
                )
            )
        )
    )
    print("Manual construction equals #inductive expansion (extensional):")
    print("  headcount ~= headcountManual: \(p.headcount ~= headcountManual)")
    print()
}
