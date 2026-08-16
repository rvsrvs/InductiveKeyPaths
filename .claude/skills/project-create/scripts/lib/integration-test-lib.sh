#!/usr/bin/env bash
# when: sourced by integration-test.sh for oversized archetype helpers
# usage: source lib/integration-test-lib.sh
# portability: any
# approved: yes
# Source-only. No set -e.
# Re-exec under bash 5+ if PATH resolved an older bash (hooks/MCP can carry a stripped PATH).
if ((BASH_VERSINFO[0] < 5)); then
    # shellcheck disable=SC2016  # ${BASH_VERSINFO[0]} expands in the probed shell, not here.
    for _b in $(command -v -a bash 2>/dev/null) /opt/homebrew/bin/bash /usr/local/bin/bash; do
        [ -x "$_b" ] || continue
        _v=$("$_b" -c 'echo ${BASH_VERSINFO[0]}' 2>/dev/null) || continue
        [ "${_v:-0}" -ge 5 ] && exec "$_b" "$0" "$@"
    done
    echo "requires bash 5+ (found $BASH_VERSION; none on PATH or either Homebrew prefix)" >&2
    exit 78
fi
if [[ -n "${_INTEGRATION_TEST_LIB_SOURCED:-}" ]]; then
    return 0
fi
_INTEGRATION_TEST_LIB_SOURCED=1

t_macro_write_manifest() {
  d="$WORK/macro"
  mkdir -p "$d"/Sources/{MyMacro,MyMacroImpl,MyMacroClient} "$d/Tests/MyMacroTests"
  cat > "$d/Package.swift" <<'EOF'
// swift-tools-version: 6.0
import PackageDescription
import CompilerPluginSupport
let package = Package(
    name: "MyMacro",
    platforms: [.macOS(.v14)],
    products: [.library(name: "MyMacro", targets: ["MyMacro"])],
    dependencies: [.package(url: "https://github.com/swiftlang/swift-syntax", from: "600.0.0")],
    targets: [
        .macro(name: "MyMacroImpl", dependencies: [
            .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
            .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
        ]),
        .target(name: "MyMacro", dependencies: ["MyMacroImpl"]),
        .executableTarget(name: "MyMacroClient", dependencies: ["MyMacro"]),
        .testTarget(name: "MyMacroTests", dependencies: ["MyMacro"]),
    ]
)
EOF
}

t_macro_write_sources() {
  cat > "$d/Sources/MyMacroImpl/Plugin.swift" <<'EOF'
import SwiftCompilerPlugin
import SwiftSyntaxMacros
@main struct MyMacroPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [StringifyMacro.self]
}
EOF
  cat > "$d/Sources/MyMacroImpl/StringifyMacro.swift" <<'EOF'
import SwiftSyntax
import SwiftSyntaxMacros
public struct StringifyMacro: ExpressionMacro {
    public static func expansion(
        of node: some FreestandingMacroExpansionSyntax,
        in context: some MacroExpansionContext
    ) -> ExprSyntax {
        guard let a = node.arguments.first?.expression else { return "()" }
        return "(\(a), \(literal: a.description))"
    }
}
EOF
  cat > "$d/Sources/MyMacro/MyMacro.swift" <<'EOF'
@freestanding(expression)
public macro stringify<T>(_ value: T) -> (T, String) =
    #externalMacro(module: "MyMacroImpl", type: "StringifyMacro")
EOF
  cat > "$d/Sources/MyMacroClient/main.swift" <<'EOF'
import MyMacro
let (r, s) = #stringify(2 + 3)
print("\(r) from \(s)")
EOF
  cat > "$d/Tests/MyMacroTests/MyMacroTests.swift" <<'EOF'
import Testing
import MyMacro
@Test func stringifyWorks() {
    let (r, s) = #stringify(2 + 3)
    #expect(r == 5)
    #expect(s == "2 + 3")
}
EOF
}

t_macro_build() {
  if ( cd "$d" && swift build >/dev/null 2>&1 && swift test >/dev/null 2>&1 ); then
    ok macro
  else
    bad macro "swift build/test failed (needs network for swift-syntax)"
  fi
}

t_macro() {
  t_macro_write_manifest
  t_macro_write_sources
  t_macro_build
}

t_swiftui_app_with_packages() {
  [[ $HAVE_TUIST -eq 1 ]] || { skip swiftui-app-with-packages "tuist not installed"; return; }
  local d="$WORK/swiftui-app-with-packages"; mkdir -p "$d/Packages/MyCore/Sources/MyCore"
  _tuist_common "$d"
  cat > "$d/App/Sources/App.swift" <<'EOF'
import SwiftUI
import MyCore
@main struct MyApp: App { var body: some Scene { WindowGroup { Text(greeting) } } }
EOF
  cat > "$d/Packages/MyCore/Package.swift" <<'EOF'
// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "MyCore",
    platforms: [.macOS(.v14)],
    products: [.library(name: "MyCore", targets: ["MyCore"])],
    targets: [.target(name: "MyCore")]
)
EOF
  echo 'public let greeting = "hi"' > "$d/Packages/MyCore/Sources/MyCore/F.swift"
  cat > "$d/Tuist/Package.swift" <<'EOF'
// swift-tools-version: 5.10
import PackageDescription
let package = Package(name: "MyApp", dependencies: [])
EOF
  # VERIFIED mechanism: Project(packages: [.local(path:)]) + .package(product:)
  cat > "$d/Project.swift" <<'EOF'
import ProjectDescription
let project = Project(
    name: "MyApp",
    packages: [.local(path: "Packages/MyCore")],
    targets: [
        .target(name: "MyApp", destinations: [.mac], product: .app,
            bundleId: "com.example.MyApp", deploymentTargets: .macOS("14.0"),
            sources: ["App/Sources/**"], dependencies: [.package(product: "MyCore")]),
    ]
)
EOF
  # local packages need no `tuist install`; generate must succeed AND build must link
  if ( cd "$d" && tuist generate --no-open >/dev/null 2>&1 && [[ -d MyApp.xcworkspace ]] ) \
     && ( cd "$d" && xcodebuild -workspace MyApp.xcworkspace -scheme MyApp \
             -destination 'platform=macOS' build 2>&1 | grep -q "BUILD SUCCEEDED" ); then
    ok swiftui-app-with-packages
  else
    bad swiftui-app-with-packages "generate or xcodebuild link of local package failed"
  fi
}

t_linking_local() {
  # Cross-repo linking: local sibling path AND remote pinned (Group C).
  [[ $HAVE_TUIST -eq 1 ]] || { skip linking "tuist not installed"; return; }

  # -- local sibling path --
  base="$WORK/linking"; mkdir -p "$base/SharedKit/Sources/SharedKit" "$base/app-local"
  cat > "$base/SharedKit/Package.swift" <<'EOF'
// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "SharedKit", platforms: [.macOS(.v14)],
    products: [.library(name: "SharedKit", targets: ["SharedKit"])],
    targets: [.target(name: "SharedKit")]
)
EOF
  echo 'public let sib = "sib"' > "$base/SharedKit/Sources/SharedKit/S.swift"
  local d="$base/app-local"; _tuist_common "$d"
  cat > "$d/Tuist/Package.swift" <<'EOF'
// swift-tools-version: 5.10
import PackageDescription
let package = Package(name: "MyApp", dependencies: [])
EOF
  cat > "$d/Project.swift" <<'EOF'
import ProjectDescription
let project = Project(
    name: "MyApp",
    packages: [.local(path: "../SharedKit")],
    targets: [
        .target(name: "MyApp", destinations: [.mac], product: .app,
            bundleId: "com.example.MyApp", deploymentTargets: .macOS("14.0"),
            sources: ["App/Sources/**"], dependencies: [.package(product: "SharedKit")]),
    ]
)
EOF
  local_ok=0
  ( cd "$d" && tuist generate --no-open >/dev/null 2>&1 && [[ -d MyApp.xcworkspace ]] ) && local_ok=1

}

t_linking_remote() {
  # -- remote pinned (needs network) --
  local r="$base/app-remote"; mkdir -p "$r"; _tuist_common "$r"
  cat > "$r/Tuist/Package.swift" <<'EOF'
// swift-tools-version: 5.10
import PackageDescription
let package = Package(
    name: "MyApp",
    dependencies: [.package(url: "https://github.com/apple/swift-argument-parser", from: "1.3.0")]
)
EOF
  cat > "$r/Project.swift" <<'EOF'
import ProjectDescription
let project = Project(
    name: "MyApp",
    targets: [
        .target(name: "MyApp", destinations: [.mac], product: .app,
            bundleId: "com.example.MyApp", deploymentTargets: .macOS("14.0"),
            sources: ["App/Sources/**"], dependencies: [.external(name: "ArgumentParser")]),
    ]
)
EOF
  local remote_ok=0
  ( cd "$r" && tuist install >/dev/null 2>&1 && tuist generate --no-open >/dev/null 2>&1 \
      && [[ -d MyApp.xcworkspace ]] ) && remote_ok=1

  if [[ $local_ok -eq 1 && $remote_ok -eq 1 ]]; then
    ok linking
  else
    bad linking "local sibling ok=$local_ok, remote pinned ok=$remote_ok"
  fi
}

t_linking() {
  t_linking_local
  t_linking_remote
}
