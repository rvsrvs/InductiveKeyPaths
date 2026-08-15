# F5 — The shared-script layer is what makes splitting hard

*Plan §3.5.* Up: [Findings index](README.md) · [Map](../README.md)

**49** SKILL.md files reference a `scripts/<name>.sh`, and **44** do it through
`$(git rev-parse --show-toplevel)`. Most coupling is cohesive and splits with its cluster, but some
is genuinely cross-cutting:

| Script | Skills using it | Lands in |
|---|---|---|
| `session-subagent-audit.sh` | 17 | core |
| `plan-bug-enumerate.sh` | 11 | plan-lifecycle |
| `enforce-worktree-branch.sh` | 10 | core |
| `plan-tag-on-merge.sh` | 9 | plan-lifecycle |
| `detect-agent-harness.sh` | 7 | core |

```bash
cd .claude/skills && grep -rlE '(\.claude/)?scripts/[a-z0-9-]+\.sh' */SKILL.md | wc -l   # 49
grep -rl 'rev-parse --show-toplevel' */SKILL.md | wc -l                                  # 44
```

**A core pack is therefore mandatory** — roughly a dozen scripts plus `scripts/lib/` are the
substrate every other pack sits on. But mandatory is not sufficient: see [§3.9](09-not-a-dag.md) and
[§3.10](10-plugin-root-insufficient.md) for why `core` as currently drawn cannot be extracted at all
without first breaking two inverted edges.

---

**Leads to:** [F9 — not a DAG](09-not-a-dag.md) · [F10 — `${CLAUDE_PLUGIN_ROOT}` is not enough](10-plugin-root-insufficient.md) ·
[Rec B — `core` pack](../03-recommendations/B-pack-repos.md)
**Audit:** [C3 — the fan-in table under-counted](../audit/03-corrected-facts.md#c3--35s-fan-in-table-under-counts)
