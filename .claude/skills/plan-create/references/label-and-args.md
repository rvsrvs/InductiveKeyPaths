# Plan label and invocation arguments

Detail for `plan-create` **Invocation**. New plans use **date-slug** labels; concrete semver
is never derived from the label (Plan 3.2 / 3.8).

## Command shape

```text
/plan-create "<plan title>" "<one-line description>" [--release major|minor|patch] [--allow-dewey]
```

## Title → date-slug

- `"<plan title>"` mints label `YYYY-MM-DD-<kebab-title>` (UTC creation date + kebab from
  title), e.g. `2026-07-27-affine-traversal`, stored as `plans/<slug>.md`.
- Same-day + same-title clash: generator appends `-2`, `-3`, … until free (D5).
- The label is **not** a version. Land-time tagger computes semver from the declared
  **release kind** and origin's max tag (Plan 3.2, D1/D4).

## Dewey (deprecated)

- Dewey-decimal ids (`3`, `2.2`, `4a`) for a **new** plan are **rejected** by
  `parse-args.sh` (exit 2) — Plan 3.8 (D6) was the Dewey→date-slug boundary.
- Escape hatch: `--allow-dewey` only when resurrecting an in-flight historical Dewey plan.
- Dual-form **resolvers** stay untouched: historical labels (e.g. tag trailer `plan: Plan3.8`)
  still resolve (Plan 3.8, D3).

## Phases vs plan label

Phases inside a plan remain Dewey-decimal (`1`, `1.2`, `2`, …). Phase `1.2` is an
interpolated step when a phase is split after the plan was written.

## Description and release

- `"<one-line description>"` seeds Overview and title; the interview may refine it.
- `--release major|minor|patch` — bump magnitude for the land-time tagger (default `patch`).
  Prefer `patch` for tooling-only plans; use `minor`/`major` only when the library surface or
  product story warrants it. Written into the plan header in Step 4.
- If `--release` is omitted, **Group B** of the interview settles the kind (not Group C).
- INDEX is **not** updated at create time (filled post-merge only).

## Parse script

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/skills/plan-create/scripts/parse-args.sh" \
  "<plan title>" ["description"] [--release <kind>]
# outputs: PLAN=<date-slug>  PLAN_DIR=plans  FILE=plans/<slug>.md  RELEASE=<kind>  DESCRIPTION=...
```

If title or description is missing, ask before running the script.
