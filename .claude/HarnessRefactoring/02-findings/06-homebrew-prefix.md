# F6 — One Homebrew prefix is hardcoded 829 times

*Plan §3.6.* Up: [Findings index](README.md) · [Map](../README.md)

Platform scope is settled (macOS + Homebrew assumed), so most of this finding is moot. What
survives: `/opt/homebrew` is the **Apple-silicon** prefix; Intel Macs use `/usr/local/bin/bash`.
240 of 240 `.sh` files hardcode it, plus 438 in-body and 151 in workflows/prose.

A bare `#!/usr/bin/env bash` is not enough: hooks and MCP servers can run with a reduced environment
whose `PATH` lacks `/opt/homebrew/bin`, and Apple's `/bin/bash` is 3.2. That would turn a working
guard into 240 scripts exiting 78 in exactly the context where they matter most. **Decision: probe
both Homebrew prefixes, then fail.**

**The fix: find whatever bash 5 is on `PATH`**, with the Homebrew prefixes as fallback only —
a bare `#!/usr/bin/env bash` is not enough, and neither is probing two hardcoded paths:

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

Verified under stock `/bin/bash` 3.2, under `env -i PATH=/usr/bin:/bin`, and normally. It drops the
Homebrew assumption from the happy path, still covers Apple silicon and Intel when `PATH` is
stripped, and still fails loudly when no bash 5 exists at all. Note the `exec` must forward `"$@"` or every script
silently loses its arguments on the re-exec path — the failure mode this replaces is loud, and that
one would not be. Do it before `core` is extracted, and add a `cc-harness doctor` check that no `.sh`
carries a hardcoded interpreter path.

*Residual:* the QuillCode plan builds `quill-code` for Pi/aarch64. If a QuillCode agent ever runs
pack workflows **on** that Pi, the mechanism layer would need to be Linux-clean too.

---

**This changes a live gate.**
`check-scripting-language-policy.sh` facet (a) *requires* the hardcoded `#!/opt/homebrew/bin/bash`
on **every tracked shell file** (it walks `git ls-files`), and all **265** of them carry it — 241
`.sh` plus 24 extension-less shell files; the 61 shared scripts are a subset. Adopting
`#!/usr/bin/env bash` + re-exec fails the gate on every file, and the gate runs both at `git-commit`
and as a `block-scripting-language-policy.sh` PreToolUse hook. `CLAUDE.md`, `AGENTS.md` and
`references/bash/01-ScriptDevelopment.md` state the old rule in prose and change in the same commit. The decision is still right — a stripped `PATH` in hook context is a real failure
mode, and the guard is stronger than the rule it replaces: it asserts bash 5 at runtime rather than
inferring it from a path. But the policy script **and** the hook must change in the same commit as
the shebangs, or the commit is rejected.
→ [§10.4](../10-language-policy.md#104-the-bash-5-guarantee-and-one-open-conflict) ·
prerequisite for [B0](../05-steps/b0-harness-exec.md)

**Leads to:** [Rec E — `cc-harness doctor`](../03-recommendations/E-harness-cli.md) ·
[Decisions — bash lookup settled](../04-decisions.md)
**Audit:** [verified — 240 files, 829 refs; bash 5.3.15 present](../audit/01-verified-claims.md)
