# driver/ — runs the plan one step per headless session

*Up: [autonomous-run](../autonomous-run.md) · [Steps](../README.md) · [Map](../../README.md)*

| File | Role |
|---|---|
| [`harness-run.env.example`](harness-run.env.example) | copy to `$HR_WORK/harness-run.env`; five required values, the rest are §2 defaults |
| [`preflight.sh`](preflight.sh) | verifies [autonomous-run §6](../autonomous-run.md#6--setup--what-you-do-before-launching); exit 0 = launchable |
| [`git-bot-config.sh`](git-bot-config.sh) | sets the bot identity / SSH key / signing as repo-local git config; B4 calls it once per pack repo |
| [`run-steps.sh`](run-steps.sh) | the state machine: `--next` · `--status` · `--step` · `--skip` · `--reset` · `--dry-run` |
| [`steps.tsv`](steps.tsv) | the linear order ([§1](../autonomous-run.md#1--the-linear-order)) — id, page, title, stops-for-human |
| [`step-prompt.md`](step-prompt.md) | the brief every step session receives (`{{TOKENS}}` filled by the driver) |
| [`LAUNCH-PROMPT.md`](LAUNCH-PROMPT.md) | what you paste into the interactive outer session |

**Exit codes of `run-steps.sh --next`:** `0` step done · `2` needs you (`state/<step>/NEEDS-HUMAN.md`)
· `1` failed (`state/<step>/FAILED`) · `4` nothing left · `3` usage.

**State lives in `$HR_WORK/state/<step>/`** — `STARTED`, `prompt.md`, `transcript.jsonl`, `result.md`,
`done-when.log`, `DECISIONS.md`, then exactly one of `DONE` / `NEEDS-HUMAN.md` / `FAILED` / `SKIPPED`.
The driver re-executes itself from `state/driver-copy/` so B0's shebang rewrite cannot corrupt a
running copy.

**There is no `checks/` directory on purpose.** Each step's "done when" is run *by the step's own
session* and logged verbatim to `done-when.log`; the driver's gate is the presence of `DONE`, which the
session may write only after every check reads PASS. Duplicating twenty-two done-when blocks into
shell would have created a second source of truth for the step pages.

**Shebang note.** These scripts carry `#!/opt/homebrew/bin/bash` because that is what the tree's
gate requires until [B0](../b0-harness-exec.md) step 0 rewrites every tracked shell file — including
these two — to the `env` shebang + preamble. That is why `run-steps.sh` copies itself before running.

Try it without launching anything:

```bash
bash .claude/HarnessRefactoring/05-steps/driver/preflight.sh "$HR_WORK/harness-run.env"
bash .claude/HarnessRefactoring/05-steps/driver/run-steps.sh "$HR_WORK/harness-run.env" --status
bash .claude/HarnessRefactoring/05-steps/driver/run-steps.sh "$HR_WORK/harness-run.env" --dry-run a0 | head -40
```
