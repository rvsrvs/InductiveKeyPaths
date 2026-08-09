# Plan-final PR body template

Substitute `<PLAN_LABEL>`, `<FINAL_PHASE>`, `<PROSPECTIVE_VERSION>`, and the primary-change and test-plan bullets:

```markdown
## Summary
- Lands plan `<PLAN_LABEL>` (final phase <FINAL_PHASE>).
- <bullet — the primary change this plan delivered>

## Release
- Prospective version: **<PROSPECTIVE_VERSION>** (computed from `max origin tag + declared bump`,
  baked into this squash: `Landed:` header, `plans/INDEX.md` row, implementation history).
- **Merge is the maintainer's action.** Claude does not merge and does not push to `master`.
  After the maintainer squash-merges, the bot pushes only the annotated tag ref
  (`plan-tag-on-merge.sh`).

## Test plan
- [ ] <how to verify the primary change>
- [ ] <edge case or regression check>

🤖 Generated with [Claude Code](https://claude.com/claude-code)
```
