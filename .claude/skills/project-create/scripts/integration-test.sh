#!/opt/homebrew/bin/bash
#
# integration-test.sh — Group D regression guard for the project-* skill pack.
#
# Scaffolds each canonical archetype into a throwaway temp dir and runs the REAL
# toolchain, asserting success. This is the step whose absence let every wiring
# bug through: the skills were authored from a spec and never executed. Run it
# after any change to the project-* skills.
#
# Verified against: Tuist 4.203 / Swift 6.4 / Xcode 27 (2026-08).
#
# Usage:
#   integration-test.sh                 # run all archetypes
#   integration-test.sh library macro   # run a subset
#   KEEP=1 integration-test.sh          # keep the temp workdir for inspection
#
# Archetypes: library macro plugin embedded swiftui-app swiftui-app-with-packages linking
#
# Exit status: 0 iff every selected archetype PASSED (SKIP does not fail the run).

set -uo pipefail

# --- config ------------------------------------------------------------------
ALL=(library macro plugin embedded swiftui-app swiftui-app-with-packages linking)
SELECTED=("$@")
[[ ${#SELECTED[@]} -eq 0 ]] && SELECTED=("${ALL[@]}")

WORK="$(mktemp -d "${TMPDIR:-/tmp}/proj-itest.XXXXXX")"
PASS=0 FAIL=0 SKIP=0
declare -a RESULTS

cleanup() { [[ "${KEEP:-0}" == "1" ]] || rm -rf "$WORK"; }
trap cleanup EXIT

log()  { printf '\n\033[1m▸ %s\033[0m\n' "$*"; }
ok()   { RESULTS+=("PASS  $1"); PASS=$((PASS+1)); printf '  \033[32m✔ PASS\033[0m %s\n' "$1"; }
bad()  { RESULTS+=("FAIL  $1 — $2"); FAIL=$((FAIL+1)); printf '  \033[31m✖ FAIL\033[0m %s — %s\n' "$1" "$2"; }
skip() { RESULTS+=("SKIP  $1 — $2"); SKIP=$((SKIP+1)); printf '  \033[33m⊘ SKIP\033[0m %s — %s\n' "$1" "$2"; }

# --- preflight ---------------------------------------------------------------
need() { command -v "$1" >/dev/null 2>&1 || { echo "missing required tool: $1"; exit 2; }; }
need swift
need xcrun

HAVE_TUIST=0; command -v tuist >/dev/null 2>&1 && HAVE_TUIST=1

# embedded-capable swiftc: a toolchain that ships usr/lib/swift/embedded/
EMB_SWIFTC=""
for tc in /Library/Developer/Toolchains/swift-latest.xctoolchain \
          "$HOME"/Library/Developer/Toolchains/swift-latest.xctoolchain; do
  if [[ -d "$tc/usr/lib/swift/embedded" ]]; then EMB_SWIFTC="$tc/usr/bin/swiftc"; break; fi
done

# ============================================================================
# Package-track archetypes
# ============================================================================

t_library() {
  local d="$WORK/library"; mkdir -p "$d/Sources/MyLib" "$d/Tests/MyLibTests"
  cat > "$d/Package.swift" <<'EOF'
// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "MyLib",
    platforms: [.macOS(.v14)],
    products: [.library(name: "MyLib", targets: ["MyLib"])],
    targets: [
        .target(name: "MyLib"),
        .testTarget(name: "MyLibTests", dependencies: ["MyLib"]),
    ]
)
EOF
  echo 'public func add(_ a: Int, _ b: Int) -> Int { a + b }' > "$d/Sources/MyLib/MyLib.swift"
  cat > "$d/Tests/MyLibTests/MyLibTests.swift" <<'EOF'
import Testing
@testable import MyLib
@Test func adds() { #expect(add(2, 2) == 4) }
EOF
  if ( cd "$d" && swift build >/dev/null 2>&1 && swift test >/dev/null 2>&1 ); then
    ok library
  else
    bad library "swift build/test failed"
  fi
}

t_macro() {
  local d="$WORK/macro"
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
  if ( cd "$d" && swift build >/dev/null 2>&1 && swift test >/dev/null 2>&1 ); then
    ok macro
  else
    bad macro "swift build/test failed (needs network for swift-syntax)"
  fi
}

t_plugin() {
  local d="$WORK/plugin"; mkdir -p "$d/Plugins/MyPlugin"
  cat > "$d/Package.swift" <<'EOF'
// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "MyPlugin",
    products: [.plugin(name: "MyPlugin", targets: ["MyPlugin"])],
    targets: [.plugin(name: "MyPlugin", capability: .buildTool())]
)
EOF
  cat > "$d/Plugins/MyPlugin/Plugin.swift" <<'EOF'
import PackagePlugin
@main struct MyPlugin: BuildToolPlugin {
    func createBuildCommands(context: PluginContext, target: Target) async throws -> [Command] { [] }
}
EOF
  # zero-warnings house rule: assert a clean build (no source-location warning)
  local out
  if out="$( cd "$d" && swift build 2>&1 )" \
     && ! grep -q "should be located under 'Plugins" <<<"$out"; then
    ok plugin
  else
    bad plugin "build failed or emitted plugin source-location warning"
  fi
}

t_embedded() {
  if [[ -z "$EMB_SWIFTC" ]]; then
    skip embedded "no embedded-capable toolchain (need swift-latest with usr/lib/swift/embedded/)"
    return
  fi
  local d="$WORK/embedded"; mkdir -p "$d/Sources/MyEmbedded" "$d/build"
  cat > "$d/Sources/MyEmbedded/Main.swift" <<'EOF'
public func compute() -> Int { let x = 21; return x + x }
EOF
  # embedded smoke: cross-compile to a bare-metal Mach-O object (no swift build —
  # the default Xcode toolchain ships no embedded stdlib).
  if "$EMB_SWIFTC" -target arm64-apple-none-macho \
        -enable-experimental-feature Embedded -wmo -parse-as-library \
        -c "$d/Sources/MyEmbedded/Main.swift" -o "$d/build/Main.o" >/dev/null 2>&1 \
     && [[ -f "$d/build/Main.o" ]]; then
    ok embedded
  else
    bad embedded "embedded cross-compile (arm64-apple-none-macho) failed"
  fi
}

# ============================================================================
# App-track archetypes (Tuist)
# ============================================================================

_tuist_common() {  # $1=dir
  cat > "$1/Tuist.swift" <<'EOF'
import ProjectDescription
let tuist = Tuist()
EOF
  mkdir -p "$1/Tuist" "$1/App/Sources"
  cat > "$1/App/Sources/App.swift" <<'EOF'
import SwiftUI
@main struct MyApp: App { var body: some Scene { WindowGroup { Text("hi") } } }
EOF
}

t_swiftui_app() {
  [[ $HAVE_TUIST -eq 1 ]] || { skip swiftui-app "tuist not installed"; return; }
  local d="$WORK/swiftui-app"; mkdir -p "$d"
  _tuist_common "$d"
  cat > "$d/Tuist/Package.swift" <<'EOF'
// swift-tools-version: 5.10
import PackageDescription
let package = Package(name: "MyApp", dependencies: [])
EOF
  cat > "$d/Project.swift" <<'EOF'
import ProjectDescription
let project = Project(
    name: "MyApp",
    targets: [
        .target(name: "MyApp", destinations: [.mac], product: .app,
            bundleId: "com.example.MyApp", deploymentTargets: .macOS("14.0"),
            sources: ["App/Sources/**"], dependencies: []),
    ]
)
EOF
  if ( cd "$d" && tuist generate --no-open >/dev/null 2>&1 && [[ -d MyApp.xcworkspace ]] ); then
    ok swiftui-app
  else
    bad swiftui-app "tuist generate produced no .xcworkspace"
  fi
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

t_linking() {
  # Cross-repo linking: local sibling path AND remote pinned (Group C).
  [[ $HAVE_TUIST -eq 1 ]] || { skip linking "tuist not installed"; return; }

  # -- local sibling path --
  local base="$WORK/linking"; mkdir -p "$base/SharedKit/Sources/SharedKit" "$base/app-local"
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
  local local_ok=0
  ( cd "$d" && tuist generate --no-open >/dev/null 2>&1 && [[ -d MyApp.xcworkspace ]] ) && local_ok=1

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

# --- dispatch ----------------------------------------------------------------
log "integration-test — workdir: $WORK"
echo "tuist: $([[ $HAVE_TUIST -eq 1 ]] && tuist version || echo 'ABSENT')  |  embedded swiftc: ${EMB_SWIFTC:-ABSENT}"

for a in "${SELECTED[@]}"; do
  case "$a" in
    library)                     log "library";                     t_library ;;
    macro)                       log "macro (fetches swift-syntax)"; t_macro ;;
    plugin)                      log "plugin";                       t_plugin ;;
    embedded)                    log "embedded";                     t_embedded ;;
    swiftui-app)                 log "swiftui-app";                  t_swiftui_app ;;
    swiftui-app-with-packages)   log "swiftui-app-with-packages";    t_swiftui_app_with_packages ;;
    linking)                     log "linking (local + remote)";     t_linking ;;
    *) echo "unknown archetype: $a (valid: ${ALL[*]})"; exit 2 ;;
  esac
done

# --- summary -----------------------------------------------------------------
log "SUMMARY"
printf '%s\n' "${RESULTS[@]}"
printf '\n\033[1m%d passed, %d failed, %d skipped\033[0m\n' "$PASS" "$FAIL" "$SKIP"
[[ $FAIL -eq 0 ]]
