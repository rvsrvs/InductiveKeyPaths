# Current state, with reproduction commands

*Plan §2.* Up: [Map](README.md)

| Measure | Count |
|---|---|
| Skills | 71 |
| JS workflows (`.claude/workflows/*.js`) | 13 |
| Rhai workflows (`.grok/workflows/*.rhai`) | 13 |
| Shared scripts (`.claude/scripts/*.sh`) | 61 |
| Script libs (`.claude/scripts/lib/`) | 44 |
| Total `.sh` files in tree | 241 (was 240 at review 1; plus 24 extension-less shell files — all 265 carry the bash shebang, [F6](02-findings/06-homebrew-prefix.md)) |
| Tracked files under `.claude/` | 805 |
| Skills declaring `portable:` | 5 of 71 |
| Skills documenting a `/name <args>` signature | 19 of 71 |
| Third-party pfw skills | 20 (4,767 prose lines, 0 scripts) |
| Skills reaching resources via `$(git rev-parse --show-toplevel)` | 44 of 71 |
| Cross-skill references | 25 edges, **9 of them cross-pack** ([F9](02-findings/09-not-a-dag.md)) |
| Deterministic member-call sites in JS workflows | 154 |
| Regex literals in JS workflows / in Rhai | 20 / **0** |

All counts above re-derived 2026-08-15; see
[audit §1 — claims verified correct](audit/01-verified-claims.md).

Re-derive any of these:

```bash
# skill / workflow / script inventory
cd /Users/rvs/tmp/Typesafety/InductiveKeyPath/.worktrees/slot3/.claude
ls -d skills/*/ | wc -l; ls workflows/*.js | wc -l; ls scripts/*.sh | wc -l

# parity gate (expect: all 13 pairs agree)
/opt/homebrew/bin/bash scripts/check-workflow-parity.sh

# portability classification of every skill
for d in skills/*/; do skills/skill-review/scripts/check-portability.sh "$d"; done

# deterministic logic in JS workflows vs Rhai (the divergence, F2)
# NB: grep -c counts LINES, not occurrences — it undercounts. Use the AST census
# (.claude/scripts/workflow-census.mjs, acorn) for any number that feeds the spec design:
#   mkdir -p $HR_WORK/census && cd $HR_WORK/census && npm i acorn acorn-walk        # once
#   cp <repo>/.claude/scripts/workflow-census.mjs . && node workflow-census.mjs <repo>/.claude/workflows
# (re-run 2026-08-15 after fixing its regex visitor: 154 member-call sites, 20 regex literals)
grep -c 'test(\|\.match(\|\.split(\|\.filter(\|\.some(\|startsWith(' workflows/*.js
grep -c 'test(\|\.match(\|\.split(\|\.filter(\|starts_with(' ../.grok/workflows/*.rhai

# cross-pack coupling (F9) — the edge set that decides whether packs separate
cd skills
for f in */SKILL.md; do src="${f%/SKILL.md}"
  grep -ohE '\.claude/skills/[a-z0-9-]+' "$f" | sed 's|.*/||' | sort -u \
    | while read t; do [ "$t" != "$src" ] && echo "$src -> $t"; done
done | sort -u

# skills that are really commands (F7)
cd skills; for d in */; do n="${d%/}"; grep -qE "^\s*/$n( |$)" "$n/SKILL.md" && echo "$n"; done

# third-party determinism ratio
cd ~/.pfw/skills && wc -l */SKILL.md | tail -1 && find . -name '*.sh' -o -name '*.py' | wc -l
```

## Further reproduction commands elsewhere in the package

| What it derives | Where |
|---|---|
| 49 skills referencing a shared script; 44 via `git rev-parse` | [F5](02-findings/05-shared-script-layer.md) · [C3](audit/03-corrected-facts.md#c3--35s-fan-in-table-under-counts) |
| The AST census (primitives, decision sites, regex literals) | [Rec A](03-recommendations/A-workflows-orchestrate.md) · [C1](audit/03-corrected-facts.md#c1--complete-is-not-a-primitive-the-census-was-grep-derived) |
| `invocation` derivation across all 71 | [Rec D](03-recommendations/D-command-split-and-collapse.md) |
| Marketplace/plugin schema checks | [audit §1](audit/01-verified-claims.md) · [§7](06-reference-schemas.md) |
