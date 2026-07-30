# `bash/` — shell-script standards

Standards for `.sh` shell scripts: script organization, the brew bash-5 shebang requirement,
and the surrounding scripting-language policy.

Consult this subtree when editing any `.sh` script.

## Contents

| # | File | Covers |
|---|---|---|
| 01 | [`01-ScriptDevelopment.md`](01-ScriptDevelopment.md) | Script organization (hierarchy, single-responsibility), the bash-only mechanism-scripting mandate, function precedence, one-time-use removal, consolidation, documentation, testing, and PR-preparation requirements |

Files are numbered locally from `01` inside this subtree.

The bash-5 scripting-language policy (§5.1.5) — brew bash 5 only; never zsh or stock
macOS bash 3.2; never bare `bash`; no raw-tool `mapfile`/`readarray` — is enforced by
`.claude/scripts/check-scripting-language-policy.sh` (git-commit Step 6b) and the `PreToolUse`
hook `.claude/hooks/block-scripting-language-policy.sh`.
