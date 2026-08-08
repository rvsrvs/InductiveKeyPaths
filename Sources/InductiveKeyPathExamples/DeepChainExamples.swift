import ExampleModels
import InductiveKeyPath
import KeyPathAlgebra
import TypeFamilies

// MARK: - Hop token enums for DeepChainExamples

//
// Phase 3: `@Lens` would generate these as extension members; because Company/Division/etc. are
// plain structs without `@Lens`, we declare the tokens locally (file-private) instead.

private extension Company {
    enum DivisionHop {}
}

private extension Division {
    enum RegionHop {}
}

private extension Region {
    enum HubHop {}
}

private extension Hub {
    enum CityHop {}
    enum DepartmentHop {}
}

private extension Department {
    enum NameHop {}
    enum TeamHop {}
}

private extension Team {
    enum NameHop {}
    enum HeadcountHop {}
}

// MARK: - DeepChainPaths

private struct DeepChainPaths {
    // 4-hop: Company → Division → Region → Hub → String
    let hubCity = InductiveWritableKeyPath.Branch(
        step: \Company.division, hopID: PathHopID(Company.DivisionHop.self),
        tail: InductiveWritableKeyPath.Branch(
            step: \.region, hopID: PathHopID(Division.RegionHop.self),
            tail: InductiveWritableKeyPath.Branch(
                step: \.hub, hopID: PathHopID(Region.HubHop.self),
                tail: InductiveWritableKeyPath.Leaf(
                    step: \.city, hopID: PathHopID(Hub.CityHop.self)
                )
            )
        )
    )

    // 5-hop: Company → Division → Region → Hub → Department → String
    let deptName = InductiveWritableKeyPath.Branch(
        step: \Company.division, hopID: PathHopID(Company.DivisionHop.self),
        tail: InductiveWritableKeyPath.Branch(
            step: \.region, hopID: PathHopID(Division.RegionHop.self),
            tail: InductiveWritableKeyPath.Branch(
                step: \.hub, hopID: PathHopID(Region.HubHop.self),
                tail: InductiveWritableKeyPath.Branch(
                    step: \.department, hopID: PathHopID(Hub.DepartmentHop.self),
                    tail: InductiveWritableKeyPath.Leaf(
                        step: \.name, hopID: PathHopID(Department.NameHop.self)
                    )
                )
            )
        )
    )

    // 6-hop: Company → Division → Region → Hub → Department → Team → Int
    let headcount = InductiveWritableKeyPath.Branch(
        step: \Company.division, hopID: PathHopID(Company.DivisionHop.self),
        tail: InductiveWritableKeyPath.Branch(
            step: \.region, hopID: PathHopID(Division.RegionHop.self),
            tail: InductiveWritableKeyPath.Branch(
                step: \.hub, hopID: PathHopID(Region.HubHop.self),
                tail: InductiveWritableKeyPath.Branch(
                    step: \.department, hopID: PathHopID(Hub.DepartmentHop.self),
                    tail: InductiveWritableKeyPath.Branch(
                        step: \.team, hopID: PathHopID(Department.TeamHop.self),
                        tail: InductiveWritableKeyPath.Leaf(
                            step: \.headcount, hopID: PathHopID(Team.HeadcountHop.self)
                        )
                    )
                )
            )
        )
    )

    // 1-hop: Company → Division
    let division = InductiveWritableKeyPath.Leaf(
        step: \Company.division, hopID: PathHopID(Company.DivisionHop.self)
    )

    // 2-hop: Company → Division → Region
    let region = InductiveWritableKeyPath.Branch(
        step: \Company.division, hopID: PathHopID(Company.DivisionHop.self),
        tail: InductiveWritableKeyPath.Leaf(
            step: \.region, hopID: PathHopID(Division.RegionHop.self)
        )
    )

    // 6-hop: Company → Division → Region → Hub → Department → Team → String
    let teamName = InductiveWritableKeyPath.Branch(
        step: \Company.division, hopID: PathHopID(Company.DivisionHop.self),
        tail: InductiveWritableKeyPath.Branch(
            step: \.region, hopID: PathHopID(Division.RegionHop.self),
            tail: InductiveWritableKeyPath.Branch(
                step: \.hub, hopID: PathHopID(Region.HubHop.self),
                tail: InductiveWritableKeyPath.Branch(
                    step: \.department, hopID: PathHopID(Hub.DepartmentHop.self),
                    tail: InductiveWritableKeyPath.Branch(
                        step: \.team, hopID: PathHopID(Department.TeamHop.self),
                        tail: InductiveWritableKeyPath.Leaf(
                            step: \.name, hopID: PathHopID(Team.NameHop.self)
                        )
                    )
                )
            )
        )
    )
}

/// Demonstrates paths with 4, 5, and 6 components, constructed directly.
///
/// Phase 3: `#inductive` is replaced by direct GADT construction using locally-scoped
/// `XxxHop` token enums. `componentKeyPaths` ([String]) checks are replaced by
/// `components.isPrefixOf` and `isSuperpath`/`isSubpath`.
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
    print("  components.isPrefixOf(self): \(p.hubCity.components.isPrefixOf(p.hubCity.components))")
    print()

    // 5-hop path — Company → Division → Region → Hub → Department → String
    print("5-hop  \\Company.division.region.hub.department.name")
    print("  Value: \(company[keyPath: p.deptName.keyPath])")
    print("  components.isPrefixOf(self): \(p.deptName.components.isPrefixOf(p.deptName.components))")
    print()

    // 6-hop path — six nested levels.
    print("6-hop  \\Company.division.region.hub.department.team.headcount")
    print("  Value: \(company[keyPath: p.headcount.keyPath])")
    print("  components.isPrefixOf(self): \(p.headcount.components.isPrefixOf(p.headcount.components))")
    print()

    // Partial order works correctly across all depths.
    print("Partial order on deep chains:")
    print("  division >=~ headcount:  \(p.division >=~ p.headcount)") // true — ancestor
    print("  region   >=~ headcount:  \(p.region >=~ p.headcount)") // true — ancestor
    print("  headcount >=~ division:  \(p.headcount >=~ p.division)") // false — descendant
    print("  teamName >=~ headcount:  \(p.teamName >=~ p.headcount)") // false — sibling
    print("  headcount >=~ teamName:  \(p.headcount >=~ p.teamName)") // false — sibling
    print("  division >=~ teamName:   \(p.division >=~ p.teamName)") // true — common ancestor
    print()

    // Extensional equality — same component sequence means ~=, regardless of how constructed.
    let headcountAlso = InductiveWritableKeyPath.Branch(
        step: \Company.division, hopID: PathHopID(Company.DivisionHop.self),
        tail: InductiveWritableKeyPath.Branch(
            step: \.region, hopID: PathHopID(Division.RegionHop.self),
            tail: InductiveWritableKeyPath.Branch(
                step: \.hub, hopID: PathHopID(Region.HubHop.self),
                tail: InductiveWritableKeyPath.Branch(
                    step: \.department, hopID: PathHopID(Hub.DepartmentHop.self),
                    tail: InductiveWritableKeyPath.Branch(
                        step: \.team, hopID: PathHopID(Department.TeamHop.self),
                        tail: InductiveWritableKeyPath.Leaf(
                            step: \.headcount, hopID: PathHopID(Team.HeadcountHop.self)
                        )
                    )
                )
            )
        )
    )
    print("Two directly-constructed copies of the same path are extensionally equal:")
    print("  headcount ~= headcountAlso: \(p.headcount ~= headcountAlso)")
    print()
}
