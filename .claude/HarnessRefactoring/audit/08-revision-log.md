# Audit §8 — Revision log

Up: [Audit index](README.md) · [Map](../README.md)

**The design pages state what is true. This page records what they used to say.**

That division is deliberate. A reader of [Rec B](../03-recommendations/B-pack-repos.md) or
[§9](../09-target-state.md) should find a correct description of the system, not a correct
description wrapped in an argument with an earlier draft. When a design page carried both, the
correction crowded out the content and every reader paid for a mistake only one reader made.

So: corrections live here, with their evidence. If you want to know *why* the design says what it
says, or to check that a change was made on evidence rather than taste, this is the page.

[§7 — the second review](07-second-review.md) covers rev 4 in full and is not repeated here.

---

## Rev 4 — the second adversarial review

Full write-up: [§7](07-second-review.md). Summary of what changed in the design pages:

| Was | Is | Evidence |
|---|---|---|
| "`plugin.json` has no dependency field; `requires:` is your convention" | `dependencies` is a native array of `plugin@marketplace` | `claude plugin validate --strict` accepts it and warns on genuinely unknown keys |
| "`core` installs a `harness` shim on PATH" (no mechanism) | `core/bin/cc-harness`; Claude Code prepends `<pack>/bin` automatically, and a `~/.local/bin` symlink covers Grok and QuillCode | three plugin `bin/` dirs observed on `PATH`, none of which ship one |
| "44 skills need a cross-pack ref" | ~26 call sites | 44 is F5's `git rev-parse` count; cross-pack is a subset |
| "`plugins: []` is valid and installable" | loads, but fails `--strict` | `⚠ plugins: Marketplace has no plugins defined` |
| "a command is a single flat file and cannot own a directory" | it cannot own an *adjacent resource directory*; subdirectories namespace it | `commands/wiki/lint.md` → `/wiki:lint`, validated |
| "every real-world entry pins both `ref` and `sha`" | `sha` is universal; `ref` is a `git-subdir` convention | 82/83 `git-subdir` carry both; 150/150 `url` carry `sha` alone |
| sequence built `cc-harness exec` in two different steps | one step, [B0](../05-steps/b0-harness-exec.md), first | — |
| no emitter anywhere in the sequence | [Rec J](../03-recommendations/J-emitter-implementation.md) + steps A0–A4 | — |
| `metadata.pack` had no value for project-local skills | `project` added | — |
| 15 linear steps | two tracks, one page per step, each with a "done when" command | — |

Also demoted to open: Xcode ACP support and the `xcode-build-expert` deferral, both asserted with no
citation.

## Rev 5 — Grok Build reads the same packs

**Was:** [F1](../02-findings/01-multi-runtime.md) held that "Claude Code plugins … have no concept of
`.grok/`. A plugin-only architecture silently drops the Rhai half and breaks parity", and
[Rec B](../03-recommendations/B-pack-repos.md) built a split delivery model on it — plugins for
Claude, `cc-harness sync` for Grok.

**Is:** Grok Build has a native plugin and marketplace system that reads Claude's manifests. One
pack, one marketplace index, both hosts. `cc-harness sync` survives only for workflows and rules.

**Evidence:**

```text
$ grok plugin validate <a pack with .claude-plugin/plugin.json>
Plugin manifest is valid.
  components: 1 skill dir(s), 1 command dir(s), 0 agent dir(s)

$ grok plugin marketplace add <a repo with .claude-plugin/marketplace.json>
Added marketplace source: mkt2

$ grok plugin list --json --available   →  "name": "core", "marketplace": "mkt2", "skill_count": 1
```

Grok's docs: it "also accepts … the `.claude-plugin/` equivalents"; settings may live at
`~/.grok/settings.json` **or `~/.claude/settings.json`". A Grok plugin carries `skills/`,
`commands/`, `agents/`, `hooks/hooks.json`, `.mcp.json` — **not** workflows, which it discovers from
`<repo>/.grok/workflows/` and `~/.grok/workflows/`.

**Knock-on:** [H3](02-design-holes.md)'s re-vendoring problem largely dissolves, because
`~/.grok/workflows/` is a *user* scope — sync once per machine rather than into every repo.

Also in rev 5: the 105 shared scripts and libs were assigned to packs (the plan had assigned 5), and
the workflow counts per pack were corrected — the tree has plan-lifecycle 7 and meta 5, not 8 and 4.

## Rev 6 — the language policy, written down

**Was:** implicit. `check-scripting-language-policy.sh` enforced a policy at `git-commit` and via a
PreToolUse hook, but nothing stated it, and two design decisions had drifted into conflict with it.

**Is:** [§10](../10-language-policy.md). Authored tooling is Markdown, Swift or bash 5; interop
dialects (js, rhai, …) are generated. Config we invent is YAML; JSON only where a host mandates it.

**Two conflicts it exposed:**

| Conflict | Resolution |
|---|---|
| [F6](../02-findings/06-homebrew-prefix.md)'s `#!/usr/bin/env bash` + re-exec vs facet (a), which required the literal `#!/opt/homebrew/bin/bash` on all 61/61 scripts | Amend facet (a) to require the env shebang **plus the bash-5 guard preamble before any other executable line**. Stricter than what it replaces: it asserts the version at runtime instead of inferring it from a path |
| [Rec J](../03-recommendations/J-emitter-implementation.md)'s Node front end vs facet (b), which allows `.js` only under `.claude/workflows/` | Emitter language moved to [§5.2 open](../04-decisions.md#52-open): bash 5 + `yq`, an explicit `.mjs` amendment, or Swift |

Also in rev 6: `jq` dropped in favour of `yq` alone, since mikefarah `yq` reads JSON natively and
emits it — verified against `installed_plugins.json`.

## Rev 7 — hooks, and the standards pack

**Hooks — the inventory was wrong.** The plan said "5 declarations". `settings.json` nests matcher
groups over handler commands, so the truth is 5 groups but **7 handler commands**, plus **1 more in
`settings.local.json`** (a scope the plan never named, and which is tracked in git), of which **1 is
inline shell embedded in the JSON** rather than a file. Separately, `.claude/hooks/` holds **2 git
hooks** — a fourth artifact class no page had mentioned.

Two live bugs found in those git hooks:

- `.git/hooks/post-merge` is 2,113 bytes against a 694-byte source — the copy that runs is not the
  copy maintained.
- `post-rebase` **is not a git hook name**. Git has `pre-rebase` and `post-rewrite`. The file has
  never fired, while `plan-archive/SKILL.md:214` instructs installing it.

**Was:** all hooks move to `core/hooks/hooks.json`.
**Is:** hooks distribute to the pack whose domain they guard; git hooks install via `core.hooksPath`
pointing at a synced `.githooks/`.

**Standards pack.** `coding-standards` had been assigned to `swift`. Two problems: `references/`
already held five subtrees of which only one is Swift (swift 42 files/5,238 lines; bash 2/635;
context 3/304; workflow 2/234; governance 5/70), and its fan-in is **27 skills spanning every pack**,
including `core` — making `core → swift` an inversion larger than any edge
[F9](../02-findings/09-not-a-dag.md) found. `standards` now owns the whole hierarchy, the skill, both
scripts, and the language-policy hook.

That also settles a placement made one revision earlier: `check-coding-standards-index.sh` had gone
to `knowledge`, which was right without a standards pack and wrong with one. It creates no cross-pack
edge now, so F9's edge set stays at nine.

## Rev 8 — the third review: toolchain re-probed, plan made implementable end to end

**Reviewed:** 2026-08-15 · **Against:** `claude` 2.1.223 (live session `PATH`, `claude plugin
--help`, `claude plugin validate --strict`, `claude --plugin-dir … plugin details`), `grok` 1.0.3 and
its bundled docs, the published Claude Code docs (`plugins`, `plugins-reference`, `skills`,
`workflows`, `hooks`), and the tree (workflow list, hook inventory, the AST census re-run).
**Brief:** read the package as the person about to implement it, with little sysadmin background;
find anything that would strand the migration or send them to a command that does not work.
**Outcome:** the architecture holds. Five toolchain facts were wrong or incomplete — two of them
change delivery mechanics — and the numbers had drifted between pages after rev 5–7. All applied.

### A · Toolchain facts corrected

| Was | Is | Evidence |
|---|---|---|
| "`<pack>/bin` is **prepended** to `PATH`; empirical" | On `PATH` is **documented** ("executables added to the Bash tool's `PATH` while the plugin is enabled"); the order is **appended** — positions 36–40 of 40 in a live session, after `~/.local/bin` at 34. The `~/.local/bin` symlink is therefore the primary route on this machine and `core/bin` the fallback | `echo "$PATH" \| tr ':' '\n' \| grep -n plugins`; docs `plugins.md` |
| "a plugin — in either host — does **not** carry workflows; `cc-harness sync` delivers them" | **Claude Code plugins ship `workflows/`**, namespaced `/<plugin>:<meta.name>`; `~/.claude/workflows/` is a documented user scope. Only Grok lacks a plugin workflow surface. Claude-side sync is deleted; the pack's `workflows/` holds spec + generated `.js`, `generated/grok/` holds the `.rhai` | docs `workflows.md` § "Distribute a workflow in a plugin"; Grok `09-plugins.md` component list has no workflows |
| "`commands/wiki/lint.md` → `/wiki:lint`, verified" | `→ /<pack>:wiki:lint`; **every** `.md` under `commands/` becomes an entry with `:`-joined path segments; `claude plugin details` does not list nested commands (or workflows), so `validate`/`details` are not evidence of loading — a live session is | this session's own skill list contains `create-plan:references:phase-gate` from `~/.claude/commands/create-plan/references/phase-gate.md`; `--plugin-dir` probe: flat command counted, nested one not |
| "`dependencies` transitivity is unverified" | Documented: "auto-installs required plugins and enables them transitively". Still to be *observed* in B5. Grok has no such field, so `doctor` keeps a Grok-side check | docs `plugins-reference.md` |
| (unstated) `enabledPlugins` behaviour | Documented: it enables an installed plugin, does **not** install (as of 2.1.195). `cc-harness new` must script `marketplace add` + `install` | docs `discover-plugins.md` |
| "`hide-from-slash-command-tool` — documented" | Present in the shipped marketplace corpus, absent from the docs → *corpus only* | docs `skills.md` frontmatter reference |
| `--strict` requirements | `plugin.json` needs `author`; `marketplace.json` needs `description`, or `--strict` fails | validator probe |

### B · Design gaps closed

- **The workflow tooling had no home.** `emitters/`, `schemas/`, the Swift front end and the golden
  tests were drawn at the *monorepo root* — outside every installable pack, unreachable by `harness`
  in the plugin cache, and undelivered to any second machine. Now: `harness-core/{emitters,schemas,WorkflowSpec}/`;
  `.claude/{emitters,schemas,WorkflowSpec}/` during track A; moved in B7. `sync` builds
  `workflow-emit` on demand ([Rec G](../03-recommendations/G-repo-and-marketplace-topology.md),
  [Rec J](../03-recommendations/J-emitter-implementation.md)).
- **`cc-harness sync` was needed at B8/B9 and built at B14.** Now built in B6 with `doctor` and `split`;
  B14 only retires the `portable-pack` skill.
- **Same-pack cross-skill refs were to be rewritten to `${CLAUDE_PLUGIN_ROOT}` in B2** — which is
  unset until a pack is a plugin (B7+), so the tree would have been broken for weeks, the exact
  stranding SR-B2 fixed for the cross-pack class. Now `cc-harness exec` for both classes;
  `${CLAUDE_SKILL_DIR}` for own-resource; `${CLAUDE_PLUGIN_ROOT}` only in `hooks.json`.
- **The `~/.local/bin` symlink pointed at the worktree copy of `bin/cc-harness` forever.** B7 repoints it
  at the `harness-core` clone; `doctor` checks version agreement.
- **`standards` was in no extraction step.** B10 now extracts it first.
- **Hyphenated step ids** (`write-label.ok`) are ambiguous once `-` is subtraction. Ids and arg names
  are identifiers; §7.5 fixed; schema and gate enforce it (Rec H, A0, A2).
- **B4 asked three questions §5.1 had already answered** and gave no `gh`/SSH/org instructions.
  Rewritten as a step-by-step page with preflight checks; the `gh` active account and the SSH
  identity on this machine are recorded so the org-membership check is not a surprise.
- **`.grok/workflows/` "gitignored"** would have ignored per-project overrides too. Sync now writes a
  `.gitignore` listing exactly the files it owns.

### C · Commands in "done when" blocks that did not work

- `workflow-census.mjs` had a hardcoded worktree path, could not be run from the repo (acorn is not
  vendored and ESM resolves imports from the script's location), took no flags — A1/A5 invoked
  `--regex-literals` / `--member-calls`, which do not exist — and **counted 0 regex literals** because
  it visited a node type acorn does not emit (`RegExpLiteral`; acorn uses `Literal` with `regex`).
  Fixed: argv path, correct visitor, a per-file `regex=N det=M` block; re-run confirms 154 / 20.
  Every step now uses the same documented invocation (steps index).
- A0's "done when" greps passed on the untouched tree; now they test for the `## Productions` and
  `## Excluded` sections that do not yet exist.
- `swift run workflow-emit` needs `--package-path`; A2/A3 paths made explicit.
- B7 installed core with an `https://…/<you>/` URL; now the SSH `ComputeCycles` form, with the tag
  pushed first.

### D · Numbers reconciled

| Item | Was (somewhere) | Is (everywhere) |
|---|---|---|
| workflows per pack | plan-lifecycle 8 / meta 4 (Rec B, §5.1) | **7 / 5** (tree; §9.4 was already right) |
| Rec B row sum | "92" | **91** |
| `invocation` tally | 43 discovered · 17 explicit · 8 both (Rec D §"Residue", B3, §9.8 "25 command files") | **34 explicit · 1 both · 33 discovered · 3 out**; **35** command files |
| `swift` pack size | "14 → 13" | 14 → 13 → **12** (after `coding-standards` → `standards`) |
| hooks | "5 hooks" (steps index, §9.10) | 5 groups · **8 handlers** · 2 git hooks |
| cross-pack call sites | "44 skills" (Rec G) | **~26 skill-instances** |
| Rec F "three rules" | — | **two** |
| Rec E/README "A through I" / "Node front end" | — | A through **J**; **Swift** front end |
| Rec B `Depends on` column | omitted `standards` | every pack but `core`/`vendor` depends on `standards`, matching the mermaid |
| Rec D family table | `wiki-*`/`skill-*`/`issue-*`/`workflow-*` "explicit" | mixed; only the explicit members are namespaced |
| §5.2 / audit §6 pointers to "open #1/#2/#4" | stale | repointed |

### D2 · Added for the unattended run

[05-steps/autonomous-run.md](../05-steps/autonomous-run.md) — the linear order, the defaults for
every deferred choice, the substitute checks for the three live-session verifications, the
self-modification guardrails, the file-handshake escalation protocol, and the once-only setup (bot
account, `.pfw` symlink removal, env file). [05-steps/driver/](../05-steps/driver/README.md) —
`preflight.sh`, `run-steps.sh` (one `claude -p` session per step, `DONE` / `NEEDS-HUMAN.md` /
`FAILED` handshake), `steps.tsv`, `step-prompt.md`, `LAUNCH-PROMPT.md`. Step pages were
parametrised on `$HR_WORK` (repos, census, sample project) and `$HR_GIT_BASE` (URL form) so the
same pages serve a hand run and the driver. Driver mechanics smoke-tested 2026-08-15 (stdin prompt,
stream-json transcript, `DONE` detection, unanswered-question guard, attempt history).

### E · What is right, and was checked again

`git-filter-repo`, `yq` v4 (mikefarah), `bats`, `gh` (authenticated), SSH to GitHub, `grok` with a
plugin/marketplace CLI that reads `.claude-plugin/`, `~/.grok/workflows/` as a documented user scope,
`claude plugin init|tag|prune|validate|marketplace`, `--scope user|project|local`,
`installed_plugins.json` `"version": 2` and the `cache/<marketplace>/<plugin>/<version>/` layout,
`${CLAUDE_SKILL_DIR}` (documented, used by 9 skills), the F6 bash-5 preamble, 25 cross-skill edges,
19 `/name` signatures, 44 `rev-parse` users, 71 / 13 / 13 / 61 / 44.

## Rev 9 — the run corrections

The autonomous run (2026-08-16, 22/22 steps) found four places where the pages said one thing
and the toolchain did another; the operator ruled on each on 2026-08-17. Full context:
`$HR_WORK/VERIFY-IN-SESSION.md` and `state/<step>/DECISIONS.md`.

| Was | Is | Evidence / ruling |
|---|---|---|
| `core` marketplace entry is `git-subdir` + `"path": "."`, pinned by `ref` + `sha` ([§7.1](../06-reference-schemas.md), [B7](../05-steps/b7-extract-core.md)) | `core` is a whole repo → `url` form, pinned by `sha` alone; `git-subdir` with `.` installs an **empty** pack and Grok rejects it | b7: Claude Code writes sparse pattern `/*` + `!/*/` for path `.`; corrected in both pages |
| `cc-harness sync` writes; `--dry-run` previews (usage text) — but the code defaulted to dry-run and only an undocumented `--apply` wrote | default writes (core 0.8.4); `--apply` is a no-op alias; archetype post step is bare `cc-harness sync` | b14 flag; ruling 5a. Every other verb acts by default |
| the merged `.claude/scripts/INDEX.md` carries an `approved` column | no `approved` column: shipping in a released pack *is* the approval; "approved-first" ordering is pack-dependency order | b8: `index.yaml` shape is `{name, kind, whenToUse}`; the 12 `approved: no` rows were not approval decisions. Ruling 5b: not restored |
| `swift`'s `block-raw-build` guard denies raw builds in every project the pack is enabled in | opt-in per project via the `.claude/build-via-xcode-mcp` marker | b14: a `cc-harness new` project otherwise inherits a machine-wide denial of its only build path — the wrong pack boundary. Ruling 5d: kept; noted in project `CLAUDE.md` |

Also from the run, not a page correction: `cc-harness doctor --hook-collision` compares matchers
per tool (an `A\|B` matcher contends with `B`) and honours each pack's `hooks/order.yaml`
order-independence declaration (core 0.8.2); `cc-harness --version` is read from `plugin.json`
(core 0.8.3); the pack repos follow the same PR + squash-merge + signed-commit process as this
repo, working in `.worktrees/slot1` on `wt/slot1`, and `main` is the published surface — the
per-step tags are historical.

---

**See also:** [§7 — the second review](07-second-review.md) ·
[§3 — corrected facts from the first review](03-corrected-facts.md)
