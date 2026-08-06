# Deployment Targets — Build-time Guidance

## Canonical minimum table

The **recommended minimum deployment targets** and `Package.swift` / Tuist DSL values
are documented in:

```text
.claude/skills/project-create/references/platform-deployment-minimums.md
```

Consult `platform-deployment-minimums.md` for the canonical table. `02-DeploymentTargets.md` adds build-time context for setting targets in `xcodebuild` and Xcode project settings.

---

## How Xcode resolves deployment targets

When building, Xcode picks the deployment target from (in priority order):

1. The `-destination` flag's OS version (if specified with `OS=`).
2. The scheme's active run destination (when using MCP / IDE).
3. The `IPHONEOS_DEPLOYMENT_TARGET` (and equivalents) build setting.
4. The `platforms:` declaration in `Package.swift` or `Project.swift`.

For CI builds using `xcodebuild`, always pass the deployment target explicitly via
build settings to avoid relying on the scheme default:

```bash
xcodebuild build \
  -scheme MyLibrary \
  -destination 'generic/platform=iOS' \
  IPHONEOS_DEPLOYMENT_TARGET=17.0
```

## Build setting names per platform

| Platform | Build setting |
|---|---|
| macOS | `MACOSX_DEPLOYMENT_TARGET` |
| iOS | `IPHONEOS_DEPLOYMENT_TARGET` |
| watchOS | `WATCHOS_DEPLOYMENT_TARGET` |
| tvOS | `TVOS_DEPLOYMENT_TARGET` |
| visionOS | `XROS_DEPLOYMENT_TARGET` |

## Raising the deployment target during development

When a new API requires a higher minimum:

1. Update `platforms:` in `Package.swift` or `deploymentTargets` in `Project.swift`.
2. Add availability guards (`@available`, `#available`) for any call sites that must
   run on older OSes, if the project needs to support a range.
3. Run a clean build after changing the deployment target — stale compiled objects may
   not trigger re-compilation of unmodified files.

## Common mistakes

- Setting `IPHONEOS_DEPLOYMENT_TARGET` lower than the `platforms:` declaration —
  the build setting overrides the manifest and can allow code paths that fail at runtime.
- Forgetting `XROS_DEPLOYMENT_TARGET` when adding visionOS support — it must be set
  explicitly even if `Package.swift` already declares `.visionOS(.v1)`.
- Using per-target build settings that conflict with the project-level setting — Xcode
  merges them; project-level is the fallback.
