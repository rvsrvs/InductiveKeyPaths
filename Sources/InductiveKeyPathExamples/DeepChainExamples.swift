import InductiveKeyPath

/// Demonstrates #inductive on paths with 5 and 6 components.
///
/// The macro's code generator uses a uniform recursive strategy: for chains of
/// 1 component it emits a leaf call; for 2 components a direct 2-arg call; for
/// 3 or more it emits the first 2 key paths plus a recursively nested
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

    // 4-hop path — Company → Division → Region → Hub → String
    // Macro emits: InductiveKeyPath(\Company.division, \.region, \.hub, \.city)
    let hubCity: InductiveKeyPath<Company, Division, String> =
        #inductive(\Company.division.region.hub.city)

    print("4-hop  \\Company.division.region.hub.city")
    print("  Value: \(company[keyPath: hubCity.keyPath])")
    print("  Components: \(hubCity.componentKeyPaths.count)")
    print()

    // 5-hop path — Company → Division → Region → Hub → Department → String
    // Macro emits: InductiveKeyPath(\Company.division, \.region, InductiveKeyPath(\.hub, \.department, InductiveKeyPath(keyPath: \.name)))
    let deptName: InductiveKeyPath<Company, Division, String> =
        #inductive(\Company.division.region.hub.department.name)

    print("5-hop  \\Company.division.region.hub.department.name")
    print("  Value: \(company[keyPath: deptName.keyPath])")
    print("  Components: \(deptName.componentKeyPaths.count)")
    print()

    // 6-hop path — three nested levels, the innermost a 2-arg call.
    // Macro emits:
    //   InductiveKeyPath(
    //     \Company.division, \.region,
    //     InductiveKeyPath(\.hub, \.department,
    //       InductiveKeyPath(\.team, \.headcount))
    //   )
    let headcount: InductiveKeyPath<Company, Division, Int> =
        #inductive(\Company.division.region.hub.department.team.headcount)

    print("6-hop  \\Company.division.region.hub.department.team.headcount")
    print("  Value: \(company[keyPath: headcount.keyPath])")
    print("  Components: \(headcount.componentKeyPaths.count)")
    print()

    // componentKeyPaths for the 6-hop path — full structural breakdown.
    print("componentKeyPaths breakdown for the 6-hop path:")
    for (i, kp) in headcount.componentKeyPaths.enumerated() {
        print("  [\(i)]: \(kp)")
    }
    print()

    // Partial order works correctly across all depths.
    let division:   InductiveKeyPath<Company, Never, Division>  = #inductive(\Company.division)
    let region:     InductiveKeyPath<Company, Division, Region> = #inductive(\Company.division.region)
    let teamName:   InductiveKeyPath<Company, Division, String> =
        #inductive(\Company.division.region.hub.department.team.name)

    print("Partial order on deep chains:")
    print("  division >= headcount:  \(division >= headcount)")   // true — ancestor
    print("  region   >= headcount:  \(region   >= headcount)")   // true — ancestor
    print("  headcount >= division:  \(headcount >= division)")   // false — descendant
    print("  teamName >= headcount:  \(teamName >= headcount)")   // false — sibling
    print("  headcount >= teamName:  \(headcount >= teamName)")   // false — sibling
    print("  division >= teamName:   \(division >= teamName)")    // true — common ancestor
    print()

    // Equality — same component sequence means equal, regardless of how constructed.
    let headcountManual = InductiveKeyPath(
        \Company.division,
        \Division.region,
        InductiveKeyPath(
            \Region.hub,
            \Hub.department,
            InductiveKeyPath(\Department.team, \Team.headcount)
        )
    )
    print("Manual construction equals #inductive expansion:")
    print("  headcount == headcountManual: \(headcount == headcountManual)")
    print()
}
