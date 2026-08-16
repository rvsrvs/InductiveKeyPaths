// GENERATED FROM plan-implement.workflow.yaml — DO NOT EDIT
// emitter: grok.sh 0.3.0   pack: plan-lifecycle   spec sha: fd0f2dc
// degraded: parallel → sequential (Rhai has no parallel primitive)
let meta = #{
    name: "plan-implement",
    description: "Run all remaining phases of a plan unattended with per-phase review gate",
    whenToUse: "When a PlanN.md plan has remaining phases to implement end-to-end and unattended serial execution with per-phase review gates is required. Invoke via /plan-lifecycle:plan-implement; do not call directly.",
    phases: [
        #{ title: "Discover", detail: "resolve the plan file, read its checklist marks and its phase list, and subtract one from the other" },
        #{ title: "Implement", detail: "a phase-implement subagent for each remaining phase, briefed by a pre-dispatched scout" },
        #{ title: "Review", detail: "file-type review gates, the deterministic completeness gates, then a phase-review subagent" },
    ],
};

let plan = if args == () { () } else { args.plan };
if plan == () {
    complete(#{ error: "args.plan is required" });
}

let endPhase = if args == () || args.endPhase == () { "" } else { args.endPhase };

let discover_schema = #{
    "properties": #{
        "planFile": #{ "type": "string" },
        "planId": #{ "type": "string" },
        "resolved": #{ "type": "boolean" },
    },
    "required": ["planId", "planFile", "resolved"],
    "type": "object",
};

let ledger_schema = #{
    "properties": #{ "completedPhases": #{ "items": #{ "type": "string" }, "type": "array" } },
    "required": ["completedPhases"],
    "type": "object",
};

let plan_data_schema = #{
    "properties": #{
        "phases": #{
            "items": #{
                "properties": #{ "id": #{ "type": "string" }, "isFinal": #{ "type": "boolean" }, "title": #{ "type": "string" } },
                "required": ["id", "title", "isFinal"],
                "type": "object",
            },
            "type": "array",
        },
    },
    "required": ["phases"],
    "type": "object",
};

let remaining_schema = #{
    "properties": #{
        "ids": #{ "type": "string" },
        "lastIsFinal": #{ "type": "boolean" },
        "remaining": #{
            "items": #{
                "properties": #{ "id": #{ "type": "string" }, "isFinal": #{ "type": "boolean" }, "title": #{ "type": "string" } },
                "required": ["id", "title", "isFinal"],
                "type": "object",
            },
            "type": "array",
        },
        "remainingCount": #{ "type": "integer" },
    },
    "required": ["remaining", "remainingCount", "ids", "lastIsFinal"],
    "type": "object",
};

let file_type_review_schema = #{
    "properties": #{ "reason": #{ "type": "string" }, "verdict": #{ "enum": ["PASS", "FAIL"], "type": "string" } },
    "required": ["verdict"],
    "type": "object",
};

let gates_schema = #{
    "properties": #{
        "checklistOutput": #{ "type": "string" },
        "checklistPassed": #{ "type": "boolean" },
        "commitOutput": #{ "type": "string" },
        "commitPassed": #{ "type": "boolean" },
        "failedGate": #{ "type": "string" },
        "output": #{ "type": "string" },
        "passed": #{ "type": "boolean" },
        "recovery": #{ "type": "string" },
    },
    "required": ["passed", "failedGate", "output"],
    "type": "object",
};

let review_schema = #{
    "properties": #{
        "findings": #{
            "items": #{
                "properties": #{
                    "category": #{ "enum": ["scope", "completeness", "test-validity", "test-failure"], "type": "string" },
                    "description": #{ "type": "string" },
                    "evidence": #{ "type": "string" },
                    "file": #{ "type": "string" },
                    "severity": #{ "enum": ["blocking", "warning"], "type": "string" },
                },
                "required": ["category", "severity", "description"],
                "type": "object",
            },
            "type": "array",
        },
        "stopClass": #{ "enum": ["scope", "completeness", "test-validity", "test-failure"], "type": "string" },
        "verdict": #{ "enum": ["PASS", "FAIL"], "type": "string" },
    },
    "required": ["verdict", "findings", "stopClass"],
    "type": "object",
};

phase("Discover");

let discover = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec plan-implement-discover.sh " + plan + "'\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
    label: "discover",
    phase: "Discover",
    capability_mode: "read",
    output_schema: discover_schema,
});
if discover == () || !discover.success || discover.output == () {
    complete(#{ plan: plan, status: "DISCOVER_ERROR" });
}
if !discover.output.resolved {
    complete(#{ plan: plan, status: "DISCOVER_ERROR" });
}

let ledger = agent("Read plans/" + discover.output.planFile + " at the repo root.\n\nA phase is COMPLETE when EVERY item under its \"### Checklist\" is marked \"[x]\" (none\nleft as \"[ ]\", \"[~]\", or \"[!]\").\n\nReturn the ordinals of all complete phases as completedPhases. Extract the ordinal from\neach \"## Phase N\" header — for example \"## Phase 0 — Housekeeping\" → \"0\",\n\"## Phase 2.1 — ...\" → \"2.1\".\n\nThis is the SOURCE=file resume trace: a phase's checklist marks are committed together\nwith that phase, so committed \"[x]\" marks are the durable record of completion.\n\nIf no phase is fully checked, return completedPhases: [].", #{
    label: "ledger",
    phase: "Discover",
    capability_mode: "read",
    output_schema: ledger_schema,
});
let plan_data = agent("Read plans/" + discover.output.planFile + " at the repo root.\n\nReturn the ordered list of ALL phases (including Exports and Commit & Tag). For each\nphase, provide its id, title, and isFinal: true only for the last phase\n(Commit & Tag).\n\nThe id must be exactly the ordinal from the \"## Phase N:\" header — for example\n\"## Phase 1:\" → id \"1\", \"## Phase 2.1:\" → id \"2.1\". Never prepend the plan number or\nuse \"/\" separators.", #{
    label: "parse-plan",
    phase: "Discover",
    capability_mode: "read",
    output_schema: plan_data_schema,
});
let read_plan = [ledger, plan_data];

let select_1 = if endPhase != "" { "--end-phase " + endPhase } else { "" };
let remaining = agent("Run exactly this command, feeding it the here-document that follows on standard input:\n\n/opt/homebrew/bin/bash -c 'harness exec plan-implement-remaining.sh " + select_1 + "' <<'HARNESS_STDIN'\n{ \"completedPhases\": " + json_encode(ledger.output.completedPhases) + ", \"phases\": " + json_encode(plan_data.output.phases) + " }\nHARNESS_STDIN\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
    label: "remaining",
    phase: "Discover",
    capability_mode: "read",
    output_schema: remaining_schema,
});
if remaining == () || !remaining.success || remaining.output == () {
    complete(#{ plan: plan, status: "DISCOVER_ERROR" });
}
if remaining.output.remainingCount == 0 {
    complete(#{ completedPhases: "[]", isFinalPhase: false, plan: plan, status: "COMPLETE" });
}

log("Running " + remaining.output.remainingCount + " phase(s): " + remaining.output.ids);

phase("Implement");

for p in remaining.output.remaining {
    let scout = agent("You are a Phase Scout. Read the project orientation documents and return a compact\nphase brief. Follow the spec exactly: it is `references/scout-brief-spec.md` inside the\nplan-lifecycle pack's phase-implement skill.\n\nThe plan file is: plans/" + discover.output.planFile + "\nSubstitute PLAN=" + plan + ", PHASE=" + p.id + ", Plan[PLAN].md=plans/" + discover.output.planFile + "\nthroughout the spec.\n\nReturn ONLY the structured brief text — no preamble, no commentary.", #{
        label: "scout:" + p.id,
        phase: "Implement",
        capability_mode: "read",
    });
    if scout == () || !scout.success || scout.output == () {
        scout = #{ success: true, output: "(scout returned no output — read plans/" + discover.output.planFile + " directly for Phase " + p.id + " steps and checklist)" };
    }

    let impl = agent("Read and follow the plan-lifecycle pack's phase-implement SKILL.md exactly, with these\nexceptions:\n- Skip Step 4 (Phase Scout): the brief is already provided below — use it directly.\n  THE BRIEF IS YOUR INPUT, NOT YOUR OUTPUT. Do not return the brief text. After reading\n  it, proceed immediately to the RESUME CHECK and then to implementation. Returning the\n  brief as your final response is always wrong — the workflow verifies a commit, not a\n  brief.\n- Skip Step 6 (Surface ambiguities): this is an unattended run. Proceed with the most\n  conservative reasonable interpretation of anything unspecified or ambiguous, and note\n  any such assumption in the commit message body.\n- Skip Step 14 (Land the branch): do not push, create a PR, or merge — the\n  orchestrating workflow handles that.\n\nPHASE SCOUT BRIEF (Step 4 already dispatched — do NOT dispatch another scout):\n--- BEGIN BRIEF ---\n" + scout.output + "\n--- END BRIEF ---\n\nRESUME CHECK — before you start, look for partial work a prior failed attempt at THIS\nphase left stashed. Run `git stash list` and look for a line containing\n'plan-implement WIP: Phase " + p.id + " (" + plan + ")'. If a matching stash exists, do NOT\nblindly start over: inspect it with 'git stash show -p <ref>' (the <ref> is the\n'stash@{N}' at the start of the matching line) and compare it against Phase " + p.id + "'s\nSteps in the plan. Then decide:\n- If the stashed work is a sound, on-scope start: apply it with 'git stash apply <ref>'\n  and continue building from there.\n- If it is wrong, incomplete in a misleading way, or diverges from the plan: discard it\n  and start fresh.\nEither way, state in the commit body which stash you found, whether you applied or\ndiscarded it, and why. If no matching stash exists, proceed normally.\n\nIMPORTANT: You MUST complete through Step 13 (Commit) before returning. The workflow\nverifies your commit and ledger entry immediately after you return. Do not return early\n— if a build or review step fails, fix it and continue.\n\nCRITICAL FAILURE MODE — do not return a gate result as final output: if your last\naction was running /swift:code-review, /meta:workflow-review, /core:script-review,\n/knowledge:markdown-review, SwiftProjectRules, swiftlint, shfmt, markdownlint, or ANY\nlint/format/review check and it returned PASS, Ready, or clean, you have NOT finished\nthe phase. Gate pass is not phase complete. /meta:workflow-review returning \"Ready\" is\nespecially dangerous — it is a pre-flight gate inside the git-commit skill, not the\ncommit itself. You must continue to Steps 11 (mark every checklist item [x]), 12\n(update CHANGELOG.md), and 13 (git commit via the git-commit skill). Returning a\n\"passed\", \"clean\", \"Ready\", or \"no violations\" gate report as your final text without\nhaving committed is always an error.\n\nPlan: " + plan + "  Phase: " + p.id, #{
        label: "impl:" + p.id,
        phase: "Implement",
        capability_mode: "write",
    });
    if impl.output == () || impl.output == "" {
        phase("Review");

        let triage_impl = agent("Run exactly this command, feeding it the here-document that follows on standard input:\n\n/opt/homebrew/bin/bash -c 'harness exec plan-stop-triage.sh --plan " + plan + " --phase " + p.id + " --class completeness --code impl --handoff-stdin' <<'HARNESS_STDIN'\n(no handoff — the implementing agent returned nothing)\nHARNESS_STDIN\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
            label: "triage_impl",
            phase: "Review",
            capability_mode: "write",
        });
        if true {
            complete(#{
                handoff: "(no handoff — the implementing agent returned nothing)",
                phase: p.id,
                plan: plan,
                status: "STOPPED",
                triage: triage_impl.output,
            });
        }
    }

    let file_type_review = agent("Determine whether the latest commit (HEAD) touched any files matching:\n  a) any *.sh under a pack's scripts/ or a skill's scripts/\n  b) any .claude/workflows/*.js\n\nRun: git show --name-only HEAD --format=''\n\nFor each category present:\n  a) Invoke /core:script-review --no-index-check on the .sh files\n  b) Invoke /meta:workflow-review --no-parity-check on the .js files\n\nThe --no-index-check and --no-parity-check flags suppress global ecosystem checks —\nthose are pre-commit responsibilities, not per-phase ones. Per-file checks still run.\n\nIf no files match either category, return verdict=PASS, reason=\"no script or workflow\nfiles in commit\". Return verdict=PASS if all reviews pass. Return verdict=FAIL with a\nreason listing each blocking finding if any review has Must-fix findings.", #{
        label: "file-type-review:" + p.id,
        phase: "Review",
        capability_mode: "read",
        output_schema: file_type_review_schema,
    });
    if file_type_review.output.verdict == "FAIL" {
        let triage_file_type = agent("Run exactly this command, feeding it the here-document that follows on standard input:\n\n/opt/homebrew/bin/bash -c 'harness exec plan-stop-triage.sh --plan " + plan + " --phase " + p.id + " --class completeness --code verify --handoff-stdin' <<'HARNESS_STDIN'\n" + impl.output + "\nHARNESS_STDIN\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
            label: "triage_file_type",
            phase: "Review",
            capability_mode: "write",
        });
        if true {
            complete(#{
                handoff: impl.output,
                phase: p.id,
                plan: plan,
                reason: "script-review or workflow-review failed for Phase " + p.id + ": " + file_type_review.output.reason,
                status: "STOPPED",
                triage: triage_file_type.output,
            });
        }
    }

    let gates = agent("Run exactly this command:\n\n/opt/homebrew/bin/bash -c 'harness exec plan-implement-gates.sh --plan " + plan + " --phase " + p.id + " --plan-file plans/" + discover.output.planFile + "'\n\nIt prints one JSON object on stdout. Return that object unchanged. Do not decide anything yourself, do not re-read any source, and do not repair or reinterpret any field.", #{
        label: "gates",
        phase: "Review",
        capability_mode: "write",
        output_schema: gates_schema,
    });
    if gates == () || !gates.success || gates.output == () {
        complete(#{
            handoff: impl.output,
            phase: p.id,
            plan: plan,
            reason: "the completeness gates produced no result for Phase " + p.id,
            status: "STOPPED",
        });
    }
    if !gates.output.passed {
        let triage_gates = agent("Run exactly this command, feeding it the here-document that follows on standard input:\n\n/opt/homebrew/bin/bash -c 'harness exec plan-stop-triage.sh --plan " + plan + " --phase " + p.id + " --class completeness --code accept --handoff-stdin' <<'HARNESS_STDIN'\n" + impl.output + "\nHARNESS_STDIN\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
            label: "triage_gates",
            phase: "Review",
            capability_mode: "write",
        });
        if true {
            complete(#{
                handoff: impl.output,
                phase: p.id,
                plan: plan,
                reason: "the " + gates.output.failedGate + " gate failed for Phase " + p.id + ": " + gates.output.output,
                status: "STOPPED",
                triage: triage_gates.output,
            });
        }
    }

    let review = agent("Read and follow the plan-lifecycle pack's phase-review SKILL.md exactly.\n\nPlan: " + plan + "  Phase: " + p.id + "\n\nReturn the verdict, the findings, and stopClass — the category of the finding that\nwould stop this phase (one of scope, completeness, test-validity, test-failure). On a\nPASS, set stopClass to \"completeness\"; it is not read.", #{
        label: "review:" + p.id,
        phase: "Review",
        capability_mode: "read",
        output_schema: review_schema,
    });
    if review == () || !review.success || review.output == () {
        complete(#{
            handoff: impl.output,
            phase: p.id,
            plan: plan,
            reason: "the phase-review agent returned nothing for Phase " + p.id,
            status: "STOPPED",
        });
    }
    if review.output.verdict != "PASS" {
        let triage_review = agent("Run exactly this command, feeding it the here-document that follows on standard input:\n\n/opt/homebrew/bin/bash -c 'harness exec plan-stop-triage.sh --plan " + plan + " --phase " + p.id + " --class " + review.output.stopClass + " --code verify --handoff-stdin' <<'HARNESS_STDIN'\n" + impl.output + "\nHARNESS_STDIN\n\nReturn its output unchanged. Do not decide anything yourself and do not reinterpret it.", #{
            label: "triage_review",
            phase: "Review",
            capability_mode: "write",
        });
        if true {
            complete(#{
                findings: review.output.findings,
                handoff: impl.output,
                phase: p.id,
                plan: plan,
                reason: "phase-review returned " + review.output.verdict + " for Phase " + p.id,
                status: "STOPPED",
                triage: triage_review.output,
            });
        }
    }

    log("Phase " + p.id + " delivered — " + p.title);
}

complete(#{
    completedPhases: remaining.output.ids,
    isFinalPhase: remaining.output.lastIsFinal,
    plan: plan,
    status: "COMPLETE",
});
