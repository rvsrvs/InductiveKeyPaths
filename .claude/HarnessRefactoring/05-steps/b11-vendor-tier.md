# B11 · Fork and harden the vendor tier

*Track B, step 11. New — `vendor` had a tier, a layout and a CLI verb, and appeared in no step. See
[SR-B5](../audit/07-second-review.md#b5--vendor-is-in-the-pack-table-and-in-no-step).*
Up: [Steps](README.md) · [Map](../README.md)

The 20 `pfw-*` skills are **4,767 lines of prose and 0 executable files** — every decision made by the
model at inference time, which is [F2](../02-findings/02-divergent-hand-ports.md)'s defect arriving
from outside. They are consumed as **symlinks into `~/.pfw/skills/`**, so "modify for my own use" has
nowhere to write. That symlink layer is the thing this step removes.

**Precondition** — [B10](b10-extract-remaining-packs.md). Nothing depends on `vendor`, so it can also
be deferred indefinitely without blocking [B12](b12-split-commands.md) — but then say so out loud
rather than leaving it implied.

**Action**

1. Create `packs/vendor/` in the monorepo with one directory per forked skill:

   ```text
   packs/vendor/pfw-spm/
     upstream.lock        # source URL + commit — what was forked, and when
     SKILL.md             # the fork — freely edited
     scripts/             # the hardening: prose rules promoted to toolcalls
     hardening/NOTES.md   # what changed vs upstream, and why
   ```

2. Break the 20 symlinks in `~/.claude/skills/pfw-*` and install the vendor pack instead. Until this
   happens, both copies are live and the model sees each skill twice.
3. Harden opportunistically, not exhaustively — pick the skills you actually use, promote their
   deterministic rules to scripts with bats coverage, and leave the rest as faithful forks.
4. `cc-harness vendor pull <pack>` fetches upstream and shows the diff against your fork. It must
   **never auto-merge**; the whole value of the fork is that upstream cannot silently un-harden you.

**Done when**

```bash
ls -l ~/.claude/skills/ | grep pfw          # no symlinks left
claude plugin install vendor@cc-harness --scope user
ls packs/vendor/*/upstream.lock | wc -l     # 20
cc-harness vendor pull vendor                  # shows a diff, changes nothing
```

**Back out by** — uninstall the pack and restore the symlinks (`ln -s ~/.pfw/skills/pfw-* ~/.claude/skills/`).
The upstream tree at `~/.pfw/skills/` is never modified, so this is always safe.

**Size** — about a week, and genuinely open-ended if you harden everything. Timebox it.

---

**Reads:** [F8](../02-findings/08-third-party-skills.md) ·
[Rec B — vendor tier](../03-recommendations/B-pack-repos.md#vendor-tier) ·
[Rec E — `cc-harness vendor pull`](../03-recommendations/E-harness-cli.md)
