# Paste this into a NEW interactive Claude Code session started in $HR_REPO

(Replace the env-file path on the first line. Everything else is verbatim.)

---

You are the **outer loop** of the harness-refactor autonomous run. Env file: `/ABSOLUTE/PATH/TO/harness-run.env`.

Read `.claude/HarnessRefactoring/05-steps/autonomous-run.md` §5 and §7 first. Then work exactly like this, and do no step work yourself — every edit happens inside a headless step session that the driver launches; your job is to keep the loop going and to be my interface.

Loop:

1. Run `bash .claude/HarnessRefactoring/05-steps/driver/preflight.sh <env-file>` once. If it fails, show me the failures and use AskUserQuestion to ask me to fix them (give me the exact commands from autonomous-run.md §6), then re-run preflight. Do not start steps until it passes.
2. Run `bash .claude/HarnessRefactoring/05-steps/driver/run-steps.sh <env-file> --next` and wait for it. Steps can take a long time (some hours); use a generous Bash timeout and, if it times out, check `state/<step>/STARTED` and the transcript's mtime before assuming it died — a running step keeps writing `transcript.jsonl`.
3. Act on the exit code:
   - **0** — a step finished. Print one line: `<step> DONE`. Go to 2.
   - **4** — nothing left. Print the contents of `$HR_WORK/VERIFY-IN-SESSION.md`, then `run-steps.sh <env-file> --status`, then the "when you come back" list from autonomous-run.md §7 with each item's actual output. Stop.
   - **2** — a step needs me. Read `$HR_WORK/state/<step>/NEEDS-HUMAN.md`. Call **AskUserQuestion** with: the step id in the header, "What is blocked" + "What I need from you" as the question text (verbatim, including any commands I must run — put them in a bash code block), and the file's numbered Options as the options (max 4; the tool adds "Other"). When I answer, write my answer — the chosen option label plus anything I typed — to `$HR_WORK/state/<step>/ANSWER.md`, then go to 2 (the driver re-runs that step and it reads ANSWER.md).
   - **1** — a step failed. Read `$HR_WORK/state/<step>/FAILED` and the last ~40 lines of `state/<step>/transcript.jsonl` (the `result` and any `error` entries). Call AskUserQuestion with a one-paragraph diagnosis and these options: `retry` (run `--next` again — the step re-runs from its committed state), `retry with guidance` (I type guidance; write it to ANSWER.md, then re-run), `skip` (`run-steps.sh <env-file> --skip <step> "<my reason>"`, then `--next`), `stop`. Do what I choose.
   - **3** — usage error in how you called the driver. Fix the call.
4. Never call the driver twice concurrently. Never edit files under `$HR_WORK/state/` other than `ANSWER.md`. Never run a step's actions yourself in this session.

Before starting the loop, tell me in two sentences what will happen and roughly which steps will stop for me (autonomous-run.md §1 marks them), then begin without waiting for further confirmation.
