# Skill Anatomy

Layout, frontmatter, progressive disclosure, and naming. Cite `anatomy.md`; do not restate
it in `SKILL.md`.

## Directory layout

```text
skill-name/
├── SKILL.md (required)
│   ├── YAML frontmatter  — name, description, sources (optional)
│   └── Markdown instructions
└── Bundled Resources (optional)
    ├── scripts/      — Executable code; deterministic, token-efficient
    ├── references/   — Docs loaded into context as needed
    └── assets/       — Files used in output (templates, images)
```

## Frontmatter fields

- `name:` (required) — the skill's identifier, matching its directory name
- `description:` (required) — triggering conditions only (see `sdo.md`)
- `allowed-tools:` (optional) — list of tools the skill is permitted to invoke
- `sources:` (optional) — attribution; a URL or citation for the canonical reference
- `portable:` (optional) — `true` only when the derived scope is portable; see
  `resource-resolution.md`

## Progressive disclosure

| Level | Content | When loaded |
|---|---|---|
| Metadata | `name` + `description` (~100 words) | Always |
| SKILL.md body | Core workflow (<5k words, target 1,500–2,000) | When skill triggers |
| Bundled resources | Unlimited | As needed |

Keep SKILL.md lean. Move detailed patterns, API references, and advanced techniques to
`references/`.

## Naming (hard)

The main skill file is always **`SKILL.md`** (all caps). The directory name is always
**lowercase-kebab** (e.g. `issue-fix/`). `skill.md` (lowercase) is wrong — on macOS the
case-insensitive filesystem silently accepts it, but the signals script, Vale, and
skill-review all expect `SKILL.md`. Creating `skill.md` causes false-clean CI results.

Skills belong in the **project-local** `.claude/skills/` directory, not in
`~/.claude/skills/`. Project-local skills are under version control and evolvable with
the codebase.
