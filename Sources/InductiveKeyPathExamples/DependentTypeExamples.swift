//
//  DependentTypeExamples.swift
//  InductiveKeyPath
//
//  Created by Van Simmons on 6/29/26.
//

@_spi(Internals) import InductiveKeyPath

// Static form: paths are type-level constants, accessible as CompanyPaths.hubCity
// without ever constructing an instance.
public struct HubCity: DependentTypes {
    #keypath("value", \Company.division.region.hub.city, access: .public, static: true)
    //public static let value = InductiveKeyPath(\Company.division, InductiveKeyPath(\.region, InductiveKeyPath(\.hub, \.city)))
    var next: D.Next.Type { D.Next.self }
}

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

    print("=== Dependent Type Examples ===")
    print()

    // Static paths are accessed directly on the type — no instance needed.
    print("Static paths via CompanyPaths (no instance required):")
    print("  hubCity:   \(company[keyPath: HubCity.value.keyPath])")
    print()

    // Instance paths require construction but otherwise behave identically.
    let p = HubCity()
    print("Instance paths via DependentTypePaths:")
    print("  hubCity:   \(company[keyPath: HubCity.value.keyPath])")
    print()

    // Both forms produce equal InductiveKeyPath values.
    print("Static and instance paths are equal:")
    print("  hubCity equal:   \(HubCity.value == p.value)")
    print()

    // Both forms produce equal InductiveKeyPath values.
    print("Base Type")
    print("  D equal:   \(HubCity.D.self)")
    print("  D.Next equal:   \(HubCity.D.Next.self)")
    print()
}
