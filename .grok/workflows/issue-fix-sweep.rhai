// Mirror of .claude/workflows/issue-fix-sweep.js — Grok Rhai port.
// Not yet implemented: see .claude/workflows/issue-fix-sweep.js for the canonical implementation.
// Contract: .grok/workflows/README.md
let meta = #{
    name: "issue-fix-sweep",
    description: 'Enumerate open kind:bug entries, sort by priority P0→P3, and return a priority-sorted list. The calling skill drives the per-bug loop via sequential Workflow calls — one issue-fix per bug — reporting each result as a conversation text message so progress is visible in all contexts (CLI and Xcode). Optional args.priority (e.g. "P2") limits to one tier. When NOT to use: use /issue-fix for a single known bug ID, or /issue-triage when you only need a priority report.',
    phases: [
        #{ title: "Prepare", detail: "enumerate open bugs; split by priority:P* label; warn on untagged; apply optional priority filter; sort P0→P3; return list" },
    ],
};

complete(#{ status: "DISCOVER_ERROR", message: "issue-fix-sweep Rhai mirror is not yet implemented; use the Claude JS harness." });
