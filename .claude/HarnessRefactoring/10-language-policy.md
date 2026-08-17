# Language policy — what we author, what we merely emit

*Up: [Map](README.md)*

**The rule, in one sentence:** tooling we author is **Markdown, Swift, or bash 5**; everything else in
the tree exists because some host requires it, and should be **generated rather than written**.

The principle is already enforced by a live gate — `check-scripting-language-policy.sh`, wired into
the `git-commit` gate *and* a `block-scripting-language-policy.sh` PreToolUse hook. This page states
it, so that widening it is a deliberate edit rather than a drift
([§10.5](#105-how-to-add-a-language)).

## 10.1 Two tiers, and the line between them

| Tier | Languages | Who chose it | Rule |
|---|---|---|---|
| **First-party** | Markdown · Swift · bash 5 | **us** | author freely |
| **Interop** | JavaScript · Rhai · *(TypeScript, and more to come)* | **the host** | generate; never hand-write |

The line is **not** about which languages are good. It is about **who decided**. Markdown, Swift and
bash 5 are chosen; JavaScript is what Claude Code's workflow runtime speaks and Rhai is what Grok
Build's speaks. We have no vote on those, and the set is **open** — a fourth host arrives with a
fifth dialect, and this table grows without any of the reasoning changing.

That framing is what makes the interop tier tractable. If a language is imposed on us, the correct
response is not to become fluent in it in N places; it is to write the thing once in the first-party
tier and emit the dialect. **The language policy and the emitter thesis
([Rec A](03-recommendations/A-workflows-orchestrate.md), [Rec J](03-recommendations/J-emitter-implementation.md))
are the same principle stated twice** — and
[F2](02-findings/02-divergent-hand-ports.md) is what it looks like when the principle is not applied:
13 JavaScript workflows and 13 hand-ported Rhai ones, diverged, with a gate too weak to notice.

**Data formats are not languages — but the same authored/imposed line applies.**

| | Format | Why |
|---|---|---|
| **We author** | **YAML** | one format, and `yq` already reads and writes it |
| **A host imposes** | JSON — `plugin.json`, `marketplace.json`, `hooks.json`, `settings.json`, `installed_plugins.json` | not our choice; JSON is the *interop* data format exactly as JS is the interop language |

So: **any config file we invent is YAML.** That covers `archetypes/*.yaml`, `upstream.lock`, and
anything `harness` grows later. JSON appears only where a host reads it.

`installed_plugins.json` is the clearest case — it is Claude Code's own state file, we only ever read
it, and it stays JSON because it is not ours.

**One tool, not two: `yq`.** mikefarah `yq` v4 reads JSON natively (auto-detected by extension) and
emits it (`-o json`), so it covers both columns and `jq` becomes unnecessary. The repo already has
`lib/yq-helpers.sh` enforcing mikefarah-not-python `yq`, and it lands in `core`
([§9.6](09-target-state.md#96-scripts--the-derived-assignment)).

> **The principle extends, and you can take it as far as it pays.** Because `yq -o json` exists, a
> host-mandated JSON manifest can be *generated* from a YAML source, exactly as `.js` and `.rhai` are
> generated from a workflow spec. Worth it for `marketplace.json` — 7 packs, pinned `ref`/`sha`, and
> `claude plugin tag` cross-checks it against each `plugin.json`. Not worth it for a six-line
> `plugin.json`. The rule is that YAML is the *source* wherever a source exists; whether you generate
> or hand-maintain the JSON is a cost call per file.

## 10.2 What each first-party language is actually for

| Language | Carries | Notes |
|---|---|---|
| **Markdown** | skills, commands, rules, references, plans, this package | By volume, most of the harness. `coding-standards/references/` alone is ~6,500 lines |
| **bash 5** | the entire mechanism layer — 61 scripts + 44 libs, `bin/cc-harness`, hook handlers | Where decisions get made ([Rec A, Move 1](03-recommendations/A-workflows-orchestrate.md)) |
| **Swift** | the product, and QuillCode / `swift-acp` | Today it authors no *harness* tooling; the spec runner is where it would ([§5.1](04-decisions.md#51-settled)) |

Bash 5 specifically, never `/bin/bash` — Apple ships 3.2, and the whole mechanism layer uses bash-5
constructs. See [F6](02-findings/06-homebrew-prefix.md).

## 10.3 The rule is already enforced — and it already knows about "authored"

`check-scripting-language-policy.sh` encodes one policy in four facets:

| Facet | Rule |
|---|---|
| (a) | every tracked shell script starts with `#!/usr/bin/env bash` **and carries the bash-5 guard preamble** — see [§10.4](#104-the-bash-5-guarantee-and-one-open-conflict) |
| (b) | a tracked `.js` is permitted **only** under `.claude/workflows/` |
| (b2) | a tracked `.rhai` is permitted **only** under `.grok/workflows/` |
| (c) | `.py` and `.pl` fail — extensible via a single `EXTRA_INTERP=(py pl)` array |

Two details in it matter more than they look:

**It already draws the authored/generated line.** Its own comment: *"The policy governs authored
code, so the default scan prunes these"* — `PRUNE_PREFIXES=(docs/)` exists because the DocC site is
build output. That is [§10.1](#101-two-tiers-and-the-line-between-them)'s distinction, already
implemented.

**Facets (b) and (b2) are path allowlists because those files are currently authored.** After
[A4](05-steps/a4-migrate-workflows.md) the `.js` and `.rhai` are emitted from
`*.workflow.yaml`, so they become generated output and belong in `PRUNE_PREFIXES` instead. **The
policy gets simpler as the refactor lands** — two allowlists collapse into one prune rule. That is a
good check that the refactor is going the right way.

`governance/` is the documented escape hatch.

## 10.4 The bash-5 guarantee, and one open conflict

**Facet (a) in full.** A hardcoded `#!/opt/homebrew/bin/bash` would pin every script to one Homebrew
prefix, and to Homebrew at all. Instead: `#!/usr/bin/env bash` plus a preamble that **finds whatever
bash 5 is on `PATH`**, falling back to both Homebrew prefixes only if `PATH` has been stripped:

```bash
#!/usr/bin/env bash
# Re-exec under bash 5+ if PATH resolved an older bash (hooks/MCP can carry a stripped PATH).
if ((BASH_VERSINFO[0] < 5)); then
  for _b in $(command -v -a bash 2>/dev/null) /opt/homebrew/bin/bash /usr/local/bin/bash; do
    [ -x "$_b" ] || continue
    _v=$("$_b" -c 'echo ${BASH_VERSINFO[0]}' 2>/dev/null) || continue
    [ "${_v:-0}" -ge 5 ] && exec "$_b" "$0" "$@"
  done
  echo "requires bash 5+ (found $BASH_VERSION; none on PATH or either Homebrew prefix)" >&2
  exit 78
fi
```

**The invariant this must hold: every line after the guard runs under bash 5, or the script does not
run at all.** Never bash 3. The block delivers that three ways at once — it only `exec`s a candidate
after confirming `BASH_VERSINFO[0] >= 5` in that candidate; it exits **78** rather than continuing if
no bash 5 exists anywhere; and after a successful `exec` the condition is false by construction, so
there is no path on which bash 3 reaches line 12.

Verified on this machine under all three entry conditions: invoked by stock `/bin/bash` 3.2, invoked
with `env -i PATH=/usr/bin:/bin` (the hook case), and invoked normally. Two details are load-bearing:

- **The `exec` must forward `"$@"`**, or every script silently loses its arguments on the re-exec
  path. The failure it replaces is loud; that one would not be.
- **The preamble must itself be bash-3.2-parseable and come first.** It runs under 3.2 for the few
  milliseconds before `exec`, so it uses only 3.2 constructs — no `declare -A`, no `${x,,}`. And it
  must precede every other executable line, because bash reads the file in blocks: bash-5-only
  *syntax* appearing early enough could be parsed before control reaches the guard.

This is **stronger** than the rule it replaces, not weaker. The old shebang inferred bash 5 from a
*path convention* — and would happily run bash 3 if that path ever held one. This *asserts the
version at runtime* and refuses to continue otherwise. It is also still deterministically checkable,
so facet (a) becomes three greps:

1. the shebang is exactly `#!/usr/bin/env bash`;
2. the guard preamble is present verbatim;
3. it appears **before any other executable line**.

Clause 3 is what turns "never bash 3" from an intention into an enforced property. Add the same check
to [`cc-harness doctor`](05-steps/b6-doctor-and-split.md) so packs cannot regress it after extraction.

Every tracked shell file carries the hardcoded shebang today — **265** of them (241 `.sh` + 24
extension-less; the 61 shared scripts are a subset), because the gate walks `git ls-files`. So
`check-scripting-language-policy.sh` **and** `block-scripting-language-policy.sh` are updated in the
same commit as all 265 shebangs — and so are `CLAUDE.md`, `AGENTS.md` (kept in sync by
`check-agents-claude-sync.sh`) and `references/bash/01-ScriptDevelopment.md`, which state the rule
in prose. The first action of [B0](05-steps/b0-harness-exec.md), before anything else, or that
commit is rejected by your own gate.

### The conflict that was open: what language is the emitter — resolved, Swift

The emitter is a tree walk, and the obvious reach was Node — the repo already runs it for
`workflow-census.mjs`. But JS is interop-tier and allowlisted only under `.claude/workflows/`; `.mjs`
slips the check, which is precisely *how* `workflow-census.mjs` exists, and that is a loophole rather
than permission. Three options were weighed — bash 5 + `yq`, an explicit `.mjs` amendment, or Swift —
and [§5.1](04-decisions.md#51-settled) settled on **Swift**: genuinely first-party, and the only
option under which the emitter and QuillCode's spec runner are one program instead of two
([Rec J](03-recommendations/J-emitter-implementation.md)). The `WorkflowSpec` package lives at
`.claude/WorkflowSpec/` during track A and in `core` from [B7](05-steps/b7-extract-core.md).

**What that leaves of the loophole.** `workflow-census.mjs` is a one-off analysis tool, run from a
scratch directory with acorn installed, and is not shipped in any pack; the same goes for the
script-assignment census [§9.6](09-target-state.md#96-scripts--the-derived-assignment) asks for. Neither
belongs in `core/scripts/`. If you want them to survive the refactor, they are small enough to
rewrite in Swift on top of `WorkflowSpec`'s parser — otherwise let them go with the tree they measured.

## 10.5 How to add a language

The point of writing the policy down is that widening it becomes an edit rather than a drift.

1. Say which tier it joins, and why. Interop needs a host that requires it; first-party needs a
   reason the existing three cannot serve.
2. If interop: name the emitter, and add the generated path to `PRUNE_PREFIXES`. **No hand-written
   files in an interop language, ever** — that is the [F2](02-findings/02-divergent-hand-ports.md)
   failure re-entering by the front door.
3. If first-party: amend `EXTRA_INTERP` / the facet list in
   `check-scripting-language-policy.sh`, and add a row to [§10.2](#102-what-each-first-party-language-is-actually-for).
4. Add the toolchain probe to [`cc-harness doctor`](05-steps/b6-doctor-and-split.md).

---

**Reads:** [Rec A — evict deterministic logic](03-recommendations/A-workflows-orchestrate.md) ·
[Rec J — the emitters](03-recommendations/J-emitter-implementation.md) ·
[F2](02-findings/02-divergent-hand-ports.md) · [F6](02-findings/06-homebrew-prefix.md)
**Enforced by:** `.claude/scripts/check-scripting-language-policy.sh` ·
`.claude/hooks/block-scripting-language-policy.sh` · the `git-commit` non-Swift gate
