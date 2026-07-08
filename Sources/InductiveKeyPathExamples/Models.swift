import KeyPathAlgebra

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
