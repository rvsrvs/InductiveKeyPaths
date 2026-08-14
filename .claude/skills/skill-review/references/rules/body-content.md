# Body content

| Check | Standard |
|---|---|
| Word count | Under 2,000 words (3,000 max) |
| Map-not-a-manual | SKILL.md must navigate, not document. Look for: inline tables >8 rows, any section >300 words, agent briefs or prompt templates embedded verbatim, exhaustive option lists, or content duplicated between a Dispatch block and standalone steps. Each is a candidate for `references/`. |
| Repeatable-process | Steps that must execute identically every invocation belong in tooling, not prose. Decision order: (1) check whether a brew-installable CLI tool already does the job (`gh`, `jq`, `yq`, `rg`, `fd`, `lefthook`, `git-bug`, etc.) — if so, call it directly; (2) if no suitable tool exists, extract to `scripts/`. Classic example: `git-bug` replaces any custom issue-tracking script — install it once (`brew install git-bug`) and call it; don't reimplement issue queries in prose steps. Look for: numbered sequences of shell commands, grep/find/git patterns repeated across steps, file-existence or path-resolution logic, conditional branching described in prose ("if X then Y"), custom shell logic reimplementing JSON/YAML parsing, GitHub API calls, or bug/issue tracking, or any step labelled "always" / "never skip". Each is a candidate for tooling or `scripts/`. When `NUMBERED_LIST_MAXRUN ≥ 3`, the numbered list is a first-class smell — defer the routing finding to **scriptability** (mechanical CLI → `/script-extract`) or **decomposition** (protocol → `/for-each` or `/workflow-promote`; static design → `references/`) and omit the body-content duplicate. |
| Step numbering | Numbered steps must use sequential integers (0, 1, 2, …). Lettered or decimal sub-steps (0a, 5b, 5b.1) are not allowed — each step must get its own integer. Any non-sequential label is a **Must fix**. |
| Trigger phrases in body | Every `When to invoke` entry must produce a distinct, recognisable user signal |
| Announce line (if present) | Must match current skill name exactly |

Flag 1–2 map-not-a-manual signals as **Should fix**. Flag 3+ signals or body >2,000 words as **Must fix**. Flag 1 repeatable-process signal as **Should fix**. Flag 2+ repeatable-process signals as **Must fix**. Flag mismatched announce lines as **Must fix**. Flag any non-sequential step label as **Must fix**.
