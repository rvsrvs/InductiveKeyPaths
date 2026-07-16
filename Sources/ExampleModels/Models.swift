import Foundation
import InductiveCasePath
import KeyPathAlgebra

// MARK: - Enterprise Org Hierarchy

public struct Company: Sendable {
    public var name: String
    public var division: Division
    public init(name: String, division: Division) {
        self.name = name
        self.division = division
    }
}

public struct Division: Sendable {
    public var name: String
    public var region: Region
    public init(name: String, region: Region) {
        self.name = name
        self.region = region
    }
}

public struct Region: Sendable {
    public var name: String
    public var hub: Hub
    public init(name: String, hub: Hub) {
        self.name = name
        self.hub = hub
    }
}

public struct Hub: Sendable {
    public var city: String
    public var department: Department
    public init(city: String, department: Department) {
        self.city = city
        self.department = department
    }
}

public struct Department: Sendable {
    public var name: String
    public var team: Team
    public init(name: String, team: Team) {
        self.name = name
        self.team = team
    }
}

public struct Team: Sendable {
    public var name: String
    public var headcount: Int
    public init(name: String, headcount: Int) {
        self.name = name
        self.headcount = headcount
    }
}

// MARK: - Example Enums (Plan 2 — Phase 5)

/// A network error demonstrating single-value and multi-value cases.
/// Single-value: timeout, notFound. Multi-value: serverError.
@Prism
public enum NetworkError: Error, Sendable {
    case timeout(Duration)
    case notFound(URL)
    case serverError(Int, String) // multi-value: tuple payload
}

/// An org unit demonstrating single-value, zero-value, and string cases.
@Prism
public enum OrgUnit: Sendable {
    case division(Division) // single-value (struct)
    case contractor(String) // single-value (String)
    case inactive // zero-value (Void)
}
