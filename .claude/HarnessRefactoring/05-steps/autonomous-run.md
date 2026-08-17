# The autonomous run — one linear order, the defaults, and the driver

*New in rev 8. Up: [Steps](README.md) · [Map](../README.md)*

The two tracks and the twenty-one step pages are written for a human who reads a page, does it,
and reads the next. This page is what turns them into something an agent can execute **end to end
while you are away**, stopping to ask you only when a page genuinely needs your decision or your
eyes. It fixes four things the step pages leave to the reader:

1. **one linear order** that interleaves the two tracks (§1);
2. **the defaults** for every choice the pages defer to "you" (§2);
3. **what to do about the checks an unattended agent cannot run** — the live-session ones (§3) —
   and how the run protects itself from breaking its own tools (§4);
4. **the escalation protocol**: how a headless step asks you a question, and how you answer it (§5).

Then §6 is the setup you do once, before launching — the bot-account plumbing, the `.pfw` removal,
the env file — and §7 is how to launch and what you find when you come back.

Everything below assumes the rest of the package is true as written; where this page and a step page
disagree, **this page wins for the autonomous run** and the step page wins for a human doing it by
hand.

---

## 1 · The linear order

The driver runs these in this order, one fresh Claude Code session per step, halting on the first
step whose "done when" does not pass. Track-A steps that the plan says to interleave with extraction
(A4, A5) are done *inside* the extraction steps for that pack, and the standalone A4/A5 rows are the
corpus-wide finish.

| # | Step | Page | What it delivers | Stops for you? |
|---|---|---|---|---|
| 1 | **A0** | [a0](a0-freeze-grammar.md) | the closed production list in Rec H | no |
| 2 | **A1** | [a1](a1-pilot-eviction.md) | the pilot: `issue-compliance-check` evicted, in place | no |
| 3 | **B0** | [b0](b0-harness-exec.md) | 265 shebangs + both gates + CLAUDE.md/AGENTS.md; `.claude/bin/cc-harness`; the `~/.local/bin` symlink | no |
| 4 | **B1** | [b1](b1-break-edges.md) | the nine edges | no |
| 5 | **B2** | [b2](b2-relocatability.md) | 44 rewrites to `${CLAUDE_SKILL_DIR}` / `cc-harness exec` | no |
| 6 | **B3** | [b3](b3-frontmatter-axes.md) | axes on all 71 + the qualified-name sweep | no |
| 7 | **A2** | [a2](a2-schema-and-gate.md) | `.claude/schemas/workflow.json`, `.claude/WorkflowSpec/` skeleton, `spec-gate.sh` | no |
| 8 | **A3** | [a3](a3-emitters.md) | `.claude/emitters/{claude,grok}.sh`, goldens | no |
| 9 | **B4** | [b4](b4-repos-and-marketplace.md) | the two local repos wired to the pre-created GitHub repos; marketplace registered in both hosts | no (repos pre-exist — §6) |
| 10 | **B5** | [b5](b5-prove-the-loop.md) | throwaway packs; arm 3; `dependencies` transitivity observed | **yes** — one live-session check (§3) |
| 11 | **B6** | [b6](b6-doctor-and-split.md) | `cc-harness doctor`, `pack split`, `sync` | no |
| 12 | **B7** | [b7](b7-extract-core.md) | `core` extracted, tagged, pushed, installed at user scope; symlink repointed | no |
| 13 | **B8** | [b8](b8-migrate-hooks.md) | core's 3 handlers, the inline handler, index rework, git hooks; **project hook deletion deferred to step 22** (§4) | no |
| 14 | **B9** | [b9](b9-extract-knowledge.md) | `knowledge` — with `wiki-audit`'s A4 port and A5 evictions | **yes** — live-session check |
| 15 | **B10** | [b10](b10-extract-remaining-packs.md) | `standards`, `vcs`, `swift`, `meta`, `plan-lifecycle` — each with its A4 ports, A5 evictions, hooks | no |
| 16 | **A4** | [a4](a4-migrate-workflows.md) | corpus-wide finish: all 13 specs, parity gate repointed, PRUNE_PREFIXES | no |
| 17 | **A5** | [a5](a5-evict-remaining.md) | corpus-wide finish: census clean | no |
| 18 | **B11** | [b11](b11-vendor-tier.md) | vendor tier — faithful forks only (§2) | no |
| 19 | **B12** | [b12](b12-split-commands.md) | 35 command files | no |
| 20 | **B13** | [b13](b13-collapse-families.md) | namespacing + the two forced collapses | **yes** — live-session check |
| 21 | **B14** | [b14](b14-archetypes.md) | `cc-harness new`, the `swiftui-app` archetype, **the sample project** at `$HR_WORK/sample-project` | no |
| 22 | **B8-final** | [b8](b8-migrate-hooks.md) §"Then, for both kinds" | delete every project-level hook declaration; untrack `settings.local.json`; verify single-fire | **yes** — you confirm before it fires (§4) |

The join the steps index marks — A3 before B9 — is honoured by position (8 < 14).

---

## 2 · The defaults — every "your call" in the step pages, decided

The driver passes these to each step's session as facts. Change them in the env file (§6.4) if you
disagree; do not leave them to the agent.

| Choice | Where the page defers | Default for the run |
|---|---|---|
| Install scope per pack | [§5.2 #2](../04-decisions.md#52-open), B7, B9, B10, B11 | `core`, `standards`, `vcs`, `meta`, `swift`, `knowledge`, `vendor` → **`--scope user`**; `plan-lifecycle` → **`--scope project`** in InductiveKeyPath and in the sample project. Grok follows: `~/.grok/config.toml` enables the user-scope packs; `plan-lifecycle` is enabled per project |
| `core → plan-archive` edge | B1 step 2 | the **conditional call** (`script-review` calls `cc-harness exec plan-index.sh` only when `plan-lifecycle` is installed) — keeps `core` free of methodology |
| Vendor hardening | B11 step 3 | **faithful forks only, zero hardening.** Every `pfw-*` gets `upstream.lock` + an empty `hardening/NOTES.md`; nothing is promoted to a script. If `~/.pfw/skills/` is absent at setup (§6.2), **B11 is skipped** and marked so in the state dir |
| Which `obsidian-*` merge | Rec D, B13 | merge `obsidian-cli` + `obsidian-markdown` into `obsidian`; keep `obsidian-defuddle` |
| Archetypes | B14 | exactly one: `swiftui-app.yaml` = enable `core standards vcs meta swift knowledge` at user scope, `plan-lifecycle` at project scope, scaffold via the existing `project-create` skill's SwiftUI-app archetype, run `cc-harness sync`, write `.claude/settings.json` `enabledPlugins` |
| Sample project | B14 | `$HR_WORK/sample-project`, name `HarnessSample`, created by `cc-harness new swiftui-app`; must `swift build` (or `tuist generate` + `xcodebuild`, whichever the archetype uses) clean |
| The `harness` CLI's shape beyond `exec` | Rec E | as listed in Rec E, bash 5 + `yq`, one file `bin/cc-harness` dispatching to `libexec/cc-harness-<verb>.sh` so no file exceeds the 300-line gate |
| `index.yaml` shape | F11 | `entries: [{name, kind: script\|workflow, whenToUse}]`, unqualified names, merged in pack-dependency order |
| Archetype/`cc-harness new` YAML | B14 | `name`, `packs: {user: [...], project: [...]}`, `scaffold: <project-create archetype>`, `post: [cc-harness sync]` |
| Emitted JS/Rhai style | Rec J | naïve, one statement per spec step, provenance header first, degradation note second |
| Commit identity in the pack repos | — | the bot's `HR_BOT_NAME` / `HR_BOT_EMAIL` (§6.3); commit messages `"<step>: <page title>"` |
| Xcode-build-expert cross-refs | Rec D, B1 step 6 | rewrite both to "use the Xcode MCP build tools" — no link target |

Anything not in this table and not in a step page is the agent's to design; it records what it chose
in `$HR_WORK/state/<step>/DECISIONS.md` so you can review it.

---

## 3 · Checks an unattended agent cannot run, and what it does instead

Three step pages verify something by **looking at a live interactive session** — typing `/tp-a:` and
seeing a menu, seeing `/knowledge:wiki-audit` offered, seeing four namespaced entries. A headless
`claude -p` session does not expose that menu (verified 2026-08-15: it reports "Unknown command" even
for installed plugins' commands), and a step's own session cannot restart itself. So:

| Step | The live check | Substitute the agent runs | What you check on return |
|---|---|---|---|
| B5 | `/tp-a:` offers `hello`; hook from `tp-b` fires; `<pack>/bin` on `PATH` | files present in `~/.claude/skills/tp-a/`; `claude --plugin-dir ~/.claude/skills/tp-a plugin details tp-a` lists the skill; a `claude -p 'run echo hi'` subprocess shows the `tp-b` hook's output in its transcript; `cc-harness exec --which hello.sh` resolves via arm 3 | one line: type `/tp-a:` |
| B9 | `/knowledge:` offers `wiki-audit`; Grok lists it | `~/.claude/plugins/cache/harness/knowledge/<ver>/workflows/wiki-audit.js` exists and is stamped; `grok -p 'list workflows'` names it after `cc-harness sync` | one line: type `/knowledge:` |
| B13 | `/knowledge:wiki:` offers four entries | the four files exist under `commands/wiki/`; `claude plugin validate --strict` clean | one line: type `/knowledge:wiki:` |
| B7, B10, B14 | "hooks fire exactly once" | a `claude -p` subprocess that trips each guard once and greps its transcript for exactly one denial | nothing |

The agent writes every substitute result to `$HR_WORK/state/<step>/done-when.log`, and appends the
one-line human checks to **`$HR_WORK/VERIFY-IN-SESSION.md`**. That file is the first thing you read
when you come back. **These three steps still stop the driver** (§5) — the agent's substitute passing
is necessary, not sufficient, and the plan's whole discipline is that a step is done by a command,
not by feeling done. You answer "verified" or "not verified — here is what I saw" and the driver
continues or the step is re-run with your observation.

---

## 4 · Self-modification guardrails

The run edits the tools its own sessions are running under: the PreToolUse gates, the shebang of
every hook handler, `settings.json`, the `PATH` shim. Four rules keep it from locking itself out:

1. **B0 step 0 runs with the language-policy hook disabled for that step only.** The step's session
   writes `.claude/settings.local.json` with a `hooks` override that omits
   `block-scripting-language-policy.sh`, does the 265-file rewrite plus the two gate scripts, runs
   `check-scripting-language-policy.sh` by hand until it passes, commits, and restores
   `settings.local.json`. `git-commit`'s gate runs the *new* rule because the script was rewritten in
   the same commit.
2. **The driver re-executes itself from a copy in `$HR_WORK/state/driver-copy/`** at launch, so the
   B0 rewrite of the driver's own shebang cannot corrupt a running bash process reading the file.
3. **Project-level hook deletion is the last thing the run does** (step 22), and it stops for your
   confirmation first. Until then both project hooks and pack hooks fire — the double-fire the plan
   warns about — which is annoying but safe; the reverse (deleting project hooks before the pack
   hooks are proven) is not.
4. **`~/.local/bin/cc-harness` is never left dangling.** B0 creates it → worktree copy; B7 repoints it →
   `$HR_WORK/harness-core/bin/cc-harness` **before** the deletion commit; every step's session runs
   `cc-harness --version` first and refuses to start if it fails, writing a needs-human file instead.

And one rule about *your* home directory: the run installs into `~/.claude` and `~/.grok` (that is
the point), but it never deletes anything there that it did not create, except the 20 `pfw-*`
symlinks — and only if you left them (§6.2 asks you to remove them yourself).

---

## 5 · The escalation protocol

Every step runs as a headless session (`claude -p … --dangerously-skip-permissions`; §7 explains why
that flag). A headless session cannot ask you anything. So the protocol is a file handshake, and the
**outer** session — the interactive one you launched the driver from — is what turns it into an
`AskUserQuestion` prompt:

```text
$HR_WORK/state/<step>/
  STARTED            timestamp; the driver wrote it
  DECISIONS.md       every design choice the step made that no page or default fixed
  done-when.log      the step's "done when" commands and their output, verbatim
  DONE               written by the step's session ONLY after done-when.log shows every check green
  NEEDS-HUMAN.md     written INSTEAD of DONE when the step is blocked on you (format below)
  ANSWER.md          written by the outer session from your AskUserQuestion reply; the step is re-run and reads it
  FAILED             written by the driver when the session exited without DONE or NEEDS-HUMAN, with the tail of its transcript
  transcript.jsonl   the full headless transcript (stream-json)
```

**`NEEDS-HUMAN.md` format** — the step's session must write it in this shape, because the outer
session turns it into a question with options:

```markdown
# <step> needs you

## What is blocked
One paragraph. What the step was doing, what it cannot decide or cannot see.

## What I need from you
A question, or a numbered list of exact things to do (commands, UI clicks), each with what to
report back.

## Options
1. <label> — what happens if you pick this
2. <label> — …
(3–4 max; the outer session offers exactly these plus "Other")

## What I already checked
The evidence, so you do not have to redo it.

## What happens after you answer
Which of the above the step reads from ANSWER.md and how it continues.
```

The **outer** session's loop (it is in [LAUNCH-PROMPT.md](driver/LAUNCH-PROMPT.md), which you paste
into a fresh interactive session): run `run-steps.sh --next`; on exit code 2, read
`NEEDS-HUMAN.md`, call `AskUserQuestion` with its options, write your reply to `ANSWER.md`, run
`--next` again; on exit 1, read `FAILED` and the transcript tail, and ask you whether to retry, skip,
or stop; on exit 0 with nothing left, report and stop. The outer session does **no step work
itself** — every edit happens in a headless step session, so the outer context stays small for the
whole run.

Steps 10, 14, 20 and 22 always end in `NEEDS-HUMAN.md` by design (§3, §4). Everything else asks only
when stuck.

---

## 6 · Setup — what you do before launching

### 6.1 Bot-account plumbing

Give the run a GitHub identity that is not yours, and confirm it can push to both repos without a
prompt. **State on this machine, 2026-08-16:** the bot is `rvsrvs-reduced`; the repos are
`ComputeCycles/cc-harness` and `ComputeCycles/cc-harness-core` (private, empty); the bot's SSH key is
`/Users/rvs/.ssh-reduced/rvsrvs-reduced` and is also its commit-signing key. Two things the preflight
found and you should know:

- **The key is passphrase-protected, so it must be in `ssh-agent`** or non-interactive git cannot
  sign with it: `ssh-add --apple-use-keychain ~/.ssh-reduced/rvsrvs-reduced` (once; the Keychain
  remembers the passphrase across reboots). And every ssh the run makes must **ignore
  `~/.ssh/config`** — yours names `~/.ssh/id_github` for `Host github.com`, and `IdentitiesOnly=yes`
  does *not* exclude config-listed keys, so without `-F /dev/null` that key is offered first and
  GitHub greets `rvsrvs`. `git-bot-config.sh` and the preflight therefore use
  `ssh -F /dev/null -i <key> -o IdentitiesOnly=yes`. The preflight fails if the key is not in the
  agent, and reports which GitHub account the key actually authenticates as.
- **`gh` as `rvsrvs-reduced` cannot see the two repos (404)** — the bot is not a collaborator. Only
  `gh`-based checks care (preflight warns rather than fails); git over SSH is what the steps use. To
  clear the warning: repo → Settings → Collaborators → add `rvsrvs-reduced` with **Write**, on both.

What the run does with this, mechanically ([driver/git-bot-config.sh](driver/git-bot-config.sh),
called by B4 in each pack repo): repo-local `user.name` / `user.email` = the bot,
`core.sshCommand = ssh -i <key> -o IdentitiesOnly=yes`, and `gpg.format=ssh` +
`user.signingkey=<key>` + `commit.gpgsign=true`. Your global git identity is untouched.

The general recipe, for another machine or another bot:

1. A bot GitHub account, member of the org or a collaborator (Write) on both repos.
2. Both repos created **empty** (no README/.gitignore/licence).
3. Either an SSH key registered on the bot's account (set `HR_BOT_SSH_KEY`, `HR_GIT_BASE=git@github.com:<org>`),
   or `gh auth login` as the bot + `gh auth setup-git` (set `HR_GIT_BASE=https://github.com/<org>`, leave
   `HR_BOT_SSH_KEY` empty). The preflight runs `git ls-remote` on both repos with exactly the
   configuration the steps will use and refuses to start if either prompts or fails.
4. `gh` scopes: `repo`; add `delete_repo` only if you want B4's back-out to delete the repos.

### 6.2 Remove the `pfw-*` symlinks

They are the one thing in `~/.claude/skills/` the run would otherwise delete for you (B11), and they
double-load once the vendor pack installs. Do it now:

```bash
ls -l ~/.claude/skills/ | grep -c 'pfw-.* -> '        # 20 today
find ~/.claude/skills -maxdepth 1 -name 'pfw-*' -type l -delete
ls ~/.claude/skills/ | grep -c pfw                    # 0
ls ~/.pfw/skills/ | wc -l                             # 20 — keep this; B11 forks FROM it
```

Keep `~/.pfw/skills/` itself: it is the upstream B11 forks from and pins in `upstream.lock`. If you
would rather drop the vendor tier entirely, delete `~/.pfw` too and B11 is skipped (§2).

### 6.3 Tools the preflight checks

All present on this machine on 2026-08-15; listed so a second machine can be prepared:
`claude` ≥ 2.1.223 (logged in), `grok` (logged in; `grok -p 'hi'` answers), bash 5 at
`/opt/homebrew/bin/bash`, `yq` v4 (mikefarah), `bats`, `git-filter-repo`, `node` (for the census),
`swift`/Xcode, `gh` (bot), `~/.local/bin` on `PATH`, `git config user.name`/`user.email` set
(overridden per repo by the bot identity from the env file), and the InductiveKeyPath worktree
**clean** (`git status --porcelain` empty — the auto-committer that runs in that worktree is fine,
but nothing may be uncommitted when a step starts, or its back-out is not a clean revert).

### 6.4 The env file

```bash
mkdir -p "$HR_WORK"          # the new folder you are giving the run
cp <plan>/05-steps/driver/harness-run.env.example "$HR_WORK/harness-run.env"
$EDITOR "$HR_WORK/harness-run.env"
```

Fill in `HR_REPO` (the InductiveKeyPath worktree the plan lives in), `HR_WORK`, `HR_GIT_BASE`,
`HR_BOT_NAME`, `HR_BOT_EMAIL`. Everything else has a default. The file is sourced by every step's
session, so its variables are what the step pages' `$REPO` / `$HR_WORK` / `$HR_GIT_BASE` mean.

### 6.5 Preflight

```bash
bash <plan>/05-steps/driver/preflight.sh "$HR_WORK/harness-run.env"
```

Exit 0 or it tells you exactly which of §6.1–6.4 is not done. Run it until it is green.

---

## 7 · Launch, and what you find when you come back

Start a **new interactive** Claude Code session in `$HR_REPO` and paste the contents of
[driver/LAUNCH-PROMPT.md](driver/LAUNCH-PROMPT.md) (with the env-file path filled in). That session
becomes the outer loop of §5. It will run steps 1–9 without asking, stop at 10 with a one-line
check for you, and so on down the table in §1.

**Why `--dangerously-skip-permissions` on the step sessions.** A headless session cannot answer a
permission prompt; without the flag, any Bash command outside the allowlist is silently *denied* and
the step fails for no reason you can see. The step sessions run in your account, on your machine,
editing your `~/.claude` — which is what you asked for — so the flag changes nothing about *what*
they may touch, only whether they stall. The outer session still runs under your normal permission
mode. If you would rather not, set `HR_CLAUDE_FLAGS` in the env file to
`--permission-mode acceptEdits --allowedTools 'Bash(*)'` and accept that some steps may stall on
tools outside Bash/Edit.

**When you come back:**

1. `cat $HR_WORK/VERIFY-IN-SESSION.md` — the live-session checks (§3), one line each.
2. `ls $HR_WORK/state/*/DONE` — which steps completed; `cat $HR_WORK/state/*/DECISIONS.md` — what
   the agent decided that no page fixed.
3. `claude plugin list`, `grok plugin list`, `cat ~/.grok/config.toml`, `ls ~/.grok/workflows/`,
   `readlink ~/.local/bin/cc-harness`, `cc-harness doctor` — the machine state.
4. `cd $HR_WORK/sample-project && claude` — the sample project, with `plan-lifecycle` at project
   scope and the rest at user scope. Type `/` and look.
5. `git -C $HR_REPO log --oneline | head -40` — one commit pair per extraction, revertible per pack.

If the driver stopped early, `state/<step>/FAILED` or `NEEDS-HUMAN.md` says why, and the outer
session's transcript has the conversation. `run-steps.sh --status` prints the table.

---

**Reads:** [Steps index](README.md) · [driver/README.md](driver/README.md) ·
[§9 target state](../09-target-state.md) · [audit §8 rev 8](../audit/08-revision-log.md)
