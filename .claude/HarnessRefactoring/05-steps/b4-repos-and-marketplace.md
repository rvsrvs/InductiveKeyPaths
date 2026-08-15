# B4 · Create both repos and the marketplace

*Track B, step 4. Was sequence step 4, with the commands filled in — and, in rev 8, with every
sysadmin step spelled out.* Up: [Steps](README.md) · [Map](../README.md)

Stand the marketplace up *before* moving a skill, so there is somewhere correct to relocate to.

**Precondition** — [B3](b3-frontmatter-axes.md), so every skill already declares which pack it belongs
to.

## The three decisions this step used to leave open — already made

| Question | Decision ([§5.1](../04-decisions.md#51-settled)) | What it means here |
|---|---|---|
| GitHub owner | **`computecycles`** | both repos are `github.com/computecycles/rvs-harness{,-core}` |
| Visibility | **both private** | every URL in a manifest is the **SSH form** `git@github.com:computecycles/<repo>.git`, which the marketplace `source` field accepts ([§8](../08-native-mechanisms.md)); credentials are your SSH key, nothing else to configure |
| Install scope | **deferred, per pack** | nothing to decide here — `--scope` is a flag on each `claude plugin install` ([B7](b7-extract-core.md), [B9](b9-extract-knowledge.md)) |

One thing to know before you rely on project scope: `enabledPlugins` in a project's
`.claude/settings.json` does **not** auto-install a plugin on a machine that lacks it (documented, as
of 2.1.195) — it only enables one that is already installed. So a fresh clone still needs
`claude plugin marketplace add` + `claude plugin install` once per machine; `harness new`
([B14](b14-archetypes.md)) is where that gets scripted.

## 0 · Preflight — five checks, all read-only

```bash
gh --version && gh auth status              # logged in? which account is *active*?
ssh -T git@github.com                       # "Hi <user>! You've successfully authenticated…"
gh api user/memberships/orgs --jq '.[].organization.login'   # is computecycles listed?
gh api orgs/computecycles/memberships/$(gh api user --jq .login) --jq .role   # admin or member?
claude --version                            # 2.1.2xx
```

On 2026-08-15 this machine showed `gh` active account `rvsrvs-reduced` and SSH authenticating as
`rvsrvs`. **They must be able to create repos in `computecycles`.** If the org membership check
returns nothing, either switch `gh` to the account that is a member (`gh auth switch`) or create the
repos in the GitHub web UI under the org and skip step 1's `gh repo create` lines — the rest of this
page is unchanged. If SSH authenticates as a different user than `gh`, that is fine as long as *both*
can reach the org's private repos.

## 1 · Create the two repositories on GitHub

```bash
gh repo create computecycles/rvs-harness      --private --description "Harness packs + marketplace"
gh repo create computecycles/rvs-harness-core --private --description "Harness core pack"
gh repo view computecycles/rvs-harness      --json sshUrl,visibility
gh repo view computecycles/rvs-harness-core --json sshUrl,visibility     # both PRIVATE, both git@github.com:…
```

Both commands are non-interactive when given `--private` and a description; if `gh` still prompts,
answer "no" to cloning — the clones are made by hand in steps 2 and 3 so the remotes are SSH.

## 2 · The monorepo that carries the marketplace

```bash
mkdir -p ~/Development/rvs-harness/.claude-plugin ~/Development/rvs-harness/packs && cd ~/Development/rvs-harness
git init -b main
git remote add origin git@github.com:computecycles/rvs-harness.git
```

Write `.claude-plugin/marketplace.json` — a **description is required for `--strict`**, and the
`plugins` array is empty until [B7](b7-extract-core.md) lists `core`:

```json
{
  "$schema": "https://json.schemastore.org/claude-code-marketplace.json",
  "name": "rvs-harness",
  "version": "0.1.0",
  "description": "Van Simmons's Swift project harness packs",
  "owner": { "name": "Van Simmons" },
  "plugins": []
}
```

```bash
claude plugin validate .            # loads; one warning: "Marketplace has no plugins defined"
git add -A && git commit -m "Marketplace skeleton" && git push -u origin main
```

`claude plugin validate . --strict` **will fail** here (`⚠ plugins: Marketplace has no plugins
defined` → strict treats warnings as errors). An empty marketplace loads fine. Do not add the strict
gate to CI until B7 lists `core`, or your gate is red for the whole of B4–B7
([§8](../08-native-mechanisms.md)).

## 3 · The core repo — empty manifest for now; B7 fills it

```bash
mkdir -p ~/Development/rvs-harness-core/.claude-plugin && cd ~/Development/rvs-harness-core
git init -b main
git remote add origin git@github.com:computecycles/rvs-harness-core.git
```

Write `.claude-plugin/plugin.json` — **`author` is required for `--strict`**, and `dependencies` is
the real, validated field ([§8](../08-native-mechanisms.md)):

```json
{
  "name": "core",
  "version": "0.1.0",
  "description": "Shared mechanism layer: bin/harness, scripts, rules, workflow tooling",
  "author": { "name": "Van Simmons" },
  "dependencies": []
}
```

```bash
claude plugin validate . --strict   # ✔ Validation passed
git add -A && git commit -m "Core plugin manifest" && git push -u origin main
```

## 4 · Register the marketplace on this machine — from the local path, no GitHub round-trip

```bash
claude plugin marketplace add ~/Development/rvs-harness
claude plugin marketplace list                # rvs-harness appears
```

Registering the *local clone* rather than the GitHub URL means every later `claude plugin install
<pack>@rvs-harness` reads your working copy — commit-then-install with no push in the loop. When a
second machine needs it, the URL form is
`claude plugin marketplace add git@github.com:computecycles/rvs-harness.git`.

**Grok Build, same step:** `grok plugin marketplace add ~/Development/rvs-harness` — Grok reads the
same `.claude-plugin/marketplace.json` ([§9.1](../09-target-state.md#91-one-pack-both-hosts)). Packs
are then enabled per pack in `~/.grok/config.toml`; nothing to enable yet.

## Done when

```bash
claude plugin marketplace list | grep -q rvs-harness
claude plugin validate ~/Development/rvs-harness                  # loads; empty-plugins warning only
claude plugin validate ~/Development/rvs-harness-core --strict    # clean
gh repo view computecycles/rvs-harness-core --json visibility --jq .visibility   # PRIVATE
git -C ~/Development/rvs-harness      remote get-url origin   # git@github.com:computecycles/rvs-harness.git
git -C ~/Development/rvs-harness-core remote get-url origin   # git@github.com:computecycles/rvs-harness-core.git
grok plugin marketplace list 2>/dev/null | grep -q rvs-harness  # Grok sees the same index
```

## Back out by

```bash
claude plugin marketplace remove rvs-harness
grok plugin marketplace remove rvs-harness 2>/dev/null
rm -rf ~/Development/rvs-harness ~/Development/rvs-harness-core
gh repo delete computecycles/rvs-harness --yes        # needs the delete_repo scope: gh auth refresh -s delete_repo
gh repo delete computecycles/rvs-harness-core --yes
```

**Size** — half a day.

---

**Reads:** [Rec G](../03-recommendations/G-repo-and-marketplace-topology.md) ·
[§7.1](../06-reference-schemas.md#71-marketplacejson--at-repoclaude-pluginmarketplacejson) ·
[§8 native mechanisms](../08-native-mechanisms.md)
