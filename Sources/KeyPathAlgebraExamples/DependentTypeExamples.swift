//
//  DependentTypeExamples.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 6/29/26.
//

import ExampleModels
import KeyPathAlgebra

// MARK: - @Lens examples

//
// The @Lens macro generates a single DependentTypes conformance from a
// key-path attribute. `D` is the concrete GADT type — InductiveKeyPath.Leaf
// for single-hop paths, or InductiveKeyPath.Branch<Root, Next, Tail> for
// multi-hop paths. No nested struct hierarchy is generated.
//
// Two equivalent syntactic forms are accepted:
//
//   Rooted form  — root type written inline in the key path literal:
//       @Lens(keyPath: \Company.division.region.hub)
//
//   Generic form — root type as a type argument, relative key path:
//       @Lens<Company>(keyPath: \.division.region.hub)

/// CompanyDivisionRegionHub.value is a 3-hop InductiveKeyPath.Branch GADT
/// encoding the full \Company.division.region.hub path.
@Lens(keyPath: \Company.division.region.hub)
public struct CompanyDivisionRegionHub {}

/// Generic form: root type supplied as a type argument; relative key path used.
@Lens<Company>(keyPath: \.division.region.hub.department.team.headcount)
public struct CompanyToTeamHeadcount {}

// MARK: -

public func runDependentTypeExamples() {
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
    print("=== @Lens Dependent Type Examples ===")
    print()

    // value is a GADT (InductiveKeyPath.Branch/Leaf). Use .keyPath for direct traversal.
    print("GADT component names:")
    print("  CompanyDivisionRegionHub components: \(CompanyDivisionRegionHub.value.componentKeyPaths)")
    print()

    print("Key-path reads via .keyPath on GADT value:")
    print("  3-hop  CompanyDivisionRegionHub  → \(company[keyPath: CompanyDivisionRegionHub.value.keyPath].city)")
    print("  6-hop  TeamHeadcount → \(company[keyPath: CompanyToTeamHeadcount.value.keyPath])")
    print()

    // D is the GADT type inferred from static let value.
    print("Inductive structure (D type):")
    print("  CompanyDivisionRegionHub.D = \(CompanyDivisionRegionHub.D.self)")
    print()
}
