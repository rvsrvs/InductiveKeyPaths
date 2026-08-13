import ExampleModels
import InductiveKeyPath
import KeyPathAlgebra
import TypeFamilies

// MARK: - Writable hops

private enum CompanyWritableHops {
    struct DivisionHop: DependentWritableHop {
        static var value: WritableKeyPath<Company, Division> {
            \Company.division
        }
    }

    struct RegionHop: DependentWritableHop {
        static var value: WritableKeyPath<Division, Region> {
            \Division.region
        }
    }

    struct HubHop: DependentWritableHop {
        static var value: WritableKeyPath<Region, Hub> {
            \Region.hub
        }
    }

    struct CityHop: DependentWritableHop {
        static var value: WritableKeyPath<Hub, String> {
            \Hub.city
        }
    }

    struct DepartmentHop: DependentWritableHop {
        static var value: WritableKeyPath<Hub, Department> {
            \Hub.department
        }
    }

    struct DepartmentNameHop: DependentWritableHop {
        static var value: WritableKeyPath<Department, String> {
            \Department.name
        }
    }

    struct TeamHop: DependentWritableHop {
        static var value: WritableKeyPath<Department, Team> {
            \Department.team
        }
    }

    struct TeamNameHop: DependentWritableHop {
        static var value: WritableKeyPath<Team, String> {
            \Team.name
        }
    }

    struct HeadcountHop: DependentWritableHop {
        static var value: WritableKeyPath<Team, Int> {
            \Team.headcount
        }
    }
}

private enum CompanyReadonlyHops {
    struct DivisionHop: DependentHop {
        static var value: KeyPath<Company, Division> {
            \Company.division
        }
    }

    struct RegionHop: DependentHop {
        static var value: KeyPath<Division, Region> {
            \Division.region
        }
    }

    struct HubHop: DependentHop {
        static var value: KeyPath<Region, Hub> {
            \Region.hub
        }
    }

    struct DepartmentHop: DependentHop {
        static var value: KeyPath<Hub, Department> {
            \Hub.department
        }
    }

    struct TeamHop: DependentHop {
        static var value: KeyPath<Department, Team> {
            \Department.team
        }
    }

    struct HeadcountHop: DependentHop {
        static var value: KeyPath<Team, Int> {
            \Team.headcount
        }
    }
}

// MARK: - runDeepChainExamples

private func makeHeadcountWritable() -> InductiveWritableKeyPath.Branch<
    Company, Division,
    InductiveWritableKeyPath.Branch<
        Division, Region,
        InductiveWritableKeyPath.Branch<
            Region, Hub,
            InductiveWritableKeyPath.Branch<
                Hub, Department,
                InductiveWritableKeyPath.Branch<Department, Team, InductiveWritableKeyPath.Leaf<Team, Int>>
            >
        >
    >
> {
    InductiveWritableKeyPath.branch(
        CompanyWritableHops.DivisionHop.self,
        tail: InductiveWritableKeyPath.branch(
            CompanyWritableHops.RegionHop.self,
            tail: InductiveWritableKeyPath.branch(
                CompanyWritableHops.HubHop.self,
                tail: InductiveWritableKeyPath.branch(
                    CompanyWritableHops.DepartmentHop.self,
                    tail: InductiveWritableKeyPath.branch(
                        CompanyWritableHops.TeamHop.self,
                        tail: InductiveWritableKeyPath.leaf(CompanyWritableHops.HeadcountHop.self)
                    )
                )
            )
        )
    )
}

private struct DeepChainWritablePaths {
    let division = InductiveWritableKeyPath.leaf(CompanyWritableHops.DivisionHop.self)
    let region = InductiveWritableKeyPath.branch(
        CompanyWritableHops.DivisionHop.self,
        tail: InductiveWritableKeyPath.leaf(CompanyWritableHops.RegionHop.self)
    )
    let hubCity = InductiveWritableKeyPath.branch(
        CompanyWritableHops.DivisionHop.self,
        tail: InductiveWritableKeyPath.branch(
            CompanyWritableHops.RegionHop.self,
            tail: InductiveWritableKeyPath.branch(
                CompanyWritableHops.HubHop.self,
                tail: InductiveWritableKeyPath.leaf(CompanyWritableHops.CityHop.self)
            )
        )
    )
    let deptName = InductiveWritableKeyPath.branch(
        CompanyWritableHops.DivisionHop.self,
        tail: InductiveWritableKeyPath.branch(
            CompanyWritableHops.RegionHop.self,
            tail: InductiveWritableKeyPath.branch(
                CompanyWritableHops.HubHop.self,
                tail: InductiveWritableKeyPath.branch(
                    CompanyWritableHops.DepartmentHop.self,
                    tail: InductiveWritableKeyPath.leaf(CompanyWritableHops.DepartmentNameHop.self)
                )
            )
        )
    )
    let headcount = makeHeadcountWritable()
    let teamName = InductiveWritableKeyPath.branch(
        CompanyWritableHops.DivisionHop.self,
        tail: InductiveWritableKeyPath.branch(
            CompanyWritableHops.RegionHop.self,
            tail: InductiveWritableKeyPath.branch(
                CompanyWritableHops.HubHop.self,
                tail: InductiveWritableKeyPath.branch(
                    CompanyWritableHops.DepartmentHop.self,
                    tail: InductiveWritableKeyPath.branch(
                        CompanyWritableHops.TeamHop.self,
                        tail: InductiveWritableKeyPath.leaf(CompanyWritableHops.TeamNameHop.self)
                    )
                )
            )
        )
    )
}

private func runDeepChainExamples_macroAndWritable(company: inout Company) {
    let paths = DeepChainWritablePaths()
    printDeepChainValues(company: company, paths: paths)
    company[keyPath: paths.headcount.keyPath] = 15
    print("After company[keyPath: headcount.keyPath] = 15:")
    print("  headcount → \(company[keyPath: paths.headcount.keyPath])")
    print()
    printDeepChainOrder(paths: paths)
}

private func printDeepChainValues(company: Company, paths: DeepChainWritablePaths) {
    let division = paths.division
    let region = paths.region
    let hubCity = paths.hubCity
    let deptName = paths.deptName
    let headcount = paths.headcount
    let teamName = paths.teamName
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
}

private func printDeepChainOrder(paths: DeepChainWritablePaths) {
    print("Partial order (lhs >=~ rhs means lhs is an ancestor path of rhs):")
    print("  division >=~ headcount: \(paths.division >=~ paths.headcount)")
    print("  region   >=~ headcount: \(paths.region >=~ paths.headcount)")
    print("  headcount >=~ division: \(paths.headcount >=~ paths.division)")
    print("  teamName >=~ headcount: \(paths.teamName >=~ paths.headcount)")
    print("  headcount >=~ teamName: \(paths.headcount >=~ paths.teamName)")
    print("  division >=~ teamName:  \(paths.division >=~ paths.teamName)")
    print()
}

private func runDeepChainExamples_comparison(company: Company) {
    let headcount_writable = makeHeadcountWritable()
    let headcount_ro = InductiveKeyPath.branch(
        CompanyReadonlyHops.DivisionHop.self,
        tail: InductiveKeyPath.branch(
            CompanyReadonlyHops.RegionHop.self,
            tail: InductiveKeyPath.branch(
                CompanyReadonlyHops.HubHop.self,
                tail: InductiveKeyPath.branch(
                    CompanyReadonlyHops.DepartmentHop.self,
                    tail: InductiveKeyPath.branch(
                        CompanyReadonlyHops.TeamHop.self,
                        tail: InductiveKeyPath.leaf(CompanyReadonlyHops.HeadcountHop.self)
                    )
                )
            )
        )
    )
    let headcount_stdlib: WritableKeyPath<Company, Int> = \Company.division.region.hub.department.team.headcount
    print("#inductiveWritable vs #inductive — same value, same interned hop-ID sequence:")
    print("  writable result: \(company[keyPath: headcount_writable.keyPath])")
    print("  #inductive (read-only) ~= #inductiveWritable: \(headcount_ro ~= headcount_writable)")
    print()
    print("WritableKeyPath<Company, Int> erases all intermediate types:")
    print("  stdlib result: \(company[keyPath: headcount_stdlib])")
    print("  macro type:    InductiveWritableKeyPath.Branch<...> — 5 intermediate types preserved")
    print("  stdlib type:   WritableKeyPath<Company, Int> — no trace of Division…Team")
    print()
}

/// Demonstrates deep multi-hop paths using `leaf(_:)`/`branch(_:tail:)` factories
/// (the same spine `#inductiveWritable` expands to).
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
