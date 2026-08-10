// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "SwiftProjectRules",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-syntax", exact: "603.0.1"),
    ],
    targets: [
        .target(
            name: "SwiftProjectRulesCore",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftParser", package: "swift-syntax"),
            ],
            path: "Sources/SwiftProjectRulesCore"
        ),
        .executableTarget(
            name: "SwiftProjectRules",
            dependencies: [
                "SwiftProjectRulesCore",
            ],
            path: "Sources/SwiftProjectRules"
        ),
        .testTarget(
            name: "SwiftProjectRulesTests",
            dependencies: [
                "SwiftProjectRulesCore",
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftParser", package: "swift-syntax"),
            ],
            path: "Tests/SwiftProjectRulesTests"
        ),
    ]
)
