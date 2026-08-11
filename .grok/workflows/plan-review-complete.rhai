// Mirror of .claude/workflows/plan-review-complete.js — Grok Rhai port.
// Contract: .grok/workflows/README.md
let meta = #{
    name: "plan-review-complete",
    description: "Post-review completion: file design-concern bugs in parallel then (optionally) apply findings, sync to git-bug, import/reimport, and commit",
    phases: [
        #{ title: "File", detail: "file a design bug per designConcern (parallel fan-out)" },
        #{ title: "Apply", detail: "apply Should-fix findings to the plan file, run plan-reimport.sh, and commit" },
    ],
};

// Grok does not implement plan-review-complete yet.
// This stub satisfies the JS/Rhai parity gate; the Claude JS workflow is canonical.
// Implement when Grok Build supports workflow fan-out (parallel/pipeline).
throw "plan-review-complete is not yet implemented for Grok; use Claude Code";
