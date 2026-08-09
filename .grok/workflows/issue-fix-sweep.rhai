// Mirror of .claude/workflows/issue-fix-sweep.js — Grok Rhai port.
// Not yet implemented: see .claude/workflows/issue-fix-sweep.js for the canonical implementation.
// Contract: .grok/workflows/README.md
let meta = #{
    name: "issue-fix-sweep",
    description: "Prepare all open bugs (reading persisted priority:P* labels) then fix or close them serially — highest priority first. When NOT to use: use /issue-fix for a single known bug ID, or /issue-triage when you only need a priority report without attempting fixes.",
    phases: [
        #{ title: "Prepare", detail: "enumerate open bugs; split by priority:P* label; warn on untagged; sort P0→P3" },
        #{ title: "Sweep",   detail: "serial loop: issue-fix workflow per bug, P0 first" },
        #{ title: "Report",  detail: "summarize outcomes: fixed, closed, failed" },
    ],
};

complete(#{ status: "DISCOVER_ERROR", message: "issue-fix-sweep Rhai mirror is not yet implemented; use the Claude JS harness." });
