// MARK: - Enterprise Org Hierarchy

public struct Company {
    public var name: String
    public var division: Division
}

public struct Division {
    public var name: String
    public var region: Region
}

public struct Region {
    public var name: String
    public var hub: Hub
}

public struct Hub {
    public var city: String
    public var department: Department
}

public struct Department {
    public var name: String
    public var team: Team
}

public struct Team {
    public var name: String
    public var headcount: Int
}
