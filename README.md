# InductiveKeyPath

InductiveKeyPath is a Swift library implementing typed optics — Lenses, Prisms, Traversals,
and their compositions — expressed entirely through Swift's static type system, generics,
and macros. No `Any`, no `@escaping`, no class inheritance. Development proceeds through a
numbered sequence of plans, each delivering one tier of the optics hierarchy. The library is
never "done"; each plan builds on the last.

## For Agents and Contributors

This file is the entry point for both humans and AI agents. Deep process content is in the
wiki — access it with `/knowledge:wiki:query <topic>` in an agent session.

## Reference Documents

Read in this order before any plan creation, plan review, or phase implementation work:

| # | File | Why |
|---|---|---|
| 1 | `VisionSupplement.md` | Category-theoretic foundations; Q-property requirements every new type must satisfy |
| 2 | `Vision.md` | Cross-plan constraints, canonical Swift API examples, naming conventions, Implementation Roadmap |
| 3 | `GeneralizedAlgebraicDataTypes.md` | GADT limitations in Swift that shape macro design requirements |
| 4 | Most recent prior plan file | Completed phase structure, architectural decisions, skills created in the prior plan |
| 5 | `CHANGELOG.md` | Which phases are already recorded as complete |

Derive all naming conventions, operator reservations, and type-hierarchy rules from these
documents. Do not encode project-specific vocabulary into skills — read it here.

## Example Executables

Run as part of pre-commit validation:

- `InductiveKeyPathExamples`
- `KeyPathAlgebraExamples`

## Documentation

Pre-built DocC documentation is in `docs/`. To regenerate:

```bash
swift package generate-documentation
```

See `BUILDING-DOCS.md` for full instructions.

## Development Process

Plans follow a date-slug naming scheme (`plans/YYYY-MM-DD-title.md`).
See [plans/INDEX.md](plans/INDEX.md) for current status and history.

Deep detail in the wiki:

- Plan and phase numbering → [Development/Plan-Numbering](https://github.com/rvsrvs/InductiveKeyPaths/wiki/Development/Plan-Numbering)
- Mechanism scripts → [Development/Mechanism-Scripts](https://github.com/rvsrvs/InductiveKeyPaths/wiki/Development/Mechanism-Scripts)
- Skill configuration → [Development/Skill-Configuration](https://github.com/rvsrvs/InductiveKeyPaths/wiki/Development/Skill-Configuration)
- Wiki federation → [Development/Wiki-Federation](https://github.com/rvsrvs/InductiveKeyPaths/wiki/Development/Wiki-Federation)
