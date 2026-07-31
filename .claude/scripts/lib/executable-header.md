# Executable header convention

The **script analog of a skill `description:`** — the demand side of Skill Discovery
Optimization for shared executables (plan
`2026-07-30-executable-discovery-optimization-index-and-surfacing`). Every shared
`.claude/scripts/*.sh` carries a fixed three-field header so `build-executable-index.sh` can
harvest it into `.claude/scripts/INDEX.md`, and so `script-review` can assert discoverability.
This file is the **single source of truth** both the generator and `script-review` cite.

## The block

The three fields appear, in this exact order, as the first comment lines immediately after the
shebang:

```bash
#!/opt/homebrew/bin/bash
# when: <WHEN-only triggers — the script analog of a skill description:>
# usage: <invocation signature, e.g. build-executable-index.sh [--check]>
# approved: <yes|no — whether an allow-list entry lets it run without a fresh prompt>
```

## Field semantics

| Field | Content | Bar |
|---|---|---|
| `# when:` | The **conditions under which to reach for this script** — WHEN, not WHAT. Triggers, not a paraphrase of behaviour. Mirrors a skill `description:`. | A vague WHEN (a restatement of the script's mechanism) is below-bar. State the situation that should make a reader prefer this script. |
| `# usage:` | The invocation signature — the command and its arguments/flags, e.g. `build-executable-index.sh [--check]`. | A reader can invoke the script correctly from this line alone. |
| `# approved:` | `yes` or `no` — whether a `.claude/settings.json` `permissions.allow[]` entry lets the script run without a fresh permission prompt. | Matches the actual allow-list; `bash .claude/scripts/*.sh` is covered by `Bash(bash .claude/scripts/*)`, so shared scripts are `yes`. |

## Rules

- The block is **inert comment lines**: it changes no runtime behaviour, exit code, or output.
- Order is fixed (`when`, then `usage`, then `approved`); the generator keys off `# when:` as the
  presence marker.
- A shared `.claude/scripts/*.sh` with **no `# when:` header is a hard error** — the generator
  fails and lists every offender (D4). Skill-local `.claude/skills/*/scripts/*.sh` still follow
  this convention but are **not** indexed (D2).
- Workflows (`.claude/workflows/*.js`) carry **no** bash header; the generator reads their
  `export const meta = { name, description, whenToUse? }` instead, using `whenToUse` when present
  and falling back to `description`.

## Example

```bash
#!/opt/homebrew/bin/bash
# when: you are about to author a shared .claude/scripts/*.sh or a workflow and want to see what
#   approved executables already exist; or you need to regenerate the discovery index after adding one.
# usage: build-executable-index.sh [--check]
# approved: yes
```
