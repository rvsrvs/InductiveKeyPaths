# B12 · Split commands out of skills, per pack

*Track B, step 12. Was sequence step 12.* Up: [Steps](README.md) · [Map](../README.md)

**Precondition** — [B10](b10-extract-remaining-packs.md). Conversion requires `references/` and
`scripts/` to have moved to pack level, which only happens on extraction.

**Action**

Apply [Rec D's table](../03-recommendations/D-command-split-and-collapse.md), pack by pack:

| `metadata.invocation` | Becomes | Native fields emitted |
|---|---|---|
| `explicit` (34) | `commands/<name>.md`, or `commands/<family>/<name>.md` | `argument-hint`, `allowed-tools`, `disable-model-invocation: true` |
| `discovered` (33) | stays a skill | — |
| `both` (1) | skill **and** thin command | `argument-hint`, `allowed-tools`; **no** `disable-model-invocation` |

`disable-model-invocation: true` *is* `invocation: explicit`, enforced by the harness rather than by
convention — emit it, or `metadata.invocation` is documentation nothing checks.

**On structure:** every `.md` under `commands/` becomes an entry, so a command file cannot own an
*adjacent resource directory* — but it **can** live in a namespacing subdirectory
(`packs/knowledge/commands/wiki/audit.md` → `/knowledge:wiki:audit`). See
[§8](../08-native-mechanisms.md); [B13](b13-collapse-families.md) uses that.

**Done when**

```bash
# every explicit skill has become a command, and says so
grep -rl 'disable-model-invocation: true' packs/*/commands/ | wc -l      # 34
grep -rL 'argument-hint' packs/*/commands/                               # empty
cc-harness doctor                                                           # invocation check green
```

**Back out by** — per pack. `git mv` in reverse; no history rewriting is involved at this point.

**Size** — 2–3 days.

---

**Reads:** [Rec D](../03-recommendations/D-command-split-and-collapse.md) ·
[F7](../02-findings/07-commands-as-skills.md) ·
[§8 native mechanisms](../08-native-mechanisms.md)
