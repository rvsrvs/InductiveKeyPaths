# `swift/core/` — core Swift standards

Base of the Swift hub: the always-enforced Swift rules that apply to every production
`.swift` source file regardless of target — quick-reference prohibited-constructs list, code
organization (method length, computed properties, file structure), type safety, memory
management, error handling, and syntax-target organization.

Consult this subtree first when editing any `.swift` production source. The Embedded, UI,
macros, and testing sub-formats layer their additional rules on top of these.

## Contents

| # | File | Covers |
|---|---|---|
| 01 | [`01-QuickReference.md`](01-QuickReference.md) | Quick-reference prohibited-constructs list |
| 02 | [`02-CodeOrganization.md`](02-CodeOrganization.md) | Method length, computed properties, file structure |
| 03 | [`03-TypeSafety.md`](03-TypeSafety.md) | Type-safety rules |
| 04 | [`04-MemoryManagement.md`](04-MemoryManagement.md) | Memory-management rules |
| 05 | [`05-ErrorHandling.md`](05-ErrorHandling.md) | Error-handling rules |
| 06 | [`06-SyntaxTargetOrganization.md`](06-SyntaxTargetOrganization.md) | Syntax-target structure, file naming, extension placement |

Files are numbered locally from `01` inside this subtree.
