# Default PR body template

Substitute the summary bullets (1–3) and test-plan items:

```markdown
## Summary
- <bullet 1 — what changed and why>
- <bullet 2>
- <bullet 3 — omit if fewer than 3 meaningful changes>

## Test plan
- [ ] <how to verify the primary change>
- [ ] <edge case or regression check>

🤖 Generated with [Claude Code](https://claude.com/claude-code)
```

Keep the summary to 1–3 bullets. Test-plan items must be actionable and specific — not "run tests" but "run `RunAllTests` and confirm X passes."
