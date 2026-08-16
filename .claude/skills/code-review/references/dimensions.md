# Code-Review Dimension Index

The 10 review dimensions dispatched at **full effort**. Each dimension is scoped to a target type;
supply a dimension agent only the changed files in its scope (see the pre-filter in `SKILL.md`).
Reference paths are relative to the `standards:coding-standards` skill's `references/` directory.

| Dimension | Scope | Reference |
|---|---|---|
| `type-restrictions` | non-macro production | `03-EmbeddedSwift/01-TypeRestrictions.md` |
| `runtime-restrictions` | non-macro production | `03-EmbeddedSwift/02-RuntimeRestrictions.md` |
| `type-system` | non-macro production | `03-EmbeddedSwift/03-TypeSystemRestrictions.md` + `06-TypeSafety.md` |
| `concurrency` | non-macro production | `03-EmbeddedSwift/04-AdvancedRestrictions.md` |
| `code-organization` | non-macro production | `02-CodeOrganization.md` |
| `memory-management` | non-macro production | `07-MemoryManagement.md` |
| `error-handling` | non-macro production | `08-ErrorHandling.md` |
| `macro-codegen` | macro targets only | `04-MacroDevelopment/02-SwiftSyntaxCodeGeneration.md` + `03-FormattingStandards.md` + `04-InliningStandards.md` |
| `migration` | all targets | `Evolution.md` (repo root) |
| `testing` | test targets only | `09-Testing.md` + `10-Recording.md` |

Per-dimension key constructs live in the referenced files. Scope-tag → file-list mapping is the
pre-filter table in `SKILL.md`; the violation-report format is the "Report format" section of
`SKILL.md`.
