// swift-tools-version: 6.4
import CompilerPluginSupport
import PackageDescription

let package = Package(
    name: "InductiveKeyPath",
    platforms: [
        .macOS(.v15),
        .iOS(.v18),
        .watchOS(.v11),
        .tvOS(.v18),
        .macCatalyst(.v18),
    ],
    products: [
        .library(
            name: "InductiveKeyPath",
            targets: ["InductiveKeyPath"]
        ),
        .executable(
            name: "InductiveKeyPathExamples",
            targets: ["InductiveKeyPathExamples"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-docc-plugin", from: "1.4.0"),
        .package(url: "https://github.com/pointfreeco/swift-macro-testing", from: "0.6.5"),
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", from: "1.19.2"),
        .package(url: "https://github.com/swiftlang/swift-syntax", exact: "603.0.1"),
    ],
    targets: [
        // Public library: InductiveKeyPath type + #inductive macro declaration.
        .target(
            name: "InductiveKeyPath",
            dependencies: ["InductiveKeyPathMacros"],
            plugins: [
//                .plugin(name: "Generate Documentation", package: "swift-docc-plugin"),
            ]
        ),

        // Compiler plugin + macro implementation.
        // Tests can import this target directly to reference InductiveMacro.self.
        .macro(
            name: "InductiveKeyPathMacros",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftDiagnostics", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
            ],
            plugins: [
//                .plugin(name: "Generate Documentation", package: "swift-docc-plugin"),
            ]
        ),

        // Runnable examples showcasing the #inductive macro.
        .executableTarget(
            name: "InductiveKeyPathExamples",
            dependencies: ["InductiveKeyPath"],
            path: "Sources/InductiveKeyPathExamples"
        ),

        // Test utilities: recording-mode helper (mirrors TestUtils in reference project).
        .target(
            name: "MacroTestUtils",
            dependencies: [
                .product(name: "MacroTesting", package: "swift-macro-testing"),
                .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
            ],
            path: "Tests/MacroTestUtils"
        ),

        // Runtime, keyPath, and partial-order tests (black-box, no macro plugin).
        .testTarget(
            name: "InductiveKeyPathTests",
            dependencies: [
                "InductiveKeyPath",
            ]
        ),

        // White-box expansion tests for the #inductive macro (separate target so
        // the macro plugin can be loaded and InductiveMacro.self can be referenced).
        .testTarget(
            name: "InductiveMacroTests",
            dependencies: [
                "InductiveKeyPathMacros",
                "MacroTestUtils",
                .product(name: "MacroTesting", package: "swift-macro-testing"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
            ]
        ),
    ]
)
