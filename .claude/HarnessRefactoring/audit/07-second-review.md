# Audit §7 — Second adversarial review

*New in rev 4. Up: [Audit index](README.md) · [Map](../README.md)*

**Reviewed:** 2026-08-15 · **Against:** live `claude` CLI 2.1.229 and `~/.claude/plugins/`
**Method:** every toolchain claim re-probed with `claude plugin validate --strict` and by inspecting
the installed marketplace and cache trees — deliberately *not* by reading existing manifests, which is
how [§1](01-verified-claims.md) produced its one material false negative.
**Outcome:** the analysis holds. Two factual errors change the design; three sequencing holes would
have stranded the migration mid-flight. All are now applied.

Citations of the form **SR-A1**, **SR-B3** elsewhere in the package resolve to the headings below.

## Where each item landed

| Item | Became |
|---|---|
| A1 `dependencies` exists | [§8 native mechanisms](../08-native-mechanisms.md) · [§7.2](../06-reference-schemas.md) corrected |
| A2 `<pack>/bin` on `PATH` | [§8](../08-native-mechanisms.md) · [B0](../05-steps/b0-harness-exec.md) |
| A3 the "44 skills" overstatement | [F10](../02-findings/10-plugin-root-insufficient.md) corrected at source |
| A4 empty marketplace warns | [B4](../05-steps/b4-repos-and-marketplace.md) |
| A5 commands may nest | [§8](../08-native-mechanisms.md) · [B13](../05-steps/b13-collapse-families.md) |
| B1 `cc-harness exec` built twice | [B0](../05-steps/b0-harness-exec.md) hoisted out |
| B2 dev-vs-installed resolution | [B0](../05-steps/b0-harness-exec.md) — four arms |
| B3 no emitter in the sequence | [Rec J](../03-recommendations/J-emitter-implementation.md) · [A3](../05-steps/a3-emitters.md) |
| B5 `vendor` in no step | [B11](../05-steps/b11-vendor-tier.md) |
| B7 extraction renames everything | [B3](../05-steps/b3-frontmatter-axes.md) |
| B8 nothing has a "done when" | the whole [05-steps/](../05-steps/README.md) rewrite |
| B9 tracks declared independent, then serialised | [two-track graph](../05-steps/README.md) |

---

## A · Factual errors (all re-verified today)

### A1 — `plugin.json` **does** have a `dependencies` field *(changes the design)*

[§7.2](../06-reference-schemas.md) said "**No dependency field exists** — `requires: [core]` is your
convention, enforced by `cc-harness doctor`", and [§1](01-verified-claims.md) marked it ✅ verified
"across 40 installed manifests". That verified nobody *uses* the field, not that the schema lacks it.

```text
$ claude plugin validate <plugin with "dependencies": ["core@cc-harness"]> --strict
✔ Validation passed

$ claude plugin validate <plugin with "dependencies": {"core": "^1.0.0"}> --strict
✘ dependencies: Invalid input: expected array, received object

$ claude plugin validate <plugin with "totallyBogusField"> --strict
⚠ totallyBogusField: Unknown field 'totallyBogusField'. Claude Code ignores it at load time.
```

Unknown fields warn; this one does not. It is a recognised array, and `claude plugin prune|autoremove`
exists to "remove auto-installed dependencies that are no longer needed", so installation is meant to
be transitive. Delete the `requires:` convention and the corresponding `doctor` check;
[B5](../05-steps/b5-prove-the-loop.md) verifies transitivity end to end.

**Method note for the next reviewer:** *absence in a corpus is not absence from a schema.* Probe the
validator, not the examples.

### A2 — a plugin's `bin/` is auto-prepended to `PATH` *(supplies F10's missing mechanism)*

[F10](../02-findings/10-plugin-root-insufficient.md) decides "`core` installs a `harness` shim on
`PATH`" and never says how. It happens for free — a live session's `PATH` carries
`.../plugins/cache/<marketplace>/<plugin>/<version>/bin` for **every** installed plugin, including
three that ship no `bin/` directory at all.

Two caveats, both load-bearing and both now in [B0](../05-steps/b0-harness-exec.md): it is
undocumented (assert it in `doctor`), and it is Claude-Code-only — Grok Build and QuillCode need a
`~/.local/bin` symlink, without which [F1](../02-findings/01-multi-runtime.md)'s multi-runtime premise
quietly becomes single-runtime.

### A3 — "44 skills need a cross-pack ref" is an overstatement, repeated in four places

[F5](../02-findings/05-shared-script-layer.md) establishes: 49 skills reference a shared script,
**44 via `git rev-parse --show-toplevel`**. [F10](../02-findings/10-plugin-root-insufficient.md)
converts that into "44 skills need a cross-pack ref", and the [map](../README.md),
[Rec E](../03-recommendations/E-harness-cli.md) and [H1](02-design-holes.md) all repeat it. But
`git rev-parse` is the *symptom* — path hygiene — and cross-pack is a *subset*. H1's own confirmed
list is 6 named calls plus ~10 on `enforce-worktree-branch.sh` plus ~10 on the dual-dispatch template:
roughly 26 skill-instances, with overlap. Corrected at source; it was inflating the blocker that
reorders the whole sequence.

### A4 — `plugins: []` is valid but not `--strict`-clean

The old step 4 said "`plugins: []` is valid and installable". It loads, but:

```text
⚠ plugins: Marketplace has no plugins defined
✘ Validation failed (--strict treats warnings as errors)
```

[Rec I](../03-recommendations/I-authoring-tooling.md)'s posture is gates-everywhere; adding this one
at [B4](../05-steps/b4-repos-and-marketplace.md) would leave CI red until
[B7](../05-steps/b7-extract-core.md). Noted in the step.

### A5 — "commands are flat files and cannot own a directory" is half wrong

Commands support namespacing subdirectories: `commands/wiki/lint.md` → `/wiki:lint`, validated clean.
The true, narrower claim is that a command file cannot own an *adjacent resource directory*. The wrong
half cost [B13](../05-steps/b13-collapse-families.md) an option — for `explicit` families, namespacing
preserves the separate entry points *and* removes the menu clutter that collapsing was reaching for.

### A6 — "every real-world entry pins both `ref` and `sha`" is not quite true

[§4](04-gaps-closed.md) and [§7.1](../06-reference-schemas.md). Actual distribution across
`claude-plugins-official` (286 plugins):

| form | count | fields |
|---|---|---|
| `git-subdir` | 82 | `source, url, path, ref, sha` |
| `git-subdir` | 1 | `source, url, path, sha` — no `ref` |
| `url` | 146 | `source, url, sha` — never a `ref` |
| `url` | 4 | `source, url, path, sha` |
| relative path string | 53 | — |

`sha` is the universal pin; `ref` is a `git-subdir` convention. The advice (pin both for `core`) still
stands; the supporting claim did not. The `git-subdir` **field shape** in §7.1 is exactly right.

### A7 — small internal inconsistencies

- §7.1's example pinned `core` at `ref: v1.0.0` while [B7](../05-steps/b7-extract-core.md) tags
  `v0.1.0`. Reconciled.
- [Rec B](../03-recommendations/B-pack-repos.md)'s pack table sums to **91** with "Skills total 71 ✓"
  printed beneath it. Both are right — `vendor`'s 20 `pfw-*` live in `~/.claude/skills/` and were never
  among the 71 (8+12+7+15+13+12+3+1 = 71). Made explicit in the table.
- [Rec C](../03-recommendations/C-frontmatter-axes.md): `metadata.tier` admits `project`, but
  `metadata.pack`'s value list had no entry for the 3 project-local skills. Added.
- [Rec D](../03-recommendations/D-command-split-and-collapse.md)'s arithmetic checks out at every hop
  (26−10=16, 13+3=16, 12+5=17 explicit, 25+13+5=43 discovered, total 71). No change.

---

## B · Sequencing holes

### B1 — `cc-harness exec` is built twice, and step 5 needs it before step 6 builds it *(blocker)*

The old sequence said all of: step 1 "break the edges **and build `cc-harness exec`**"; step 5 "prove the
loop … via `cc-harness exec`"; step 6 "**build `cc-harness exec`**, `doctor` and `pack split`"; and
[Rec E](../03-recommendations/E-harness-cli.md) "build order: exec, then doctor, then split — all
three before the first extraction". Four statements, three orderings, and step 1 was two unrelated
days of work wearing one number.

**Applied:** hoisted into [B0](../05-steps/b0-harness-exec.md); the old step 1 keeps only the edge
work; step 6 keeps only `doctor` and `pack split`.

### B2 — `cc-harness exec` has a chicken-and-egg problem with `core`, and it is never addressed *(blocker)*

`cc-harness exec` resolves a script to "whichever pack owns it". No pack exists until
[B7](../05-steps/b7-extract-core.md). [B2](../05-steps/b2-relocatability.md) rewrites every cross-pack
call site to that form, four steps earlier. Between them — weeks — every rewritten call site resolves
to nothing and the tree is unusable. This was the single worst stranding risk in the package.

**Applied:** [B0](../05-steps/b0-harness-exec.md) specifies four resolution arms —
`$CC_HARNESS_DEV_ROOT`, the enclosing worktree, the installed pack set, then a loud failure naming the
owning pack — plus `cc-harness exec --which`. Arms 1–2 carry the tree through the gap and remain the
way you develop a pack after extraction.

### B3 — **no emitter appears anywhere in the sequence** *(largest incompleteness)*

[§5.1](../04-decisions.md#51-settled) settles "spec origin: authored — JS *and* Rhai both generated;
one-time migration of 13 workflows". [Rec G](../03-recommendations/G-repo-and-marketplace-topology.md)
has `emitters/{claude,grok}.sh` in its tree. The fifteen steps built neither, migrated nothing, and
the pilot re-ported the Rhai *by hand* — the exact practice
[F2](../02-findings/02-divergent-hand-ports.md) exists to end. The plan's central thesis had no step.

**Applied:** [Rec J](../03-recommendations/J-emitter-implementation.md) is the design;
[A0](../05-steps/a0-freeze-grammar.md), [A2](../05-steps/a2-schema-and-gate.md),
[A3](../05-steps/a3-emitters.md) and [A4](../05-steps/a4-migrate-workflows.md) are the steps.

### B4 — the parity gate's fate was undecided, and two sections disagreed

[F2](../02-findings/02-divergent-hand-ports.md)'s argument is that the gate is blind;
[Rec E](../03-recommendations/E-harness-cli.md) nonetheless listed it as a permanent `doctor` input.
Once dialects are generated, name-parity passes by construction.

**Applied:** [A4](../05-steps/a4-migrate-workflows.md) repoints it to regenerate-and-diff — same
script, same call sites, and for the first time an actual guarantee.

### B5 — `vendor` is in the pack table and in no step

[Rec B](../03-recommendations/B-pack-repos.md) gives it a tier, a directory layout and a CLI verb;
[F8](../02-findings/08-third-party-skills.md) notes the 20 skills are **symlinks** into
`~/.pfw/skills/`, so there is a real un-symlinking job. Steps 0–14 never forked them.

**Applied:** [B11](../05-steps/b11-vendor-tier.md), with an explicit note that it can be deferred
indefinitely — but said out loud rather than left implied.

### B6 — step 11 buries the value-delivering work behind ten steps of pure structure

The old step 0 admitted it: "steps 1–10 are pure structure; if the project stalls in there, this is
the one thing you will be glad you did first." Step 11 — evicting 154 decision sites — is where the
defect actually closes.

**Applied:** it became [A5](../05-steps/a5-evict-remaining.md) on the spec track, and
[B9](../05-steps/b9-extract-knowledge.md)/[B10](../05-steps/b10-extract-remaining-packs.md) each
evict their own pack's logic *before* extracting it, so every structural step ships something
observable.

### B7 — extraction renames every skill and command, and nothing accounts for it

Plugin components are addressed `<plugin>:<name>`. After [B7](../05-steps/b7-extract-core.md),
`skill-review` is `meta:skill-review` and `/plan-implement` is `/plan-lifecycle:plan-implement`. The
plan handled cross-pack *script* refs and cross-pack *workflow* dispatch, but never the 25 cross-skill
**prose** references or the `/name` signatures in 19 SKILL.md files. The old step 13 noticed that
*collapse* changes names; *extraction alone already does*, six steps earlier.

**Applied:** folded into [B3](../05-steps/b3-frontmatter-axes.md), enforced by
[B6](../05-steps/b6-doctor-and-split.md).

### B8 — nothing had a "done when" or a "back out by"

Fifteen steps, several irreversible (`git filter-repo`, deleting project hook declarations), zero
verification commands, zero rollback notes. Step 8 *named* a failure mode — "every guard fires twice" —
and gave no way to detect it.

**Applied:** every page in [05-steps/](../05-steps/README.md) carries precondition · action ·
**done when (a command that exits 0)** · back out by · size.

### B9 — the two tracks were declared independent and then serialised

[The recommendations index](../03-recommendations/README.md) says A/H/I need no repo surgery and the
only coupling is that packaging needs E first. The sequence was then a single chain
`S0 --> S1 --> … --> S14`, asserting a dependency the design denies.

**Applied:** [two tracks](../05-steps/README.md) with exactly one marked join —
[A3](../05-steps/a3-emitters.md) → [B9](../05-steps/b9-extract-knowledge.md), because `wiki-audit`
must emit before `knowledge` extracts.

### B10 — step 0 writes a spec in a grammar that §5.2 says is not frozen

The pilot's payload is [§7.5](../06-reference-schemas.md#75-worked-example--a-workflow-spec), whose
`when` and `${…}` strings are what [Rec H](../03-recommendations/H-spec-format-and-grammar.md) exists
to bound — while [§5.2 #1](../04-decisions.md#52-open) said the primitive set still needed a
read-through. So the pilot either blocked on an open item or got rewritten.

**Applied:** [A0](../05-steps/a0-freeze-grammar.md) precedes the pilot. It is half a day; the table is
already AST-derived.

### B11 — two "Settled" decisions rested on unsourced premises

Every other claim in this package carries a reproduction command. **"Xcode — confirmed ACP support"**
and **"`xcode-build-expert` … likely subsumed by Xcode's built-in MCP"** carry none, and "likely" is
not a settled decision. The first is load-bearing for
[Rec A, Move 3](../03-recommendations/A-workflows-orchestrate.md).

**Applied:** both moved to [§5.2 Open](../04-decisions.md#52-open) pending a citation in
[00-sources](../00-sources.md), and the decision matrix gained a **"verified how"** column so this
class of claim cannot hide behind the word *Settled* again.

---

## C · What is right

Worth recording, because the above is all criticism of a document better than most:

- [F9](../02-findings/09-not-a-dag.md) and [F10](../02-findings/10-plugin-root-insufficient.md) are
  correct, load-bearing, and genuinely worth finding before extraction.
- [§7.1](../06-reference-schemas.md#71-marketplacejson--at-repoclaude-pluginmarketplacejson)'s
  `git-subdir` field shape is exactly right — checked against 83 live entries.
- `${CLAUDE_SKILL_DIR}` is real (the shipped `claude-security` plugin uses it), and F10's
  own-pack/cross-pack decomposition is the correct one.
- The hooks double-firing warning is correct and non-obvious.
- [F6](../02-findings/06-homebrew-prefix.md)'s bash re-exec snippet is right, including the `"$@"`
  note — that failure mode is silent and would have cost a day.
- The pilot-first instinct was right; the only correction was that it needed
  [A0](../05-steps/a0-freeze-grammar.md) in front of it.
