# C — Three orthogonal frontmatter axes

*Plan §4.3.* Up: [Recommendations index](README.md) · [Map](../README.md)
Answers: [F3 — classifier measures the wrong axis](../02-findings/03-portability-classifier.md) ·
[F7 — commands wearing skills' clothes](../02-findings/07-commands-as-skills.md)

Declared **inside the existing `metadata:` block** (12 skills already carry one), not as new
top-level keys. Nothing in Claude Code reads them — they exist for `harness doctor` — so they belong
in the block the schema already reserves for author-defined data:

```yaml
---
name: plan-implement
description: …
metadata:
  tier: pack
  pack: plan-lifecycle
  invocation: explicit
---
```

| Field | Kind | Values | Answers |
|---|---|---|---|
| `metadata.tier` | declared | core · meta · pack · vendor · project | Where does it live? |
| `metadata.pack` | declared | core · meta · vcs · plan-lifecycle · swift · knowledge · vendor · **project** | Which repo owns it? |
| `metadata.invocation` | declared | explicit · discovered · both | Who decides to run it? |
| `RELOCATABLE` | derived | yes/no + findings | Can it move without edits? |

**`invocation` is inert until conversion.** It buys nothing at runtime on its own; its value is that
it drives [§4.4](D-command-split-and-collapse.md)'s conversion, where it maps onto fields the
harness genuinely reads.

> **Note the gap:** this axis does not model the fourth invocation path —
> [discovery through the generated executable index](../02-findings/11-executable-index.md).

`pack: project` was added in rev 4: `tier` already admitted `project`, but the three project-local
skills (`inductive-keypath`, `law-verify`, `vision-consistency-review`) had no legal `pack` value.

---

**Leads to:** [Rec D — command/skill split](D-command-split-and-collapse.md) ·
[Step B3 — declare on all 71](../05-steps/b3-frontmatter-axes.md)
**Audit:** [gap closed — axes nest under `metadata:`](../audit/04-gaps-closed.md)
