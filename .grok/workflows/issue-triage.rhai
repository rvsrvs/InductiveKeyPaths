// Mirror of .claude/workflows/issue-triage.js — Grok Rhai port.
// Not yet implemented: see .claude/workflows/issue-triage.js for the canonical implementation.
// Contract: .grok/workflows/README.md
let meta = #{
    name: "issue-triage",
    description: "Two-mode bug triage workflow. Mode 1 (default): classify untagged bugs (args.all=true re-evaluates all open bugs), write priority labels, synthesize a report. Compliance sweep is handled separately by the issue-triage skill after this workflow completes. Mode 2 (args.bugIds): targeted re-triage — filter to requested IDs, classify via LLM, overwrite labels, return old→new report.",
    phases: [
        #{ title: "Mode 1 — Enumerate", detail: "run plan-bug-enumerate.sh --kind bug to list all open bugs" },
        #{ title: "Mode 1 — Filter", detail: "read JSONL cache; pure-JS skip for pre-labeled bugs (default) or re-evaluate all when args.all=true; return immediately if nothing to classify" },
        #{ title: "Mode 1 — Classify", detail: "pipeline: classify each untagged group then immediately format its table (no barrier)" },
        #{ title: "Mode 1 — Write Labels", detail: "call plan-bug-set-priority.sh + triage-cache-write.sh for each classified bug; log and skip individual errors" },
        #{ title: "Mode 1 — Synthesize", detail: "JS-only assembly: sort groups by priority, concatenate tables, add totals" },
        #{ title: "Mode 2 — Enumerate + Filter to requested IDs", detail: "enumerate all open bugs, filter to args.bugIds; warn on IDs not found in the store" },
        #{ title: "Mode 2 — Classify", detail: "pass the filtered bug set (no grouping) through LLM classify using P0P3_SIGNALS + CLASSIFIED_SCHEMA" },
        #{ title: "Mode 2 — Write Labels", detail: "call plan-bug-set-priority.sh per bug; individual errors logged and skipped" },
        #{ title: "Mode 2 — Report", detail: "return structured report of each re-classified bug with old priority → new priority" },
    ],
};

complete(#{ status: "DISCOVER_ERROR", message: "issue-triage Rhai mirror is not yet implemented; use the Claude JS harness." });
