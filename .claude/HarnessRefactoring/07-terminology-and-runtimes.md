# Terminology and runtime topology

*Plan §8.* Up: [Map](README.md)

Words that caused confusion, and what replaced them.

| Term | Status | Meaning |
|---|---|---|
| **workflow spec** | ✅ use this | `*.workflow.toml` — plain data file listing one workflow's steps in order, in no host's language. Read natively by QuillCode; emitted to `.js`/`.rhai` for others. |
| ~~IR~~ | ❌ retired | Compiler jargon; said nothing about what the file does. |
| ~~manifest~~ (for the above) | ❌ retired | Already means three other things below. |
| plugin manifest | existing | `plugin.json` — a pack's descriptor |
| marketplace manifest | existing | `marketplace.json` — the pack list |
| package manifest | existing | `Package.swift` — Swift's own, untouched |
| portable set | rename | What `portable-pack` calls its "manifest": live output of `--list-portable` |
| **emitter** | use | Per-host generator: spec → `.js` / `.rhai` |
| **pack** | use | One versioned unit of skills+commands+scripts+workflows = one plugin |
| **invocation class** | use | `explicit` (you type it) / `discovered` (model finds it) / `both`. Declared as `metadata.invocation`; emitted as `disable-model-invocation` on conversion |
| **`harness exec`** | use | The cross-pack call form. `${CLAUDE_PLUGIN_ROOT}` resolves only the *calling* pack; `harness exec` resolves the owning one |

## Runtime topology

```mermaid
graph LR
  subgraph R["Workflow runtimes — need an emitter"]
    CC["Claude Code<br/>JS"]
    GB["Grok Build<br/>Rhai"]
    QC["QuillCode agent<br/>spec, native"]
  end
  subgraph C["ACP clients — cost nothing"]
    XC["Xcode<br/>primary surface<br/>ACP confirmed"]
    Z["Zed"]
    T["TUI / web"]
    X["Cursor / pi.dev / dsh"]
  end
  XC --> QC
  Z --> QC
  T --> QC
  X --> QC
```

**ACP standardises the editor↔agent seam, not the orchestration language.** It has no concept of
phases, fan-out or pipelines. What it decides is *which component* runs workflows. Anything speaking
ACP to your agent is a **client** and costs nothing; only something shipping its own agent loop *and*
workflow language is a **runtime**.

**Xcode's ACP support was recorded as confirmed** — but with no citation anywhere in this package,
which is why rev 4 moved it back to [§5.2 open #1](04-decisions.md#52-open). Everything below is what
follows *if* it holds; get a source before relying on it. The
consequence is larger than "no shim needed": the primary surface reaches QuillCode over a standard
seam, so QuillCode-as-reference-implementation
([Rec A, Move 3](03-recommendations/A-workflows-orchestrate.md)) is a real target rather than an
aspiration, and the client row genuinely costs nothing. Every remaining open item is now about
*emitting* the spec, not about whether anything can consume it.

---

**A fourth invocation path exists** that the `explicit`/`discovered`/`both` vocabulary does not name:
discovery through the generated executable index — see [F11](02-findings/11-executable-index.md).
