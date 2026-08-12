import TypeFamilies

// MARK: - DependentHop conformers for InductiveKeyPathExamples

//
// `#inductive` expands to `any Induction` at its declared return type, so algebra
// operators (`~=`, `>=~`) and `Branch<Root, Next, …>` parameters need the
// `leaf(_:)`/`branch(_:tail:)` factories over these metatypes.

// MARK: - Blog hops

extension Blog {
    struct IdentityHop: DependentHop {
        static var value: KeyPath<Blog, Blog> {
            \Blog.self
        }
    }

    struct NameHop: DependentHop {
        static var value: KeyPath<Blog, String> {
            \Blog.name
        }
    }

    struct OwnerHop: DependentHop {
        static var value: KeyPath<Blog, Author> {
            \Blog.owner
        }
    }

    struct FeaturedHop: DependentHop {
        static var value: KeyPath<Blog, Post> {
            \Blog.featured
        }
    }
}

// MARK: - Author hops

extension Author {
    struct DisplayNameHop: DependentHop {
        static var value: KeyPath<Author, String> {
            \Author.displayName
        }
    }

    struct ProfileHop: DependentHop {
        static var value: KeyPath<Author, AuthorProfile> {
            \Author.profile
        }
    }

    struct StatsHop: DependentHop {
        static var value: KeyPath<Author, AuthorStats> {
            \Author.stats
        }
    }
}

// MARK: - AuthorProfile hops

extension AuthorProfile {
    struct IdentityHop: DependentHop {
        static var value: KeyPath<AuthorProfile, AuthorProfile> {
            \AuthorProfile.self
        }
    }

    struct BioHop: DependentHop {
        static var value: KeyPath<AuthorProfile, String> {
            \AuthorProfile.bio
        }
    }

    struct ContactHop: DependentHop {
        static var value: KeyPath<AuthorProfile, ContactInfo> {
            \AuthorProfile.contact
        }
    }
}

// MARK: - ContactInfo hops

extension ContactInfo {
    struct EmailHop: DependentHop {
        static var value: KeyPath<ContactInfo, String> {
            \ContactInfo.email
        }
    }

    struct HandleHop: DependentHop {
        static var value: KeyPath<ContactInfo, String> {
            \ContactInfo.handle
        }
    }
}

// MARK: - AuthorStats hops

extension AuthorStats {
    struct FollowersHop: DependentHop {
        static var value: KeyPath<AuthorStats, Int> {
            \AuthorStats.followers
        }
    }

    struct TotalViewsHop: DependentHop {
        static var value: KeyPath<AuthorStats, Int> {
            \AuthorStats.totalViews
        }
    }
}

// MARK: - Post hops

extension Post {
    struct TitleHop: DependentHop {
        static var value: KeyPath<Post, String> {
            \Post.title
        }
    }

    struct EngagementHop: DependentHop {
        static var value: KeyPath<Post, Engagement> {
            \Post.engagement
        }
    }

    struct WordCountHop: DependentHop {
        static var value: KeyPath<Post, Int> {
            \Post.wordCount
        }
    }
}

// MARK: - Engagement hops

extension Engagement {
    struct ViewsHop: DependentHop {
        static var value: KeyPath<Engagement, Int> {
            \Engagement.views
        }
    }

    struct LikesHop: DependentHop {
        static var value: KeyPath<Engagement, Int> {
            \Engagement.likes
        }
    }
}
