# Final-Phase Land-Prep Reference

Details for the `plan-implement` final-phase path, extracted to keep the SKILL.md section under the 300-word limit.

## What `plan-land-prep.sh` does

`plan-land-prep.sh` runs the master-safe PR preparation: it computes the **prospective version** (max origin tag + the plan's `> **Release:** <kind>` bump, knowable before the merge because origin's tags do not change while a PR is open), stamps `Landed:`, appends implementation history, and squashes the branch into one reviewable commit. It does **not** stage `plans/INDEX.md` — INDEX is filled post-merge.

## PLAN_LABEL and PROSPECTIVE_VERSION

`plan-land-prep.sh` emits `PLAN_LABEL=` and `PROSPECTIVE_VERSION=` on stdout. The prospective version is the single source of truth — `plan-tag-on-merge.sh` asserts the actual computed version equals it at tag time. Do **not** fabricate a version anywhere else; the assertion will halt if they diverge.

## Stop message template

Use verbatim when stopping at the merge-ready PR:

> Review clean → **ready for your merge.** PR: \<URL\>. Prospective version: \<X.Y.Z\>.
> Claude does not merge and does not push `master`. After you squash-merge, tell me "merged"
> and the bot will run `plan-tag-on-merge.sh` (`gh-pr-merge` Step 4) to push only the
> annotated tag ref on the merge commit.

## Bug-enumerate note

`plan-bug-enumerate.sh --kind bug` is the kind-scoped bug view — a plan item never appears in it (D6, the plan/bug delineation contract). Include the open bug count in the completion summary so the user can decide whether to address any before merging.
