# Diagnostics Reference

Reading and interpreting Xcode build output: finding the root cause in an error cascade
and handling warnings without violating the zero-warnings policy.

## Files in this directory

| File | Contents |
|---|---|
| [01-BuildFailures.md](01-BuildFailures.md) | Reading build output, common error patterns, and the reflect-before-fix rule |
| [02-WarningSuppression.md](02-WarningSuppression.md) | When and how to suppress warnings; zero-warnings policy |

## Zero-warnings is mandatory

`Package.swift` is configured with `-warnings-as-errors` (or equivalent). A warning is a
build failure. Do not mark any phase complete until `GetBuildLog` (or `xcodebuild` output)
reports zero errors and zero warnings.
