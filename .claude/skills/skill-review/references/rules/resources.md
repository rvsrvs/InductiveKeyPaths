# Bundled-resource focus and altitude

Review every file under the target skill's `references/`, `scripts/`, and `assets/` for
single-concern focus and correct altitude — the map-not-a-manual principle applied to
bundled resources. SKILL.md navigates; each resource it points to must stay at one altitude
and cover one concern.

| Resource | Focus (one nameable concern) | Altitude (map-not-a-manual) |
|---|---|---|
| `references/*.md` | Covers a single concern. Flag if the title or opening sentence advertises ≥2 topics ("two topics…", "…and also…"), or `---`-separated sections share no common subject. | Is reference detail the SKILL.md navigates *to* — not workflow/overview prose that belongs in SKILL.md, and not two manuals fused into one file. |
| `scripts/*.sh` | Does one job. Flag a script bundling unrelated subcommands or mixing concerns (e.g. linting + path-resolution + issue-tracking). | Is executable logic, not a prose essay in comments. Repeatable logic living in SKILL.md prose belongs here; long explanations belong in `references/`. |
| `assets/*` diagrams (`*.mmd`, etc.) | Depicts one system or relationship. Flag a diagram fusing unrelated domains into a single chart. | Illustrates — does not re-encode a table already in SKILL.md, nor vice versa. |

Severity: flag one mixed-concern resource as **Should fix**, naming the concerns and the
proposed split. Flag a resource whose own opening advertises ≥2 topics, or that fuses ≥3
concerns, as **Must fix**. Propose one file/script/diagram per concern.
