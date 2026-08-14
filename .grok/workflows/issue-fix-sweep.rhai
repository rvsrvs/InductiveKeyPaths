// Mirror of .claude/workflows/issue-fix-sweep.js — Grok Rhai port.
// Enumerate only; the skill drives the per-bug issue-fix loop.
// Contract: .grok/workflows/README.md
let meta = #{
    name: "issue-fix-sweep",
    description: "Enumerate open kind:bug entries, sort P0→P3, apply optional priority filter, and return the sorted list. The calling skill drives the per-bug loop — posting a text message before and after each issue-fix Workflow call — so results are visible in the conversation window. Optional args.priority limits to one tier.",
    phases: [
        #{ title: "Enumerate", detail: "run plan-bug-enumerate.sh; extract id+priority via awk; sort P0→P3; apply optional priority filter; return list to skill" },
    ],
};

let enum_schema = #{
    "type": "object",
    "required": ["bugs", "totalOpen"],
    "properties": #{
        "bugs": #{
            "type": "array",
            "items": #{
                "type": "object",
                "required": ["id", "priority"],
                "properties": #{
                    "id": #{ "type": "string" },
                    "priority": #{ "type": "string" },
                },
            },
        },
        "totalOpen": #{ "type": "number" },
        "untaggedCount": #{ "type": "number" },
    },
};

let pri_filter = "";
if args != () && args.priority != () && args.priority != "" {
    pri_filter = args.priority;
}

phase("Enumerate");

let p = "";
p += "Run this pipeline with brew bash 5 and return the schema. Use tools.\n\n";
p += "TOTAL=$(/opt/homebrew/bin/bash \"$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh\" --kind bug | wc -l | tr -d ' ')\n\n";
p += "/opt/homebrew/bin/bash \"$(git rev-parse --show-toplevel)/.claude/scripts/plan-bug-enumerate.sh\" --kind bug \\\n";
p += "  | awk -F'\\t' 'match($3, /priority:(P[0-3])/) { print $1 \"\\t\" substr($3, RSTART+9, 2) }' \\\n";
p += "  | sort -t$'\\t' -k2,2\n\n";
if pri_filter != "" {
    p += "Then keep only lines whose priority column is exactly " + pri_filter + " (uppercase P0-P3).\n";
}
p += "Return:\n";
p += "  bugs          — array of { id, priority } sorted P0 then P1 then P2 then P3\n";
p += "  totalOpen     — integer TOTAL (all open bugs, tagged + untagged)\n";
p += "  untaggedCount — totalOpen minus number of tagged bugs before the optional filter\n";
p += "If no output, return { bugs: [], totalOpen: 0, untaggedCount: 0 }.";

let r = agent(p, #{
    label: "enumerate",
    phase: "Enumerate",
    capability_mode: "read-only",
    output_schema: enum_schema,
});

if r == () || !r.success || r.output == () {
    log("No open tagged bugs found — nothing to sweep.");
    complete(#{ bugs: [], totalCount: 0, untaggedCount: 0 });
}

let total_open = if r.output.totalOpen != () { r.output.totalOpen } else { 0 };
let untagged = if r.output.untaggedCount != () { r.output.untaggedCount } else { 0 };
let bugs = if r.output.bugs != () { r.output.bugs } else { [] };
if type_of(bugs) != "array" { bugs = []; }

if untagged > 0 {
    log("Warning: " + untagged.to_string() + " bug(s) have no priority:P* label and were skipped. Run /issue-triage.");
}
if pri_filter != "" {
    log("Priority filter: " + pri_filter);
}

log("Enumerate complete — returning list to skill.");
complete(#{
    bugs: bugs,
    totalCount: total_open,
    untaggedCount: untagged,
});
