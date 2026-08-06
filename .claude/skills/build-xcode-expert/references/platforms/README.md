# Platforms Reference

Apple platform guidance for build configuration: SDK matrix, deployment targets,
and Embedded Swift constraints.

## Files in this directory

| File | Contents |
|---|---|
| [01-PlatformSDKMatrix.md](01-PlatformSDKMatrix.md) | Which SDKs are bundled in each Xcode release; platform availability |
| [02-DeploymentTargets.md](02-DeploymentTargets.md) | Build-time advice for setting deployment targets; cross-references `project-create` |
| [03-EmbeddedConstraints.md](03-EmbeddedConstraints.md) | Embedded Swift build constraints, cross-compilation, and restrictions |

## Canonical deployment target minimums

The **recommended minimum deployment targets** table lives in:

```text
.claude/skills/project-create/references/platform-deployment-minimums.md
```

This skills directory (`references/platforms/`) cross-references that table for
build-time context and adds toolchain-level guidance. Do not duplicate the minimums table.
