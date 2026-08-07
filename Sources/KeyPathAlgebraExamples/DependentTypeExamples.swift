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
/// encoding the full \Company.division.region.hub path. Read-only intent (path algebra +
/// navigation), so it opts out of the writable default with `readOnly: true`.
@Lens(keyPath: \Company.division.region.hub, readOnly: true)
public struct CompanyDivisionRegionHub {}

/// Generic form: root type supplied as a type argument; relative key path used.
@Lens<Company>(keyPath: \.division.region.hub.department.team.headcount, readOnly: true)
public struct CompanyToTeamHeadcount {}

/// Writable-by-default `@Lens`: its `value` is an InductiveWritableKeyPath.Branch lens over
/// \Company.division.region.hub (every hop is a `var`), exercised via get/set/modify below.
@Lens(keyPath: \Company.division.region.hub)
public struct WritableCompanyHub {}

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
    // Phase 3: components is now a HopSequence value, not [String].
    let hub3hop = CompanyDivisionRegionHub.value
    print("GADT component reflexivity check (Phase 3):")
    print("  CompanyDivisionRegionHub.components.isPrefixOf(self): \(hub3hop.components.isPrefixOf(hub3hop.components))")
    print()

    print("Key-path reads via .keyPath on GADT value:")
    print("  3-hop  CompanyDivisionRegionHub  → \(company[keyPath: CompanyDivisionRegionHub.value.keyPath].city)")
    print("  6-hop  TeamHeadcount → \(company[keyPath: CompanyToTeamHeadcount.value.keyPath])")
    print()

    // D is the GADT type inferred from static let value.
    print("Inductive structure (D type):")
    print("  CompanyDivisionRegionHub.D = \(CompanyDivisionRegionHub.D.self)")
    print()

    // Writable lens demo — WritableCompanyHub.value is an InductiveWritableKeyPath lens over
    // \Company.division.region.hub, exercised via get / set / modify.
    print("=== @Lens Writable Lens Demo (get / set / modify) ===")
    print()
    let lens = WritableCompanyHub.value
    var mutableCompany = company
    print("get:")
    print("  hub.city = \(lens.get(mutableCompany).city)")
    lens.set(&mutableCompany, to: Hub(city: "Tokyo", department: mutableCompany.division.region.hub.department))
    print("set to Tokyo:")
    print("  hub.city = \(lens.get(mutableCompany).city)")
    lens.modify(&mutableCompany) { $0.city = $0.city.uppercased() }
    print("modify uppercased:")
    print("  hub.city = \(lens.get(mutableCompany).city)")
    print()
}
