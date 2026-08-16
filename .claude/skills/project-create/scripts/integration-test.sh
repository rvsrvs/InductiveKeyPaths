#!/usr/bin/env bash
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
#   integration-test.sh --dry-run
#   integration-test.sh --fixture <dir> library
#
# Archetypes: library macro plugin embedded swiftui-app swiftui-app-with-packages linking
#
# Exit status: 0 iff every selected archetype PASSED (SKIP does not fail the run).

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
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/integration-test-lib.sh
source "$SCRIPT_DIR/lib/integration-test-lib.sh"

# --- config ------------------------------------------------------------------
ALL=(library macro plugin embedded swiftui-app swiftui-app-with-packages linking)
DRY_RUN=0
FIXTURE=""
args=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=1; shift ;;
    --fixture)
      if [[ $# -lt 2 ]]; then
        echo "integration-test.sh: --fixture requires a directory" >&2
        exit 2
      fi
      FIXTURE="$2"
      shift 2
      ;;
    --*)
      echo "integration-test.sh: unknown flag: $1" >&2
      exit 2
      ;;
    *) args+=("$1"); shift ;;
  esac
done
SELECTED=("${args[@]}")
[[ ${#SELECTED[@]} -eq 0 ]] && SELECTED=("${ALL[@]}")

if [[ -n "$FIXTURE" && ! -d "$FIXTURE" ]]; then
  echo "integration-test.sh: --fixture is not a directory: $FIXTURE" >&2
  exit 2
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "dry-run: fixture=${FIXTURE:-'(temp)'}"
  echo "dry-run: archetypes=${SELECTED[*]}"
  echo "dry-run: KEEP=${KEEP:-0}"
  exit 0
fi

if [[ -n "$FIXTURE" ]]; then
  WORK="$FIXTURE"
  KEEP=1
else
  WORK="$(mktemp -d "${TMPDIR:-/tmp}/proj-itest.XXXXXX")"
fi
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
