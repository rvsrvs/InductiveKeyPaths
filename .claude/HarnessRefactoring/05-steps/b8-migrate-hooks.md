# B8 · Migrate the hooks — both kinds

*Track B, step 8.* Up: [Steps](README.md) · [Map](../README.md)

**Precondition** — [B7](b7-extract-core.md), and enough of
[B10](b10-extract-remaining-packs.md) that each hook's owning pack exists. In practice this step
interleaves with B10 rather than strictly preceding it: a pack takes its hooks with it. Concretely:
`core`'s three handlers, the inline-handler extraction, the executable-index rework and the git-hook
work happen **now**, right after B7; `vcs`, `swift`, `standards` and `plan-lifecycle` each take
their handler in their own B10 commit. The "done when" below is checked once at the end of B10.

## The inventory — count handlers, not groups

`settings.json` nests two levels: each entry under an event is a **matcher group** with its own array
of handler commands. Counting groups undercounts the work:

| | Count |
|---|---|
| matcher groups in `settings.json` | 5 |
| handler commands in `settings.json` | **7** |
| handler commands in **`settings.local.json`** | **1** — a second, easily-missed scope |
| handler **scripts** on disk | 7 |
| handlers that are **inline shell in the JSON**, not a file | **1** |
| **git** hooks in `.claude/hooks/` | **2** — a different mechanism entirely |

Moving whole groups is fine — handlers travel inside them. The trap is downstream: build five handler
files and you lose three.

## 1 · LLM hooks go with their pack, not all to core

Sending them all to `core/hooks/hooks.json` fails for the same reason the script assignment avoids
it: these guards are domain-specific, and a project that enables only `core` should not inherit a
Swift formatter.

| Handler | Event · matcher | Pack | Why |
|---|---|---|---|
| `block-master-push.sh` | PreToolUse · `Bash` | **vcs** | guards a git operation |
| `block-raw-build.sh` | PreToolUse · `Bash` | **swift** | denies `xcodebuild` / `swift build` / `swift test`, redirects to the Xcode MCP tools |
| `block-zsh-hazards.sh` | PreToolUse · `Bash` | **core** | the Bash tool runs zsh, where `mapfile` silently yields an empty array. Protects every pack's scripts |
| `block-scripting-language-policy.sh` | PreToolUse · `Edit\|Write\|MultiEdit\|Bash` | **standards** | it *is* [§10](../10-language-policy.md), enforced |
| `block-plan-file-edit.sh` | PreToolUse · `Edit\|Write\|MultiEdit` | **plan-lifecycle** | guards `plans/` |
| `surface-executable-index.sh` | SessionStart | **core** | pack-set-wide catalog ([F11](../02-findings/11-executable-index.md)) |
| *(inline)* settings.json allow-rule guard | PostToolUse · `Edit\|Write` | **core** | guards the harness's own config |
| `post-edit-swiftformat.sh` | PostToolUse · `Edit\|Write` | **swift** | currently declared in `settings.local.json` |

**Extract the inline handler first.** The PostToolUse guard is ~300 characters of bash-with-`jq`
embedded directly in the JSON — it blocks absolute paths in `settings.json` allow rules. It cannot
move until it is a file. Write it as `core/hooks-handlers/check-settings-allow-paths.sh`, and convert
its `jq` to `yq` while you are there ([§10](../10-language-policy.md)).

**What you give up, knowingly:** ordering across packs. Within one `hooks.json` the order is yours;
across five it is not. None of these eight depends on running before another — they are independent
guards that each either deny or exit 0 — so this costs nothing today. Add a `cc-harness doctor` check
that no two packs register handlers on the same event *and* matcher, so the day it starts to matter
you find out then rather than later.

## 2 · `settings.local.json` — migrate the hook, untrack the file

It declares the swiftformat PostToolUse hook and is **tracked in git**, though `.local.`
conventionally means personal and ignored. Move the hook into `swift`, then
`git rm --cached .claude/settings.local.json` and add it to `.gitignore`. Otherwise two files declare
hooks, only one is documented, and anyone cloning inherits a declaration pointing at a path that no
longer exists once `swift` extracts.

## 3 · The two **git** hooks — a fourth artifact class

`.claude/hooks/post-merge` and `post-rebase` are git hooks, not Claude hooks. They warn when
`plans/INDEX.md` has drifted from git tags, so they belong to **plan-lifecycle**. Two bugs are live
right now:

- **`post-merge` has already drifted.** Source is 694 bytes; the installed `.git/hooks/post-merge` is
  2,113. The copy that runs is not the copy you maintain.
- **`post-rebase` is not a git hook.** Git has `pre-rebase` and `post-rewrite`; there is no
  `post-rebase`. It has never fired, while `plan-archive/SKILL.md:214` instructs you to install it —
  false confidence rather than a missing warning.

**Fix, decided 2026-08-15:**

1. **Rename `post-rebase` → `post-rewrite`**, and *read the body before shipping it*. `post-rewrite`
   is not a drop-in: it receives rewritten-commit pairs on stdin, and it fires after
   `commit --amend` as well as after a rebase. The existing body was written for a hook that never
   ran, so it has never been exercised at all.
2. **Install via `core.hooksPath`.** Packs own the sources; `cc-harness sync` materialises them into a
   project-local `.githooks/`; a one-time `git config core.hooksPath .githooks` points git at it.
   Same shape as the `.grok/workflows/` sync, so one mechanism covers both and
   `cc-harness doctor --sync-drift` covers both.
   - **Know what this costs:** `core.hooksPath` *replaces* `.git/hooks` wholesale. Any other tool
     that installs a git hook (a future `husky`, a vendor SDK) silently stops working. Have
     `cc-harness doctor` warn when `.git/hooks/` holds a non-`.sample` file, so that failure is visible.
   - **Worktrees:** `.git/hooks` resolves to the *common* dir and is shared across worktrees, but
     `core.hooksPath` is an ordinary config key. `cc-harness sync` should set it when unset and leave a
     foreign value alone.
3. A plugin **cannot** install a git hook — `.git/hooks/` is neither version-controlled nor a plugin
   surface. That is why sync does it rather than the pack.

## Then, for both kinds

`$CLAUDE_PROJECT_DIR` → `${CLAUDE_PLUGIN_ROOT}` is a **semantic change, not a rename**: it repoints
from the project tree to the plugin cache. Verify each handler still finds its inputs.

**Delete every project-level declaration in the same commit as the pack gains it.** Project settings
hooks and plugin hooks both fire, so a partial migration double-runs every guard.

**Carry the executable-index fix** ([F11](../02-findings/11-executable-index.md)). All three of its
moving parts break at once: `build-executable-index.sh` walks directories that will not exist and must
take the installed pack set as input; the catalog must become pack-set-relative or it advertises
tooling the project does not have; and `surface-executable-index.sh` resolves `${CLAUDE_PROJECT_DIR}`
to find an index that cannot live under `${CLAUDE_PLUGIN_ROOT}`. The hook and its data source move
together, or SessionStart silently surfaces nothing. Concretely: each pack gains an `index.yaml`
(`name`, `kind`, `whenToUse` per executable), `cc-harness sync` merges them into
`<repo>/.claude/scripts/INDEX.md` in pack-dependency order, and the hook reads that file via
`${CLAUDE_PROJECT_DIR}` — which is *correct* here, because the index is a project-scope sync artifact.
Workflow entries are written qualified (`/meta:stop-review-sweep`), because that is the name the
harness answers to after extraction.

## Done when

```bash
# no hook declarations left in either project settings file
python3 -c "import json;print(json.load(open('.claude/settings.json')).get('hooks'))"   # None
git ls-files --error-unmatch .claude/settings.local.json 2>/dev/null && echo "STILL TRACKED"

# all 8 handlers are files, spread across five packs
find $HR_WORK/harness/packs $HR_WORK/harness-core -name hooks.json | wc -l   # 5

# guards fire exactly once — trip one deliberately and count the output

# git hooks
git config --get core.hooksPath                           # .githooks
ls .githooks/                                             # post-merge  post-rewrite
cc-harness doctor --sync-drift                               # exits 0
ls "$(git rev-parse --git-common-dir)/hooks/" | grep -v '\.sample$'   # empty — nothing stale left
```

## Back out by

Restore both settings files from the parent commit **and** remove the packs' `hooks.json` in the same
revert — reverting one half is the double-fire bug. For git hooks,
`git config --unset core.hooksPath` restores the previous behaviour immediately.

**Size** — 2–3 days. The index rework and the inline-handler extraction are most of it.

---

**Reads:** [F11](../02-findings/11-executable-index.md) ·
[H4](../audit/02-design-holes.md#h4--the-executable-index-does-not-survive-extraction-found-while-checking-c6) ·
[§7.4](../06-reference-schemas.md#74-hookshooksjson) ·
[§9 target state](../09-target-state.md)
