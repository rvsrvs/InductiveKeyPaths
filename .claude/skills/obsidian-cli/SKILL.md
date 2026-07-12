---
name: obsidian-cli
description: This skill should be used when the user asks to interact with an Obsidian vault using the obsidian CLI — including reading, creating, or appending notes, searching vault content, setting frontmatter properties, viewing backlinks, managing tasks, or reloading plugins after making changes. Also covers plugin and theme development workflows (console errors, screenshots, dev tooling).
source: https://github.com/kepano/obsidian-skills/tree/main/skills/obsidian-cli
allowed-tools: Bash(obsidian *)
---

# Obsidian CLI

Use the `obsidian` CLI to interact with a running Obsidian instance. Requires Obsidian to be open.

## Setup

**CLI location:** `/Applications/Obsidian.app/Contents/MacOS/obsidian-cli`  
Enable in: Obsidian → Settings → General → Advanced → CLI toggle.  
Symlink for PATH convenience: `ln -s /Applications/Obsidian.app/Contents/MacOS/obsidian-cli /usr/local/bin/obsidian`

## Command reference

Run `obsidian help` to see all available commands (always current). Full docs: https://help.obsidian.md/cli

## Syntax

**Parameters** take a value with `=`. Quote values with spaces:

```bash
obsidian create name="My Note" content="Hello world"
```

**Flags** are boolean switches with no value:

```bash
obsidian create name="My Note" silent overwrite
```

For multiline content use `\n` for newline and `\t` for tab.

## File targeting

Many commands accept `file` or `path` to target a file. Without either, the active file is used.

- `file=<name>` — resolves like a wikilink (name only, no path or extension needed)
- `path=<path>` — exact path from vault root, e.g. `wiki/InductiveKeyPath.md`

## Vault targeting

Commands target the most recently focused vault by default. Use `vault=<name>` as the first parameter to target a specific vault:

```bash
obsidian vault="InductiveKeyPath" search query="test"
```

## Common patterns

```bash
obsidian read file="InductiveKeyPath"
obsidian create name="New Note" content="# Hello" silent
obsidian append file="My Note" content="New line"
obsidian search query="search term" limit=10
obsidian property:set name="status" value="done" file="My Note"
obsidian backlinks file="InductiveKeyPath"
```

## Useful modifiers

| Modifier | Effect |
|---|---|
| `--copy` | Copy command output to clipboard |
| `silent` | Prevent files from opening in Obsidian |
| `total` | Return a count on list commands |

## Plugin development

```bash
obsidian plugin:reload id=my-plugin
obsidian dev:errors
obsidian dev:screenshot path=screenshot.png
obsidian dev:console level=error
```

