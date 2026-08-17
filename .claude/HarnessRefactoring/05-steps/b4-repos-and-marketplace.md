# B4 · Create both repos and the marketplace

*Track B, step 4. Was sequence step 4, with the commands filled in — and, in rev 8, with every
sysadmin step spelled out.* Up: [Steps](README.md) · [Map](../README.md)

Stand the marketplace up *before* moving a skill, so there is somewhere correct to relocate to.

**Precondition** — [B3](b3-frontmatter-axes.md), so every skill already declares which pack it belongs
to.

## The three decisions this step used to leave open — already made

| Question | Decision ([§5.1](../04-decisions.md#51-settled)) | What it means here |
|---|---|---|
| GitHub owner | **`ComputeCycles`** | both repos are `github.com/ComputeCycles/cc-harness{,-core}` |
| Visibility | **both private** | every URL in a manifest is the **SSH form** `git@github.com:ComputeCycles/<repo>.git`, which the marketplace `source` field accepts ([§8](../08-native-mechanisms.md)); credentials are your SSH key, nothing else to configure. (Running under a bot account over HTTPS instead? `$HR_GIT_BASE` in the [autonomous run](autonomous-run.md) env file switches every URL on this page — the plan does not care which, only that `git ls-remote` succeeds non-interactively) |
| Install scope | **deferred, per pack** | nothing to decide here — `--scope` is a flag on each `claude plugin install` ([B7](b7-extract-core.md), [B9](b9-extract-knowledge.md)) |

One thing to know before you rely on project scope: `enabledPlugins` in a project's
`.claude/settings.json` does **not** auto-install a plugin on a machine that lacks it (documented, as
of 2.1.195) — it only enables one that is already installed. So a fresh clone still needs
`claude plugin marketplace add` + `claude plugin install` once per machine; `cc-harness new`
([B14](b14-archetypes.md)) is where that gets scripted.

## 0 · Preflight — five checks, all read-only

```bash
gh --version && gh auth status              # logged in? which account is *active*?
ssh -T git@github.com                       # "Hi <user>! You've successfully authenticated…"
gh api user/memberships/orgs --jq '.[].organization.login'   # is computecycles listed?
gh api orgs/ComputeCycles/memberships/$(gh api user --jq .login) --jq .role   # admin or member?
claude --version                            # 2.1.2xx
```

On 2026-08-15 this machine showed `gh` active account `rvsrvs-reduced` and SSH authenticating as
`rvsrvs`. **They must be able to create repos in `ComputeCycles`.** If the org membership check
returns nothing, either switch `gh` to the account that is a member (`gh auth switch`) or create the
repos in the GitHub web UI under the org and skip step 1's `gh repo create` lines — the rest of this
page is unchanged. If SSH authenticates as a different user than `gh`, that is fine as long as *both*
can reach the org's private repos.

## 1 · Create the two repositories on GitHub

**Skip this section if the repos already exist** — in the [autonomous run](autonomous-run.md) you
create them yourself during setup (empty: no README, no `.gitignore`, no licence, or the first push
below is rejected as non-fast-forward) and the driver's preflight confirms it can push to both.

```bash
gh repo create ComputeCycles/cc-harness      --private --description "Harness packs + marketplace"
gh repo create ComputeCycles/cc-harness-core --private --description "Harness core pack"
gh repo view ComputeCycles/cc-harness      --json sshUrl,visibility
gh repo view ComputeCycles/cc-harness-core --json sshUrl,visibility     # both PRIVATE, both git@github.com:…
```

Both commands are non-interactive when given `--private` and a description; if `gh` still prompts,
answer "no" to cloning — the clones are made by hand in steps 2 and 3 so the remotes are SSH.

## 2 · The monorepo that carries the marketplace

```bash
mkdir -p $HR_WORK/harness/.claude-plugin $HR_WORK/harness/packs && cd $HR_WORK/harness
git init -b main
git remote add origin ${HR_GIT_BASE:-git@github.com:ComputeCycles}/harness.git
bash "$HR_REPO/.claude/HarnessRefactoring/05-steps/driver/git-bot-config.sh" .   # repo-local bot identity, SSH key, signing (§6.1)
```

`git-bot-config.sh` writes `user.name`, `user.email`, and — when the env file sets them —
`core.sshCommand` (the bot's key) and `gpg.format=ssh` + `user.signingkey` + `commit.gpgsign=true`,
all as **repo-local** config, so nothing about your global git identity changes and every later
`git commit`/`git push` inside the pack repos is the bot's without flags.

Write `.claude-plugin/marketplace.json` — a **description is required for `--strict`**, and the
`plugins` array is empty until [B7](b7-extract-core.md) lists `core`:

```json
{
  "$schema": "https://json.schemastore.org/claude-code-marketplace.json",
  "name": "harness",
  "version": "0.1.0",
  "description": "Van Simmons's Swift project cc-harness packs",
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
mkdir -p $HR_WORK/harness-core/.claude-plugin && cd $HR_WORK/harness-core
git init -b main
git remote add origin ${HR_GIT_BASE:-git@github.com:ComputeCycles}/harness-core.git
bash "$HR_REPO/.claude/HarnessRefactoring/05-steps/driver/git-bot-config.sh" .
```

Write `.claude-plugin/plugin.json` — **`author` is required for `--strict`**, and `dependencies` is
the real, validated field ([§8](../08-native-mechanisms.md)):

```json
{
  "name": "core",
  "version": "0.1.0",
  "description": "Shared mechanism layer: bin/cc-harness, scripts, rules, workflow tooling",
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
claude plugin marketplace add $HR_WORK/harness
claude plugin marketplace list                # harness appears
```

Registering the *local clone* rather than the GitHub URL means every later `claude plugin install
<pack>@cc-harness` reads your working copy — commit-then-install with no push in the loop. When a
second machine needs it, the URL form is
`claude plugin marketplace add ${HR_GIT_BASE:-git@github.com:ComputeCycles}/harness.git`.

**Grok Build, same step:** `grok plugin marketplace add $HR_WORK/harness` — Grok reads the
same `.claude-plugin/marketplace.json` ([§9.1](../09-target-state.md#91-one-pack-both-hosts)). Packs
are then enabled per pack in `~/.grok/config.toml`; nothing to enable yet.

## Done when

```bash
claude plugin marketplace list | grep -q harness
claude plugin validate $HR_WORK/harness                  # loads; empty-plugins warning only
claude plugin validate $HR_WORK/harness-core --strict    # clean
gh repo view ComputeCycles/cc-harness-core --json visibility --jq .visibility   # PRIVATE
git -C $HR_WORK/harness      remote get-url origin   # ${HR_GIT_BASE:-git@github.com:ComputeCycles}/harness.git
git -C $HR_WORK/harness-core remote get-url origin   # ${HR_GIT_BASE:-git@github.com:ComputeCycles}/harness-core.git
git -C $HR_WORK/harness      config user.email       # the bot's email
git -C $HR_WORK/harness      log -1 --format='%an'      # the bot's name
git -C $HR_WORK/harness      cat-file commit HEAD | grep -c '^gpgsig'   # 1 when signing is configured
grok plugin marketplace list 2>/dev/null | grep -q harness  # Grok sees the same index
```

## Back out by

```bash
claude plugin marketplace remove harness
grok plugin marketplace remove harness 2>/dev/null
rm -rf $HR_WORK/harness $HR_WORK/harness-core
gh repo delete ComputeCycles/cc-harness --yes        # needs the delete_repo scope: gh auth refresh -s delete_repo
gh repo delete ComputeCycles/cc-harness-core --yes
```

**Size** — half a day.

---

**Reads:** [Rec G](../03-recommendations/G-repo-and-marketplace-topology.md) ·
[§7.1](../06-reference-schemas.md#71-marketplacejson--at-repoclaude-pluginmarketplacejson) ·
[§8 native mechanisms](../08-native-mechanisms.md)
