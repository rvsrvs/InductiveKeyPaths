# Swift Macro Expert — References

Topic files covering the Swift macro system. Read the file that matches your task.

## Files in this directory

| File | Contents |
|---|---|
| [01-MacroRolesAndConformances.md](01-MacroRolesAndConformances.md) | `@freestanding` and `@attached` role attributes, protocol conformances, overloading rules |
| [02-ExpansionEntryPoints.md](02-ExpansionEntryPoints.md) | `expansion(of:in:)` signatures, `MacroExpansionContext`, node access patterns |
| [03-DiagnosticsEmission.md](03-DiagnosticsEmission.md) | `context.diagnose()`, `Diagnostic`, `DiagnosticMessage`, fixits |
| [04-CompilerPluginModuleSetup.md](04-CompilerPluginModuleSetup.md) | `@CompilerPlugin` `@main` struct, `Package.swift` target layout pointer, coding-standards exemption |

## Choosing the right reference

- **Choosing or combining macro roles** (which attribute to use, protocol to conform to)
  → `01-MacroRolesAndConformances.md`
- **Writing the expansion body** (entry-point signatures, node construction, context API)
  → `02-ExpansionEntryPoints.md`
- **Emitting errors, warnings, or fixits from a macro**
  → `03-DiagnosticsEmission.md`
- **Setting up the multi-target module structure** (`MyMacroImpl`, `@CompilerPlugin`,
  coding-standards exemption) → `04-CompilerPluginModuleSetup.md`

## Module layout pointer

The canonical folder tree for the macro package archetype is defined in
`project-create/references/canonical-layouts.md` § macro. The files in this directory do
**not** reproduce that tree; they cross-reference it.
