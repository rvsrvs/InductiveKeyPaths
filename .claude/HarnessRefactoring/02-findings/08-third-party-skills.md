# F8 — Third-party skills arrive under-engineered

*Plan §3.8.* Up: [Findings index](README.md) · [Map](../README.md)

All 20 `pfw-*` skills: **4,767 lines of prose, 0 executable files.** Every decision is made by the
model at inference time — the same defect as [§3.2](02-divergent-hand-ports.md), arriving from
outside. They are consumed as **symlinks into `~/.pfw/skills/`**, so "modify for my own use" has
nowhere to write.

---

**Leads to:** [Rec B — the `vendor` tier](../03-recommendations/B-pack-repos.md) ·
[Rec E — `cc-harness vendor pull`](../03-recommendations/E-harness-cli.md) ·
[Decisions — fork and harden](../04-decisions.md)
**Audit:** [verified — 20 skills, 4,767 lines, 0 executables, 20 symlinks](../audit/01-verified-claims.md)
