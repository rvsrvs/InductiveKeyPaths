# `swift/macros/` — Swift macro-development standards

Standards for macro implementation targets: macro patterns and exemption scope, SwiftSyntax
code-generation rules (including the nested code-generation subtree), formatting and inlining
standards, best practices, limitations, and function-parameter formatting.

Consult this subtree when editing a macro target, in addition to `swift/core/`. Macro
implementation targets are exempt from the production-code rules — see `swift/core/`.

## Contents

| # | File | Covers |
|---|---|---|
| 01 | [`01-Overview.md`](01-Overview.md) | When macro standards apply, the Embedded-exemption relationship to core standards, and the table of contents routing to each chapter |
| 02 | [`02-MacroBasics.md`](02-MacroBasics.md) | Runtime exemptions and macro parameter requirements |
| 03 | [`03-SwiftSyntaxCodeGeneration.md`](03-SwiftSyntaxCodeGeneration.md) | SwiftSyntax-based code generation and the no-top-level-functions rule; routes to the nested `03-SwiftSyntaxCodeGeneration/` function-conversion subtree |
| 04 | [`04-SwiftSyntaxBestPractices.md`](04-SwiftSyntaxBestPractices.md) | SwiftSyntax best practices and common patterns |
| 05 | [`05-FormattingStandards.md`](05-FormattingStandards.md) | Whitespace, generated-code formatting, and trivia parameter standards |
| 06 | [`06-InliningStandards.md`](06-InliningStandards.md) | Inlining annotation standards for macro-generated code |
| 07 | [`07-MacroLimitations.md`](07-MacroLimitations.md) | Macro limitations to plan around |
| 08 | [`08-FunctionParameterFormatting.md`](08-FunctionParameterFormatting.md) | Function and generic parameter formatting standards |

The nested [`03-SwiftSyntaxCodeGeneration/`](03-SwiftSyntaxCodeGeneration) subtree carries the
Dewey-numbered `4.4.x` function-conversion examples, preserved from the original layout.

Top-level files are numbered locally from `01` inside this subtree.
