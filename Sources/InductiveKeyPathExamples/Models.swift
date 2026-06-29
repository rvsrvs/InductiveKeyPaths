import InductiveKeyPath

// MARK: - Blog Platform Domain

struct Blog {
    var name: String
    var owner: Author
    var featured: Post
}

struct Author {
    var displayName: String
    var profile: AuthorProfile
    var stats: AuthorStats
}

struct AuthorProfile {
    var bio: String
    var contact: ContactInfo
}

struct ContactInfo {
    var email: String
    var handle: String
}

struct AuthorStats {
    var followers: Int
    var totalViews: Int
}

struct Post {
    var title: String
    var engagement: Engagement
    var wordCount: Int
}

struct Engagement {
    var views: Int
    var likes: Int
    var shares: Int
}

// MARK: - Enterprise Org Hierarchy (used for deep-chain examples)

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
