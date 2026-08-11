# Post-review report (plan-review)

Print immediately after the `plan-review` workflow returns `status: COMPLETE`.

## Verdict

Print one of:

- `Ready to implement` — no Must-fix *and* no Should-fix findings remain
- `Needs fixes before implementation` — Must-fix or Should-fix items present
- `Needs revision`

## Findings table

Group `findings` by priority:

| Priority | Item | Location |
|---|---|---|

Omit any priority level with no rows. When `findings` is empty, write
"No findings — plan conforms to all requirements."

Design-concern bug filing is handled by `plan-review-complete.js` dispatch — not directly
by the reporting step. See `design-concern-bug-filing.md`.
