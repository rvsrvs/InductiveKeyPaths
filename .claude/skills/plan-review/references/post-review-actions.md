# Post-review actions — navigation index

Detail for the skill-layer completion path after the `plan-review` workflow returns
`status: COMPLETE`. Each section lives in its own file:

| File | Covers |
|---|---|
| `post-review-report.md` | Verdict + findings table format |
| `post-review-dispatch.md` | APPROVE routing, consent gate, workflow dispatch, commit |
| `design-concern-bug-filing.md` | Design-concern bug filing template and lock discipline |
| `post-review-sync.md` | git-bug sync, new-plan detection, additive INDEX.md update |

## Sequence

1. Report — `post-review-report.md`
2. Drive to ready, APPROVE check, dispatch — `post-review-dispatch.md`
3. Design-concern bugs filed inside `plan-review-complete.js` — `design-concern-bug-filing.md`
4. git-bug sync run inside `plan-review-complete.js` — `post-review-sync.md`
