import ExampleModels
import InductiveKeyPath
import KeyPathAlgebra
import TypeFamilies

// MARK: - Hop token enums for DeepChainExamples

//
// `@Lens` would generate these as extension members; because Company/Division/etc. are
// plain structs without `@Lens`, we declare the tokens file-privately here.
// They are in scope for both the `#inductiveWritable` calls below and the manual
// construction in the side-by-side comparison so the two forms share the same hop-identity tokens.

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

// MARK: - runDeepChainExamples

private func runDeepChainExamples_macroAndWritable(company: inout Company) {
    let division = #inductiveWritable(\Company.division)
    let region = #inductiveWritable(\Company.division.region)
    let hubCity = #inductiveWritable(\Company.division.region.hub.city)
    let deptName = #inductiveWritable(\Company.division.region.hub.department.name)
    let headcount = #inductiveWritable(\Company.division.region.hub.department.team.headcount)
    let teamName = #inductiveWritable(\Company.division.region.hub.department.team.name)

    print("#inductiveWritable — value access:")
    print(
        "  1-hop \\Company.division                                       → \(company[keyPath: division.keyPath].name)"
    )
    print("  2-hop \\Company.division.region                                → \(company[keyPath: region.keyPath].name)")
    print("  4-hop \\Company.division.region.hub.city                       → \(company[keyPath: hubCity.keyPath])")
    print("  5-hop \\Company.division.region.hub.department.name            → \(company[keyPath: deptName.keyPath])")
    print("  6-hop \\Company.division.region.hub.department.team.headcount  → \(company[keyPath: headcount.keyPath])")
    print("  6-hop \\Company.division.region.hub.department.team.name       → \(company[keyPath: teamName.keyPath])")
    print()

    company[keyPath: headcount.keyPath] = 15
    print("After company[keyPath: headcount.keyPath] = 15:")
    print("  headcount → \(company[keyPath: headcount.keyPath])")
    print()

    print("Partial order (lhs >=~ rhs means lhs is an ancestor path of rhs):")
    print("  division >=~ headcount: \(division >=~ headcount)") // true — ancestor
    print("  region   >=~ headcount: \(region >=~ headcount)") // true — ancestor
    print("  headcount >=~ division: \(headcount >=~ division)") // false — descendant
    print("  teamName >=~ headcount: \(teamName >=~ headcount)") // false — sibling leaf
    print("  headcount >=~ teamName: \(headcount >=~ teamName)") // false — sibling leaf
    print("  division >=~ teamName:  \(division >=~ teamName)") // true — common ancestor
    print()
}

private func runDeepChainExamples_comparison(company: Company) {
    // `#inductiveWritable(\Company.division.region.hub.department.team.headcount)`
    // expands to the Branch/Leaf tree below. Both produce the same value and the
    // same hop-ID sequence. Cross-family ~= confirms: a read-only #inductive path
    // and a writable manual path with the same hop sequence are extensionally equal.
    let headcount_manual = InductiveWritableKeyPath.Branch(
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
    let headcount_ro = #inductive(\Company.division.region.hub.department.team.headcount)
    let headcount_stdlib: WritableKeyPath<Company, Int> = \Company.division.region.hub.department.team.headcount
    print("#inductiveWritable vs manual construction — same value, same hop-ID sequence:")
    print("  manual result: \(company[keyPath: headcount_manual.keyPath])")
    print("  #inductive (read-only) ~= manual (writable): \(headcount_ro ~= headcount_manual)")
    print()
    print("WritableKeyPath<Company, Int> erases all intermediate types:")
    print("  stdlib result: \(company[keyPath: headcount_stdlib])")
    print("  macro type:    InductiveWritableKeyPath.Branch<...> — 5 intermediate types preserved")
    print("  stdlib type:   WritableKeyPath<Company, Int> — no trace of Division…Team")
    print()
}

/// Demonstrates deep multi-hop paths using `#inductiveWritable` and the equivalent
/// manual GADT construction side-by-side.
///
/// The six paths cover 1–6 hops through the Company → Division → Region → Hub →
/// Department → Team hierarchy. Each `#inductiveWritable(...)` call is the idiomatic
/// way to construct a path: one expression, no intermediate type names required.
/// The macro expands to an IIFE closure emitting local `_H{n}: DependentWritableHop`
/// structs; the Swift type-checker threads intermediate types through the chain.
///
/// A stdlib `WritableKeyPath<Company, …>` reaches the same leaf value but its type
/// carries no trace of the intermediate types. The inductive path retains hop identity
/// so structural operations — prefix order, extensional equality — remain well-defined.
public func runDeepChainExamples() {
    print("=== Deep Chain Examples ===")
    print()

    var company = Company(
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

    runDeepChainExamples_macroAndWritable(company: &company)
    runDeepChainExamples_comparison(company: company)
}
