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
| "`core` installs a `harness` shim on PATH" (no mechanism) | `core/bin/harness`; Claude Code prepends `<pack>/bin` automatically, and a `~/.local/bin` symlink covers Grok and QuillCode | three plugin `bin/` dirs observed on `PATH`, none of which ship one |
| "44 skills need a cross-pack ref" | ~26 call sites | 44 is F5's `git rev-parse` count; cross-pack is a subset |
| "`plugins: []` is valid and installable" | loads, but fails `--strict` | `⚠ plugins: Marketplace has no plugins defined` |
| "a command is a single flat file and cannot own a directory" | it cannot own an *adjacent resource directory*; subdirectories namespace it | `commands/wiki/lint.md` → `/wiki:lint`, validated |
| "every real-world entry pins both `ref` and `sha`" | `sha` is universal; `ref` is a `git-subdir` convention | 82/83 `git-subdir` carry both; 150/150 `url` carry `sha` alone |
| sequence built `harness exec` in two different steps | one step, [B0](../05-steps/b0-harness-exec.md), first | — |
| no emitter anywhere in the sequence | [Rec J](../03-recommendations/J-emitter-implementation.md) + steps A0–A4 | — |
| `metadata.pack` had no value for project-local skills | `project` added | — |
| 15 linear steps | two tracks, one page per step, each with a "done when" command | — |

Also demoted to open: Xcode ACP support and the `xcode-build-expert` deferral, both asserted with no
citation.

## Rev 5 — Grok Build reads the same packs

**Was:** [F1](../02-findings/01-multi-runtime.md) held that "Claude Code plugins … have no concept of
`.grok/`. A plugin-only architecture silently drops the Rhai half and breaks parity", and
[Rec B](../03-recommendations/B-pack-repos.md) built a split delivery model on it — plugins for
Claude, `harness sync` for Grok.

**Is:** Grok Build has a native plugin and marketplace system that reads Claude's manifests. One
pack, one marketplace index, both hosts. `harness sync` survives only for workflows and rules.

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

---

**See also:** [§7 — the second review](07-second-review.md) ·
[§3 — corrected facts from the first review](03-corrected-facts.md)
