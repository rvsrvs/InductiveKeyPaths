// Mirror of .claude/workflows/stop-review-sweep.js — Grok Rhai port.
// Not yet implemented: see .claude/workflows/stop-review-sweep.js for the canonical implementation.
// Contract: .grok/workflows/README.md
let meta = #{
    name: "stop-review-sweep",
    description: "Enumerate false-positive STOP bugs (completeness class), run phase-commit-gate.sh against each, close confirmed false-positives, and label ambiguous cases needs-review. When NOT to use: for non-completeness STOP bugs (scope, test-validity, test-failure) — those require manual review and this workflow will not close them.",
    phases: [
        #{ title: "Enumerate", detail: "collect target bug IDs from args.bugIds or open-bug default; parse plan-label + phase-id from each body" },
        #{ title: "Gate",      detail: "pipeline: run phase-commit-gate.sh per bug via agent; return { bug, commit, passed }" },
        #{ title: "Close",     detail: "close PASS bugs with SHA comment; label FAIL bugs needs-review" },
    ],
};

complete(#{ status: "DISCOVER_ERROR", message: "stop-review-sweep Rhai mirror is not yet implemented; use the Claude JS harness." });
