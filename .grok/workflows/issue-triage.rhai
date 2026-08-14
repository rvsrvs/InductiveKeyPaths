// Mirror of .claude/workflows/issue-triage.js — Grok Rhai port.
// Filter/classify/write run in agents (no TSV parse or for-in over agent arrays).
// pipeline() → one classify agent per mode. Contract: .grok/workflows/README.md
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

let report_schema = #{
    "type": "object",
    "required": ["report", "totalCount", "newlyLabeled"],
    "properties": #{
        "report": #{ "type": "string" },
        "totalCount": #{ "type": "number" },
        "newlyLabeled": #{ "type": "number" },
        "writeCount": #{ "type": "number" },
        "writeErrors": #{ "type": "number" },
        "totalsP0": #{ "type": "number" },
        "totalsP1": #{ "type": "number" },
        "totalsP2": #{ "type": "number" },
        "totalsP3": #{ "type": "number" },
    },
};

let mode2_schema = #{
    "type": "object",
    "required": ["report", "writeCount"],
    "properties": #{
        "report": #{ "type": "string" },
        "writeCount": #{ "type": "number" },
        "writeErrors": #{ "type": "number" },
        "notFound": #{ "type": "array", "items": #{ "type": "string" } },
    },
};

let bug_ids = if args == () { () } else { args.bugIds };
let is_mode2 = bug_ids != () && type_of(bug_ids) == "array" && bug_ids.len() > 0;
let is_all = !is_mode2 && args != () && args.all == true;
let date_s = if args != () && args.date != () { args.date } else { "" };

let signals = "";
signals += "P0-P3 Severity:\n";
signals += "- P0: Blocking with no workaround; data-loss risk; CI/land path broken\n";
signals += "- P1: Performance regression with measured numbers; hard workflow stall\n";
signals += "- P2: Design-question bug; deferred with known resolution path; soft workflow degradation\n";
signals += "- P3: Out-of-scope; accepted residual; cosmetic or doc-only\n";

if is_mode2 {
    phase("Mode 2 — Enumerate + Filter to requested IDs");
    let ids_text = "";
    let k = 0;
    while k < bug_ids.len() {
        ids_text += bug_ids[k] + "\n";
        k += 1;
    }
    log("Mode 2: targeted re-triage");

    phase("Mode 2 — Classify");
    phase("Mode 2 — Write Labels");
    phase("Mode 2 — Report");

    let m2 = "";
    m2 += "Targeted re-triage (Mode 2) for these bug IDs (full or 7-char prefix):\n";
    m2 += ids_text + "\n";
    m2 += "Use brew bash 5. Do not invent IDs.\n\n";
    m2 += "1. Enumerate: /opt/homebrew/bin/bash \"$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh\" --kind bug\n";
    m2 += "   Lines are id<TAB>status<TAB>labels<TAB>title.\n";
    m2 += "2. Match requested IDs (full or first 7 chars). List not-found IDs.\n";
    m2 += "3. Classify each matched bug independently.\n" + signals + "\n";
    m2 += "4. For each classified bug write the label then the cache:\n";
    m2 += "   /opt/homebrew/bin/bash \"$ROOT/.claude/scripts/plan-bug-set-priority.sh\" <id> <P0|P1|P2|P3>\n";
    m2 += "   /opt/homebrew/bin/bash \"$ROOT/.claude/scripts/triage-cache-write.sh\" <id> <P>\n";
    m2 += "   Skip individual write errors; count them.\n";
    m2 += "5. Return report as a markdown table:\n";
    m2 += "   ## Bug Re-Triage (Mode 2)\n";
    m2 += "   | ID | Title | Old Priority | New Priority | Notes |\n";
    m2 += "   plus writeCount, writeErrors, notFound[].";

    let r2 = agent(m2, #{
        label: "mode2",
        capability_mode: "execute",
        output_schema: mode2_schema,
    });
    if r2 == () || !r2.success || r2.output == () {
        complete(#{
            mode: 2,
            report: "## Bug Re-Triage (Mode 2)\n\nClassification failed — no results returned.",
            requestedIds: bug_ids,
            reclassified: [],
            writeCount: 0,
            writeErrors: 0,
        });
    }
    complete(#{
        mode: 2,
        report: r2.output.report,
        requestedIds: bug_ids,
        notFound: r2.output.notFound,
        writeCount: r2.output.writeCount,
        writeErrors: r2.output.writeErrors,
    });
}

phase("Mode 1 — Enumerate");
phase("Mode 1 — Filter");
phase("Mode 1 — Classify");
phase("Mode 1 — Write Labels");
phase("Mode 1 — Synthesize");

let scope = if is_all { "re-evaluate ALL open bugs including those with priority:P* labels" } else { "only bugs that lack a priority:P0-P3 label AND are not already in .claude/triage-cache.jsonl" };
let m1 = "";
m1 += "Mode 1 bug triage. Use brew bash 5 and tools. Do not invent IDs.\n\n";
m1 += "1. Enumerate: /opt/homebrew/bin/bash \"$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh\" --kind bug\n";
m1 += "   Lines: id<TAB>status<TAB>labels<TAB>title. totalCount = number of lines.\n";
m1 += "2. Filter: " + scope + ".\n";
m1 += "   A priority:P* label is exactly priority:P0, P1, P2, or P3 (not priority:high/med/low).\n";
m1 += "   If the cache file exists, skip ids already present.\n";
m1 += "   If nothing remains, return report='## Bug Triage\\n\\nAll N bugs already have priority labels.', totalCount=N, newlyLabeled=0.\n";
m1 += "3. Classify remaining bugs using:\n" + signals + "\n";
m1 += "   Group by component (at most 10 groups). Build markdown tables per group:\n";
m1 += "   ### <component>\\n| ID | Title | Priority | Notes |\\n";
m1 += "4. For each classified bug:\n";
m1 += "   plan-bug-set-priority.sh <id> <P> then triage-cache-write.sh <id> <P>\n";
m1 += "   Count writeCount / writeErrors. Do not abort on one failure.\n";
m1 += "5. Synthesize report:\n";
if date_s != "" {
    m1 += "   ## Bug Triage — " + date_s + "\n";
} else {
    m1 += "   ## Bug Triage — <today YYYY-MM-DD>\n";
}
m1 += "   then the group tables, then a line:\n";
m1 += "   **Total open:** N  |  **Newly labeled:** M  |  P0: a  |  P1: b  |  P2: c  |  P3: d\n";
m1 += "Return report, totalCount, newlyLabeled, writeCount, writeErrors, totalsP0..totalsP3.";

let r1 = agent(m1, #{
    label: "mode1",
    capability_mode: "execute",
    output_schema: report_schema,
});

if r1 == () || !r1.success || r1.output == () {
    complete(#{
        report: "## Bug Triage\n\nEnumeration or classification failed.",
        totalCount: 0,
        newlyLabeled: 0,
    });
}

let t0 = if r1.output.totalsP0 != () { r1.output.totalsP0 } else { 0 };
let t1 = if r1.output.totalsP1 != () { r1.output.totalsP1 } else { 0 };
let t2 = if r1.output.totalsP2 != () { r1.output.totalsP2 } else { 0 };
let t3 = if r1.output.totalsP3 != () { r1.output.totalsP3 } else { 0 };

complete(#{
    report: r1.output.report,
    totalCount: r1.output.totalCount,
    newlyLabeled: r1.output.newlyLabeled,
    totals: #{ P0: t0, P1: t1, P2: t2, P3: t3 },
});
