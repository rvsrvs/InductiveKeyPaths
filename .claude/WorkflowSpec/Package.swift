// swift-tools-version: 6.0
//
// WorkflowSpec — the front end for `*.workflow.yaml`: parse, validate against the JSON Schema,
// check every expression string against the closed grammar of Rec H, resolve step ids.
//
// A2 builds the front end and `workflow-emit --validate`. A3 adds the two printers
// (`--host claude|grok`) on top of the same tree; QuillCode's runner links the same library.
// One SwiftPM dependency — Yams — is the only one approved (HarnessRefactoring §5.1).

import PackageDescription

let package = Package(
    name: "WorkflowSpec",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "WorkflowSpec", targets: ["WorkflowSpec"]),
        .executable(name: "workflow-emit", targets: ["workflow-emit"]),
    ],
    dependencies: [
        .package(url: "https://github.com/jpsim/Yams.git", from: "6.0.0"),
    ],
    targets: [
        .target(
            name: "WorkflowSpec",
            dependencies: [.product(name: "Yams", package: "Yams")]
        ),
        .executableTarget(
            name: "workflow-emit",
            dependencies: ["WorkflowSpec"]
        ),
        // The golden files are data, not sources: `exclude` keeps SwiftPM from warning about
        // them while leaving them where the emitters' "done when" diff expects to find them.
        .testTarget(
            name: "WorkflowSpecTests",
            dependencies: ["WorkflowSpec"],
            path: "Tests",
            exclude: ["golden"]
        ),
    ]
)
