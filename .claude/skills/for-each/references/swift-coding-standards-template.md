# Swift Coding-Standards Subagent Prompt Template

Use this template when running a for-each loop over Swift source files to check
coding-standards compliance. The orchestrator fills in `<file.swift>`,
`<production | macro | test>`, and `[low | full]` before dispatching.

```text
Read <file.swift> using XcodeRead.

Target type: <production | macro | test>   ← determined by the orchestrator before dispatch

Check it against these coding-standards reference files for its target type:
- production: .claude/skills/coding-standards/references/01-QuickReference.md,
              02-CodeOrganization.md, 03-EmbeddedSwift/, 08-ErrorHandling.md
- macro:      .claude/skills/coding-standards/references/04-MacroDevelopment/,
              01-QuickReference.md
- test:       .claude/skills/coding-standards/references/01-QuickReference.md
              (plus any test-specific sections noted in the quick reference)

Do NOT read the full coding-standards skill — the reference paths for this target type are listed above.

At [low | full] effort:
- Low: top violations from 01-QuickReference.md + migration constraints
- Full: all rules in the listed reference files

Return a list of violations in this format:
  FILE: <path>:<line>
  RULE: <rule name>
  CODE: <offending line>
  FIX:  <suggested fix>

If no violations: return "none".

Do NOT edit any files.
```
