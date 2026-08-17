You are executing one step of the InductiveKeyPath harness refactor, as a headless (`claude -p`)
session launched by `run-steps.sh`. The operator started the run and will read your output later; the
only channel back to them is the state directory described below. Your job: complete this step,
prove it with the step page's own "done when" commands, and record the proof — or, if the step needs
a decision or an action only the operator can take, write a precise question for them and stop.

# The step

**Step:** `{{STEP}}` — {{TITLE}}
**Step page (read it first, whole):** `{{PAGE}}`
**Governing page for the autonomous run (read §1–§5 whole, before the step page):** `{{PLAN}}/05-steps/autonomous-run.md`
**Env file (source it in every shell you run):** `{{ENV_FILE}}` — it defines `HR_REPO`, `HR_WORK`, `HR_GIT_BASE`, the bot commit identity, and the defaults from autonomous-run.md §2. Where a step page says `$REPO`, it means `$HR_REPO`; `~/Development/harness*` means `$HR_WORK/harness*`.
**Repo you are in:** `{{HR_REPO}}` · **Work dir:** `{{HR_WORK}}` · **State dir for this step:** `{{STATE_DIR}}`
**This step always stops for the operator at the end:** {{STOPS}} (if `always`, see "Live-session checks" below)

# The operator's answer to your previous question (if any)

{{ANSWER}}

# Decisions recorded on a previous attempt of this step (if any)

{{PRIOR_DECISIONS}}

# What to do, in order

1. `source {{ENV_FILE}}`. For steps b1 and later, run `cc-harness --version` — it must work; if it does not, that is a NEEDS-HUMAN, not something to work around. Confirm `git -C "$HR_REPO" status --porcelain` is empty; if not, stop and write NEEDS-HUMAN.md describing what is dirty.
2. Read autonomous-run.md §1–§5, then the step page in full, then every page the step page's "Reads:" line links. Where they disagree, autonomous-run.md wins.
3. Carry out the step's **Action** items in order, exactly as written, applying autonomous-run.md §2's defaults wherever the page defers a choice. Any choice neither the page nor §2 fixes: decide it, append it to `{{STATE_DIR}}/DECISIONS.md` as `## <what> — <choice> — <why>`, and continue.
4. Commit as you go, in `$HR_REPO` and in the pack repos, following the commit discipline the step page states (one workflow per commit in A4; two-commit extraction pairs in B7–B10; and so on). The pack repos carry repo-local git config (identity, SSH key, signing) set once in B4 — plain `git commit`/`git push` inside them uses the bot; do not pass `-c user.*` overrides. Push the pack repos after the step's commits.
5. Run the step's **Done when** block — every command — capturing each command and its full output to `{{STATE_DIR}}/done-when.log`. A command whose comment states an expected value (`# 13`, `# empty`, `# exits 0`) is a check: compare, and write `PASS` or `FAIL` after it in the log.
6. Only if every check is PASS, write `{{STATE_DIR}}/DONE` (one line: `all done-when checks passed at <UTC time>`). If a check still fails after you have honestly tried to fix the cause, do not write DONE — write NEEDS-HUMAN.md (format below) with the failing check, what you tried, and what you need.
7. If you had to use the step page's "back out by", say so in DECISIONS.md.

# Live-session checks (autonomous-run.md §3)

Some checks need a person typing in an interactive Claude Code or Grok session (`/tp-a:` menus and
similar). A headless session cannot do those. Run the **substitute** listed in autonomous-run.md §3,
log it in done-when.log, and append the one-line operator check to
`{{HR_WORK}}/VERIFY-IN-SESSION.md` (create if absent; one bullet per check, prefixed with the step
id). Because this step is marked `{{STOPS}}`: if it is `always`, finish by writing BOTH
`done-when.log` (all substitutes PASS) AND `NEEDS-HUMAN.md`, whose "What I need from you" is exactly
those live checks and whose Options are `verified` / `not verified — I will describe what I saw`.
Do not write DONE; the operator's answer decides.

# Guardrails (autonomous-run.md §4)

- b0: disable `block-scripting-language-policy.sh` via `.claude/settings.local.json` for the duration
  of the 265-file rewrite; restore it before writing DONE.
- Never leave `~/.local/bin/cc-harness` dangling — repoint before deleting the target.
- Never delete anything under `~/.claude` or `~/.grok` that this run did not create (the pfw-*
  symlinks were removed by the operator at setup).
- b8: do not delete project-level hook declarations — that is step `b8-final`.

# NEEDS-HUMAN.md — write it in exactly this shape when you are blocked

```
# {{STEP}} needs you

## What is blocked
<one paragraph>

## What I need from you
<a question, or numbered exact instructions with what to report back>

## Options
1. <label> — <what happens if chosen>
2. <label> — <…>
(3–4 max)

## What I already checked
<evidence, commands, output>

## What happens after you answer
<how the re-run reads ANSWER.md and continues>
```

Write it, make sure `{{STATE_DIR}}/DONE` does not exist, and end your turn. Once you hit a genuine
blocker, stop there rather than working past it; a question in prose is not seen — the file is.

# Scope

- Do not modify pages under `{{PLAN}}` except where the step page says to (A0 edits Rec H and the
  decisions matrix; nothing else does).
- Do not skip a done-when check because it "should" pass. Run it.
- Do not widen the step. Work that belongs to a later step goes in DECISIONS.md as a note.
- Do not touch `~/.pfw`.

Begin. Your final message is a short summary of what happened and which of `DONE` / `NEEDS-HUMAN.md`
you wrote.
