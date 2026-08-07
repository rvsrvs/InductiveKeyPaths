// MARK: - Hop token enums for InductiveKeyPathExamples model types

//
// Phase 3: `@Lens`/`@Prism` would generate these as extension members on the annotated
// struct. Because Blog/Post/Author/Engagement etc. are plain internal structs without
// macro annotations, we declare the tokens module-internally here.
//
// These tokens are internal to `InductiveKeyPathExamples` — accessible from all example
// files in this module. Files that previously used bare `XxxHop` names via `#inductive`
// (which fails because the hop enums are not in unqualified scope) instead reference
// these qualified names (`Blog.FeaturedHop`, `Post.EngagementHop`, etc.) or use the
// hop tokens defined on the per-module `@Lens`-annotated structs.

// MARK: - Blog hops

extension Blog {
    enum NameHop {}
    enum OwnerHop {}
    enum FeaturedHop {}
}

// MARK: - Author hops

extension Author {
    enum DisplayNameHop {}
    enum ProfileHop {}
    enum StatsHop {}
}

// MARK: - AuthorProfile hops

extension AuthorProfile {
    enum BioHop {}
    enum ContactHop {}
}

// MARK: - ContactInfo hops

extension ContactInfo {
    enum EmailHop {}
    enum HandleHop {}
}

// MARK: - AuthorStats hops

extension AuthorStats {
    enum FollowersHop {}
    enum TotalViewsHop {}
}

// MARK: - Post hops

extension Post {
    enum TitleHop {}
    enum EngagementHop {}
    enum WordCountHop {}
}

// MARK: - Engagement hops

extension Engagement {
    enum ViewsHop {}
    enum LikesHop {}
    enum SharesHop {}
}
