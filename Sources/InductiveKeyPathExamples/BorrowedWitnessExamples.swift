import InductiveKeyPath

// MARK: - @BorrowedWitness applied to a user-defined protocol

//
// For a protocol P with non-generic property requirements, the macro generates:
//
//   struct SummarizableVTable {
//       let title:     (UnsafeRawPointer) -> String
//       let wordCount: (UnsafeRawPointer) -> Int
//   }
//
//   struct BorrowedSummarizable: ~Copyable {
//       var title:     String
//       var wordCount: Int
//   }
//
//   extension Summarizable {
//       func withBorrowedWitness<R>(
//           _ body: (borrowing BorrowedSummarizable) -> R
//       ) -> R
//   }
//
// withBorrowedWitness pins self on the stack, builds the vtable inline, and passes
// a ~Copyable BorrowedSummarizable — zero heap allocation. The ~Copyable constraint
// prevents the borrowed witness from escaping the closure.
// Generic requirements (fold<R>, accept<V>) are excluded with a compile-time note.

@BorrowedWitness
protocol Summarizable {
    var title: String { get }
    var wordCount: Int { get }
}

extension Post: Summarizable {}

public func runBorrowedWitnessExamples() {
    print("=== @BorrowedWitness — Stack-Pinned Protocol Dispatch ===")
    print()

    // MARK: - 1. User-defined protocol: inspect generated API on a concrete conformer

    let post = Post(
        title: "Key Paths Explained",
        engagement: Engagement(views: 900, likes: 60, shares: 10),
        wordCount: 800
    )

    print("User-defined @BorrowedWitness protocol — Summarizable:")
    post.withBorrowedWitness { bw in
        print("  title    : \(bw.title)")
        print("  wordCount: \(bw.wordCount)")
    }
    print()

    // MARK: - 2. Generic dispatch — no existential box

    /// `some Summarizable` keeps the concrete type static; the vtable is built on the
    /// stack from known offsets. `any Summarizable` would require a heap-allocated box.
    func oneLiner(_ s: some Summarizable) -> String {
        s.withBorrowedWitness { bw in "\(bw.title) (\(bw.wordCount) words)" }
    }

    print("Generic dispatch via opaque type — no heap allocation:")
    print("  \(oneLiner(post))")
    print()

    // MARK: - 3. Library usage: @BorrowedWitness on InductiveKeyPathElement

    //
    // InductiveKeyPathElement is decorated with @BorrowedWitness in the InductiveKeyPath
    // library. Its associated types (Root, Value) appear as generic params on the generated
    // vtable and borrowed-witness struct.

    let namePath = InductiveKeyPath.Leaf(step: \Blog.name, name: "name")
    let viewsPath = InductiveKeyPath.Branch(
        step: \Blog.featured, name: "featured",
        tail: InductiveKeyPath.Branch(
            step: \Post.engagement, name: "engagement",
            tail: InductiveKeyPath.Leaf(step: \Engagement.views, name: "views")
        )
    )

    let blog = Blog(
        name: "Swift Insider",
        owner: Author(
            displayName: "Aria Swift",
            profile: AuthorProfile(
                bio: "All about Swift.",
                contact: ContactInfo(email: "a@b.com", handle: "@a")
            ),
            stats: AuthorStats(followers: 100, totalViews: 1000)
        ),
        featured: post
    )

    print("Library InductiveKeyPathElement — @BorrowedWitness with associated types:")
    print("  Leaf<Blog, String>:")
    namePath.withBorrowedWitness { bw in
        print("    componentKeyPaths : \(bw.componentKeyPaths)")
        print("    match             : \(bw.match)")
        print("    blog[keyPath:]    : \(blog[keyPath: bw.keyPath])")
    }
    print()
    print("  Branch<Blog, Post, Branch<Post, Engagement, Leaf<Engagement, Int>>>:")
    viewsPath.withBorrowedWitness { bw in
        print("    componentKeyPaths : \(bw.componentKeyPaths)")
        print("    match             : \(bw.match)")
        print("    blog[keyPath:]    : \(blog[keyPath: bw.keyPath])")
    }
    print()

    // MARK: - 4. Generic dispatch over concrete GADT types — no existential box

    func summarize(_ path: some InductiveKeyPathElement) -> String {
        path.withBorrowedWitness { bw in
            let shape = switch bw.match {
                case .leaf: "leaf  "
                case .branch: "branch"
            }
            return "[\(shape)] \(bw.componentKeyPaths.joined(separator: " → "))"
        }
    }

    print("Dispatch on mixed concrete types — no existential box:")
    print("  \(summarize(namePath))")
    print("  \(summarize(viewsPath))")
    print("  \(summarize(#inductive(\Blog.featured.engagement.likes)))")
    print()
}
