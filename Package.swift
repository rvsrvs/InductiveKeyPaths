// swift-tools-version: 6.4
import CompilerPluginSupport
import PackageDescription

/// Applied to every first-party target. Keeps the build log clean and catches
/// latent issues early — a warning that ships is a bug waiting to happen.
let strict: [SwiftSetting] = [
    .unsafeFlags(["-warnings-as-errors"]),
    .enableExperimentalFeature("Lifetimes"),
]

let package = Package(
    name: "InductiveKeyPath",
    platforms: [
        .macOS(.v26),
        .iOS(.v26),
        .watchOS(.v26),
        .tvOS(.v26),
        .macCatalyst(.v26),
    ],
    products: [
        .library(
            name: "InductiveKeyPath",
            targets: ["InductiveKeyPath"]
        ),
        .library(
            name: "InductiveCasePath",
            targets: ["InductiveCasePath"]
        ),
        .library(
            name: "KeyPathAlgebra",
            targets: ["KeyPathAlgebra"]
        ),
        .library(
            name: "CasePathAlgebra",
            targets: ["CasePathAlgebra"]
        ),
        .library(
            name: "OpticsAlgebra",
            targets: ["OpticsAlgebra"]
        ),
        .library(
            name: "InductiveTraversal",
            targets: ["InductiveTraversal"]
        ),
        .executable(
            name: "InductiveKeyPathExamples",
            targets: ["InductiveKeyPathExamples"]
        ),
        .executable(
            name: "KeyPathAlgebraExamples",
            targets: ["KeyPathAlgebraExamples"]
        ),
        .executable(
            name: "InductiveCasePathExamples",
            targets: ["InductiveCasePathExamples"]
        ),
        // Live @GADT macro examples.
        .executable(
            name: "GADTExamples",
            targets: ["GADTExamples"]
        ),
        // Embedded-Swift smoke: exercises the spec substrate as heap-free + existential-free
        // (Plan `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`, Phase 6).
        // Built as an executable so `BuildProject` compiles it *and* the `@main` driver's in-target
        // `precondition` assertions run when executed. (Degraded from an Embedded-mode build — see the
        // target definition below for the recorded gap.)
        .executable(
            name: "EmbeddedGADTSmoke",
            targets: ["EmbeddedGADTSmoke"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-docc-plugin", from: "1.4.0"),
        .package(url: "https://github.com/pointfreeco/swift-macro-testing", from: "0.6.5"),
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", from: "1.19.2"),
        .package(url: "https://github.com/swiftlang/swift-syntax", exact: "603.0.1"),
    ],
    targets: [
        .target(
            name: "TypeFamilies",
            dependencies: [],
            swiftSettings: strict
        ),
        // Core type: InductiveKeyPath, DependentTypes, InductiveTypes, #inductive, #keypath.
        .target(
            name: "InductiveKeyPath",
            dependencies: [
                "OpticsMacros",
                "TypeFamilies",
            ],
            swiftSettings: strict,
            plugins: [
//                .plugin(name: "Generate Documentation", package: "swift-docc-plugin"),
            ]
        ),

        // Prism type: InductiveCasePath, InductiveCasePathElement, @Prism macro declaration.
        .target(
            name: "InductiveCasePath",
            dependencies: [
                "OpticsMacros",
                "TypeFamilies",
            ],
            swiftSettings: strict
        ),

        // Path algebra: OpticTypes protocol stack, all algebra operators, @Lens macro.
        // Re-exports InductiveKeyPath and TypeFamilies so callers only need `import KeyPathAlgebra`.
        .target(
            name: "KeyPathAlgebra",
            dependencies: [
                "InductiveKeyPath",
                "OpticsMacros",
                "TypeFamilies",
            ],
            swiftSettings: strict
        ),

        // Prism-side algebra: PrismTypes path comparison operators and classify.
        // Re-exports InductiveCasePath and TypeFamilies so callers only need `import CasePathAlgebra`.
        .target(
            name: "CasePathAlgebra",
            dependencies: [
                "InductiveCasePath",
                "OpticsMacros",
                "TypeFamilies",
            ],
            swiftSettings: strict
        ),

        // Mixed-optic algebra: operators that accept any OpticPathTypes (lens or prism).
        .target(
            name: "OpticsAlgebra",
            dependencies: [
                "KeyPathAlgebra",
                "CasePathAlgebra",
            ],
            swiftSettings: strict
        ),

        // Fan-out optic family: InductiveTraversal.Leaf/Branch, forEach/setAll/over,
        // @Traversal macro, and #inductiveTraversal term-former.
        // Dependency chain: InductiveTraversal → KeyPathAlgebra → InductiveKeyPath.
        // OpticsMacros added in Phase 4 to enable @Traversal and #inductiveTraversal macro
        // declarations in this module (same pattern as InductiveKeyPath and InductiveCasePath).
        // (Plan 2026-08-09-inductivetraversal, Phase 1; user approval obtained per D2.)
        .target(
            name: "InductiveTraversal",
            dependencies: ["TypeFamilies", "KeyPathAlgebra", "OpticsMacros"],
            path: "Sources/InductiveTraversal",
            swiftSettings: strict
        ),

        // Pass pipeline foundation for the GADT macro decomposition
        // (Plan `2026-08-08-gadt-macro-decomposition`, Phase 1).
        // Internal build dependency only — not a library product and not a dependency of
        // any embedded product (EmbeddedGADTSmoke remains self-contained).
        .target(
            name: "GADTMacroPasses",
            dependencies: [
                "InductiveKeyPathSyntax",
                "InductiveCasePathSyntax",
                .product(name: "SwiftSyntax", package: "swift-syntax"),
            ],
            path: "Sources/GADTMacroPasses",
            swiftSettings: strict
        ),

        // SwiftSyntax construction helpers for lens (InductiveKeyPath) macros.
        // Internal build dependency only — not a library product.
        .target(
            name: "InductiveKeyPathSyntax",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
            ],
            swiftSettings: strict
        ),

        // SwiftSyntax construction helpers for prism (@Prism) macros.
        // Depends on InductiveKeyPathSyntax for shared string/type utilities.
        // Internal build dependency only — not a library product.
        .target(
            name: "InductiveCasePathSyntax",
            dependencies: [
                "InductiveKeyPathSyntax",
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
            ],
            swiftSettings: strict
        ),

        // Compiler plugin + macro implementation for all optics (@inductive, @Prism).
        // Tests can import this target directly to reference macro types.
        // Phase 2 of 2026-08-08-gadt-macro-decomposition: OpticsMacros now depends on
        // GADTMacroPasses so the Lens/KeyPath macro entry points can delegate to named passes.
        .macro(
            name: "OpticsMacros",
            dependencies: [
                "GADTMacroPasses",
                "InductiveKeyPathSyntax",
                "InductiveCasePathSyntax",
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftDiagnostics", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
            ],
            swiftSettings: strict,
            plugins: [
//                .plugin(name: "Generate Documentation", package: "swift-docc-plugin"),
            ]
        ),

        // Shared domain models used by both example executables.
        .target(
            name: "ExampleModels",
            dependencies: ["KeyPathAlgebra", "InductiveCasePath"],
            path: "Sources/ExampleModels",
            swiftSettings: strict
        ),

        // Runnable examples showcasing the #inductive macro and path algebra.
        .executableTarget(
            name: "InductiveKeyPathExamples",
            dependencies: ["KeyPathAlgebra", "ExampleModels"],
            path: "Sources/InductiveKeyPathExamples",
            swiftSettings: strict
        ),

        // Runnable examples showcasing the KeyPathAlgebra @Lens macro and OpticTypes algebra.
        .executableTarget(
            name: "KeyPathAlgebraExamples",
            dependencies: ["KeyPathAlgebra", "ExampleModels"],
            path: "Sources/KeyPathAlgebraExamples",
            swiftSettings: strict
        ),

        // Runnable examples showcasing the @Prism macro and InductiveCasePath.
        .executableTarget(
            name: "InductiveCasePathExamples",
            dependencies: ["CasePathAlgebra", "ExampleModels"],
            path: "Sources/InductiveCasePathExamples",
            swiftSettings: strict
        ),

        // Live @GADT macro examples. Calls the macro directly so you can see both what it
        // generates (one peer struct per case) and what you must add to complete each
        // struct's protocol conformance.
        .executableTarget(
            name: "GADTExamples",
            dependencies: ["InductiveKeyPath"],
            path: "Sources/GADTExamples",
            swiftSettings: strict + [.enableExperimentalFeature("Lifetimes")]
        ),

        // Embedded-Swift smoke target (Plan
        // `2026-07-28-existential-free-zero-heap-gadt-specification-erased-walk`, Phase 6).
        // Self-contained (imports nothing): reproduces the substrate *shape* — a stack-allocated
        // `Branch`/`Leaf` GADT spine walked by a peel primitive with `StaticString` names, using no
        // `any` existential box, no `Array`, and no implicit heap allocation.
        //
        // DEGRADED-SMOKE GAP (Phase 6 Step 3): built as a plain host `.executableTarget`, NOT under
        // `-enable-experimental-feature Embedded`. On the standard macOS SDK / toolchain, an Embedded
        // build cannot be stood up for the "My Mac" destination — it fails with
        // `Unable to resolve module dependency: 'Swift'`, because Embedded mode requires a bare-metal
        // target triple and a freestanding stdlib the host SDK does not ship. The plan sanctions this
        // degradation ("do not block"). As a host executable the target still *builds clean and runs*
        // its `@main` `precondition` assertions, exercising the heap-free / existential-free substrate
        // shape; the compiler simply does not *enforce* the Embedded restrictions. See the file header
        // in `Sources/EmbeddedGADTSmoke/EmbeddedGADTSmoke.swift` for the full recorded gap.
        .executableTarget(
            name: "EmbeddedGADTSmoke",
            dependencies: [],
            path: "Sources/EmbeddedGADTSmoke",
            swiftSettings: strict
        ),

        // Test utilities: recording-mode helper (mirrors TestUtils in reference project).
        .target(
            name: "MacroTestUtils",
            dependencies: [
                .product(name: "MacroTesting", package: "swift-macro-testing"),
                .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
            ],
            path: "Tests/MacroTestUtils",
            swiftSettings: strict
        ),

        // Shared fixture types used across all test targets.
        .target(
            name: "TestFixtures",
            dependencies: ["KeyPathAlgebra", "InductiveCasePath"],
            path: "Tests/TestFixtures",
            swiftSettings: strict
        ),

        // Runtime, keyPath, and partial-order tests (black-box, no macro plugin).
        .testTarget(
            name: "InductiveKeyPathTests",
            dependencies: [
                "InductiveKeyPath", // @testable access for white-box tests
                "KeyPathAlgebra",
                "TestFixtures",
            ],
            swiftSettings: strict
        ),

        // Algebra-layer tests: @Lens macro runtime and OpticTypes protocol stack (lens-side).
        .testTarget(
            name: "KeyPathAlgebraTests",
            dependencies: [
                "KeyPathAlgebra",
                "CasePathAlgebra",
                "OpticsAlgebra",
                "ExampleModels",
                "TestFixtures",
            ],
            swiftSettings: strict
        ),

        // InductiveCasePath invariants and prism laws (Q1–Q8).
        .testTarget(
            name: "InductiveCasePathTests",
            dependencies: [
                "InductiveCasePath",
                "TestFixtures",
            ],
            swiftSettings: strict
        ),

        // CasePathAlgebra and OpticsAlgebra tests: AnyCasePath round-trips, prism operators, mixed-path algebra.
        .testTarget(
            name: "CasePathAlgebraTests",
            dependencies: [
                "CasePathAlgebra",
                "OpticsAlgebra",
                "KeyPathAlgebra",
                "ExampleModels",
                "TestFixtures",
            ],
            swiftSettings: strict
        ),

        // White-box expansion tests for the #inductive macro (separate target so
        // the macro plugin can be loaded and InductiveMacro.self can be referenced).
        // InductiveTraversal added in Phase 4 for @Traversal / #inductiveTraversal snapshot tests.
        .testTarget(
            name: "InductiveMacroTests",
            dependencies: [
                "OpticsMacros",
                "InductiveTraversal", // @Traversal / #inductiveTraversal type-check tests (Phase 4)
                "InductiveCasePathSyntax", // white-box unit tests on the @GADT spec-parsing helpers
                "MacroTestUtils",
                .product(name: "MacroTesting", package: "swift-macro-testing"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
            ],
            swiftSettings: strict
        ),

        // Per-pass unit tests for GADTMacroPasses (Plan 2026-08-08-gadt-macro-decomposition, Phase 2–3).
        // Tests pass inputs/outputs directly without triggering a full macro expansion.
        // SwiftParser is needed to synthesise minimal DeclSyntax / ExprSyntax input nodes in tests.
        // InductiveCasePathSyntax is needed to construct CaseInfo values in Prism pass tests (Phase 3).
        .testTarget(
            name: "GADTMacroPassesTests",
            dependencies: [
                "GADTMacroPasses",
                "InductiveCasePathSyntax",
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftParser", package: "swift-syntax"),
            ],
            path: "Tests/GADTMacroPassesTests",
            swiftSettings: strict
        ),

        // forEach / setAll / over conformance tests for InductiveTraversal.Leaf/Branch.
        // (Plan 2026-08-09-inductivetraversal, Phase 2; test target added alongside Phase 2
        // conformances — no external dependency introduced, only the internal InductiveTraversal target.)
        .testTarget(
            name: "InductiveTraversalTests",
            dependencies: ["InductiveTraversal"],
            path: "Tests/InductiveTraversalTests",
            swiftSettings: strict
        ),
    ]
)
