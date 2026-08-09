// Mirror of .claude/workflows/issue-fix.js — Grok Rhai port.
// Not yet implemented: see .claude/workflows/issue-fix.js for the canonical implementation.
// Contract: .grok/workflows/README.md
let meta = #{
    name: "issue-fix",
    description: "Assess a single bug: close stale/not-applicable with rationale, or fix with tests + build verify + commit, then record the outcome. When NOT to use: invoke /issue-review directly when you only need to inspect, annotate, or label a bug without attempting a fix.",
    phases: [
        #{ title: "Read",   detail: "load full bug record via issue-review.sh --id" },
        #{ title: "Assess", detail: "classify as close-stale, close-notapplicable, or fix" },
        #{ title: "Fix",    detail: "implement minimal fix + write tests; build + run tests + commit" },
        #{ title: "Record", detail: "comment + close (fixed/dismissed) or comment only (failed, left open)" },
    ],
};

complete(#{ status: "DISCOVER_ERROR", message: "issue-fix Rhai mirror is not yet implemented; use the Claude JS harness." });
