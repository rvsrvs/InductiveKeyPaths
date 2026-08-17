# F10 — `${CLAUDE_PLUGIN_ROOT}` does not solve cross-pack refs

*Plan §3.10. Found in review.* Up: [Findings index](README.md) · [Map](../README.md)

44 skills resolve resources through `$(git rev-parse --show-toplevel)/.claude/…`. Those refs are
three classes, not one, and only the first two have a variable that reaches them:

| Class | Fixed by `${CLAUDE_PLUGIN_ROOT}`? |
|---|---|
| own-resource (skill → its own `scripts/`) | yes — `${CLAUDE_SKILL_DIR}`; 9 skills already use it, and it works for project skills today, not only for plugin skills |
| cross-skill, same pack | in principle — but `${CLAUDE_PLUGIN_ROOT}` is **unset until the pack is installed as a plugin**, so between [B2](../05-steps/b2-relocatability.md) and extraction it resolves to nothing. [B2](../05-steps/b2-relocatability.md) therefore routes this class through `cc-harness exec` too |
| **cross-pack** ([§3.9](09-not-a-dag.md); plus 10 skills on `enforce-worktree-branch.sh` and the dual-dispatch template's `detect-agent-harness.sh`) | **no** |

`${CLAUDE_PLUGIN_ROOT}` expands to the *calling* pack's cache directory. There is no documented
variable for another plugin's root, and installed packs land in a versioned cache path that must not
be hardcoded.

**How big is the cross-pack class?** Not 44. That number is the `git rev-parse` count from
[F5](05-shared-script-layer.md) — a *path-hygiene* symptom — and cross-pack is a subset of it. The
confirmed set is [H1](../audit/02-design-holes.md)'s 6 named calls, plus ~10 skills on
`enforce-worktree-branch.sh` and ~10 on the dual-dispatch template's `detect-agent-harness.sh`:
roughly **26 skill-instances**, with overlap. The blocker is real; it was being inflated
([SR-A3](../audit/07-second-review.md#a3--44-skills-need-a-cross-pack-ref-is-an-overstatement-repeated-in-four-places)).

**Decision: `harness` reaches `PATH` two ways.** A `~/.local/bin/cc-harness` symlink — one command,
run once in [B0](../05-steps/b0-harness-exec.md) — serves all three runtimes and is the route that
actually wins on this machine. Separately, `core` ships `bin/cc-harness`, and Claude Code adds every
enabled plugin's `bin/` to the Bash tool's `PATH` (documented) — but it **appends** it, after
`~/.local/bin`, so that route is the fallback for a machine that has installed `core` and not yet
made the symlink ([§8](../08-native-mechanisms.md)). The old wording — "`core` installs a shim on
PATH" — named no mechanism; now both are named. Every cross-pack call becomes
`cc-harness exec <script> [args]`, which resolves the owning pack from the installed set and fails
loudly with the missing pack's name when it isn't there. Consequences:

- `cc-harness exec` must exist **before** `core` is extracted — [B0](../05-steps/b0-harness-exec.md),
  the first step of the packaging track.
- It needs **four resolution arms**, not one: `$CC_HARNESS_DEV_ROOT`, the enclosing worktree, the
  installed pack set, then a loud failure naming the owning pack. The two working-tree arms are what
  carry the tree through the weeks between [B2](../05-steps/b2-relocatability.md) rewriting the call
  sites and [B7](../05-steps/b7-extract-core.md) creating the packs they point at.
- The dual-dispatch template in `.grok/workflows/README.md`, adopted by 10 skills, must be reissued:
  `HARNESS=$(cc-harness exec detect-agent-harness --print)`.
- `cc-harness doctor` gains a check that no artifact contains `rev-parse --show-toplevel`.

---

**Leads to:** [Rec E — `cc-harness exec` is the load-bearing command](../03-recommendations/E-harness-cli.md) ·
[Rec B — cross-pack *workflow* dispatch, one layer up](../03-recommendations/B-pack-repos.md) ·
[Rec G — plugin-root is the fix for own-pack refs only](../03-recommendations/G-repo-and-marketplace-topology.md) ·
[Steps B0, B2, B5](../05-steps/README.md)
**Audit:** [H1 — blocker, confirmed call list](../audit/02-design-holes.md#h1--cross-pack-resource-resolution-has-no-mechanism-blocker)
